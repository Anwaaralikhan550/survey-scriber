import 'dart:convert';

import '../../../../shared/domain/entities/section_ai_enhancement.dart';
import '../../../property_inspection/domain/inspection_phrase_engine.dart';
import '../../../property_inspection/domain/models/inspection_models.dart';
import '../../../property_inspection/presentation/widgets/inspection_fields.dart' show shouldShowInspectionField;
import '../section_enhance.dart';
import 'commentary_record.dart';
import 'section_commentary_service.dart';

export 'commentary_record.dart';

/// Which parts of a survey are looked at together (assets/property_inspection/level3_ai_relations.json).
class AiRelations {
  const AiRelations(this.sets);

  const AiRelations.none() : sets = const [];

  /// Each set names screens or groups of the tree that relate to one another.
  final List<List<String>> sets;

  factory AiRelations.parse(String source) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    return AiRelations([
      for (final r in (j['relations'] as List<dynamic>? ?? const []))
        [for (final id in ((r as Map<String, dynamic>)['between'] as List<dynamic>)) id as String],
    ]);
  }
}

/// Collects what the surveyor recorded for one screen into the items the AI is given, and fingerprints it.
///
/// Items are: the screen's own answers (observations), the sentences the report already has for it (phrases), the surveyor's
/// note, the recorded limitations of the section, and, from the related screens, a summary of what was recorded there. The
/// fingerprint ([CommentaryRecord]) covers the answers and the note only, not the wording of the sentences and not the
/// related screens, so a change in a related screen does not undo an approval.
class SectionCommentaryInputBuilder {
  SectionCommentaryInputBuilder({
    required this.tree,
    required this.engine,
    this.relations = const AiRelations.none(),
  }) {
    for (final s in tree.sections) {
      for (final n in s.nodes) {
        _nodes[n.id] = n;
        _sectionOf[n.id] = s;
      }
    }
  }

  final InspectionTreePayload tree;
  final InspectionPhraseEngine engine;
  final AiRelations relations;

  final Map<String, InspectionNodeDefinition> _nodes = {};
  final Map<String, InspectionSectionDefinition> _sectionOf = {};

  static const int _maxRelatedScreens = 6;
  static const int _maxRelatedChars = 500;

  /// Null when nothing has been recorded for the screen: the AI never works from nothing.
  CommentaryInput? build({
    required String screenId,
    required Map<String, Map<String, String>> allAnswers,
    String? userNote,
    List<String>? persistedPhrases,
  }) {
    final node = _nodes[screenId];
    if (node == null || node.type != InspectionNodeType.screen) return null;
    final answers = _own(allAnswers[screenId]);

    final own = <EnhanceItemInput>[];

    for (final field in node.fields) {
      if (field.type == InspectionFieldType.label) continue;
      if (!shouldShowInspectionField(field, answers)) continue;
      final value = (answers[field.id] ?? '').trim();
      if (value.isEmpty) continue;
      own.add(EnhanceItemInput(
        id: 'f:${field.id}',
        kind: EnhanceItemKind.observation,
        label: field.label,
        text: value.toLowerCase() == 'true' ? 'selected' : value,
      ));
    }

    // The sentences the report prints: the ones saved with the screen (the surveyor may have reworded them), else the
    // engine's own.
    final saved = [for (final p in persistedPhrases ?? const <String>[]) if (p.trim().isNotEmpty) p.trim()];
    final phrases = saved.isNotEmpty
        ? saved
        : [for (final p in engine.buildPhrases(screenId, answers)) if (p.trim().isNotEmpty) p.trim()];
    for (var i = 0; i < phrases.length; i++) {
      own.add(EnhanceItemInput(id: 'p$i', kind: EnhanceItemKind.phrase, text: phrases[i]));
    }

    final note = (userNote ?? '').trim();
    if (note.isNotEmpty) own.add(EnhanceItemInput(id: 'note', kind: EnhanceItemKind.note, text: note));

    final hasRecord = own.any((i) =>
        i.kind == EnhanceItemKind.observation || i.kind == EnhanceItemKind.phrase || i.kind == EnhanceItemKind.note);
    if (!hasRecord) return null;

    final limitations = _limitations(screenId, allAnswers);
    own.addAll(limitations);

    final related = _related(screenId, allAnswers);
    return CommentaryInput(
      screenTitle: node.title,
      items: [...own, ...related],
      baseHash: CommentaryRecord(tree).hash(screenId, allAnswers, userNote),
    );
  }

  /// The surveyor's answers without the AI commentary kept beside them.
  Map<String, String> _own(Map<String, String>? answers) =>
      {for (final e in (answers ?? const <String, String>{}).entries) if (e.key != kAiEnhancementKey) e.key: e.value};

  /// The recorded limitations of the section the screen is in: the sentences of its "Limitations" screens.
  List<EnhanceItemInput> _limitations(String screenId, Map<String, Map<String, String>> allAnswers) {
    final section = _sectionOf[screenId];
    if (section == null) return const [];
    final out = <EnhanceItemInput>[];
    for (final n in section.nodes) {
      if (n.type != InspectionNodeType.screen || n.title.trim().toLowerCase() != 'limitations' || n.id == screenId) continue;
      final a = _own(allAnswers[n.id]);
      if (a.isEmpty) continue;
      for (final p in engine.buildPhrases(n.id, a)) {
        if (p.trim().isNotEmpty) out.add(EnhanceItemInput(id: 'lim${out.length}', kind: EnhanceItemKind.limitation, text: p.trim()));
      }
    }
    return out;
  }

  /// A summary of what was recorded on the screens related to this one.
  List<EnhanceItemInput> _related(String screenId, Map<String, Map<String, String>> allAnswers) {
    final mine = _lineage(screenId);
    final partners = <String>{};
    for (final set in relations.sets) {
      if (set.any(mine.contains)) {
        partners.addAll(set.where((id) => !mine.contains(id)));
      }
    }
    if (partners.isEmpty) return const [];

    final out = <EnhanceItemInput>[];
    for (final entry in allAnswers.entries) {
      if (out.length >= _maxRelatedScreens) break;
      final node = _nodes[entry.key];
      if (node == null || node.type != InspectionNodeType.screen || entry.key == screenId) continue;
      if (!_lineage(entry.key).any(partners.contains)) continue;
      final a = _own(entry.value);
      if (a.isEmpty) continue;
      final text = engine.buildPhrases(entry.key, a).where((p) => p.trim().isNotEmpty).join(' ').trim();
      if (text.isEmpty) continue;
      out.add(EnhanceItemInput(
        id: 'rel${out.length}',
        kind: EnhanceItemKind.related,
        label: node.title,
        text: text.length > _maxRelatedChars ? '${text.substring(0, _maxRelatedChars)}...' : text,
      ));
    }
    return out;
  }

  /// The node and all its ancestors.
  Set<String> _lineage(String nodeId) {
    final ids = <String>{};
    String? id = nodeId;
    for (var i = 0; i < 12 && id != null && ids.add(id); i++) {
      id = _nodes[id]?.parentId;
    }
    return ids;
  }
}
