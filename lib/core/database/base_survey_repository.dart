import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart';

import 'app_database.dart';
import '../../shared/domain/entities/section_ai_enhancement.dart';
import '../survey_tree/tree_sync.dart';
import '../../features/property_inspection/domain/models/inspection_models.dart';
import '../../features/property_inspection/domain/field_phrase_processor.dart';
import '../../features/property_inspection/domain/legacy_answer_migration.dart';

/// Shared base class for InspectionRepository and ValuationRepository.
///
/// Both modules use the same JSON tree format, the same Drift tables
/// (inspectionV2Screens / inspectionV2Answers), and identical CRUD logic.
/// The only differences are:
///   - asset path & local override filename
///   - optional ID prefix (valuation uses `val_` to avoid row collisions)
abstract class BaseSurveyRepository {
  BaseSurveyRepository(
    this._db, {
    required String treeAsset,
    String idPrefix = '',
    TreeSync? treeSync,
    String? treeType,
    int bundledTreeVersion = 0,
  })  : _treeAsset = treeAsset,
        _idPrefix = idPrefix,
        _treeSync = treeSync ?? TreeSync(),
        _treeType = treeType,
        _bundledTreeVersion = bundledTreeVersion;

  final AppDatabase _db;
  final String _treeAsset;
  final String _idPrefix;
  final TreeSync _treeSync;
  final String? _treeType;
  final int _bundledTreeVersion;

  InspectionTreePayload? _treeCache;
  Map<String, InspectionNodeDefinition>? _nodeCache;

  /// Expose the database to subclasses that need it (e.g. condition ratings).
  AppDatabase get db => _db;

  /// Screens a newer tree folded into another screen: the screen -> the screens it holds, itself first. Answers, notes and
  /// edited phrases a survey saved on the held screens carry over to the screen that holds them now.
  Map<String, List<String>> get mergedScreens => const {};

  /// [own] (saved on [screenId]) plus what the screens it absorbed held; [absorbed] is by screen id, each already migrated.
  Map<String, String> mergeAbsorbedAnswers(
    String screenId,
    Map<String, String> own,
    Map<String, Map<String, String>> absorbed,
  ) =>
      own;

  List<String> _heldScreens(String screenId) {
    final all = mergedScreens[screenId];
    return all == null ? const [] : all.skip(1).toList(growable: false);
  }

  /// Clear cached tree so next loadTree() re-reads from disk.
  void invalidateCache() {
    _treeCache = null;
    _nodeCache = null;
  }

  Future<InspectionTreePayload> loadTree() async {
    if (_treeCache != null) return _treeCache!;

    // The tree published from the admin, when it belongs to this app's built-in
    // tree (see TreeSync); otherwise the built-in tree.
    final treeType = _treeType;
    if (treeType != null) {
      final published = await _treeSync.readUsable(treeType, _bundledTreeVersion);
      if (published != null) {
        _treeCache = published;
        return published;
      }
    }

    final raw = await rootBundle.loadString(_treeAsset);
    _treeCache = InspectionTreePayload.fromJson(raw);
    return _treeCache!;
  }

  Future<Map<String, InspectionNodeDefinition>> loadNodeMap() async {
    if (_nodeCache != null) return _nodeCache!;
    final tree = await loadTree();
    final map = <String, InspectionNodeDefinition>{};
    for (final section in tree.sections) {
      for (final node in section.nodes) {
        map[node.id] = node;
      }
    }
    _nodeCache = map;
    return map;
  }

  Future<List<InspectionSectionDefinition>> getSections() async {
    final tree = await loadTree();
    return tree.sections;
  }

  /// Ensures the V2 screen metadata rows exist for [surveyId].
  ///
  /// Returns `true` if initialization was performed (first time for this
  /// survey), `false` if the rows already existed.  Callers can use this
  /// to decide whether V2 sections need to be queued for sync.
  Future<bool> ensureSurveyInitialized(String surveyId) async {
    final tree = await loadTree();
    final expectedCount = tree.sections
        .fold<int>(0, (sum, section) => sum + section.nodes.length);

    final existingRows = await (_db.select(_db.inspectionV2Screens)
          ..where((tbl) => tbl.surveyId.equals(surveyId)))
        .get();
    if (existingRows.isNotEmpty && existingRows.length == expectedCount) {
      // Reinitialize when tree structure changed (parent/title/type/placement),
      // not just count. Placement matters: section pages order tiles by
      // displayOrder, so a reordered tree must reach existing surveys too.
      final treeById = <String, InspectionNodeDefinition>{};
      final treeIndex = <String, int>{};
      for (final section in tree.sections) {
        for (var i = 0; i < section.nodes.length; i += 1) {
          treeById[section.nodes[i].id] = section.nodes[i];
          treeIndex[section.nodes[i].id] = i;
        }
      }
      var structureMatches = true;
      for (final row in existingRows) {
        final node = treeById[row.screenId];
        if (node == null ||
            row.parentId != node.parentId ||
            row.title != node.title ||
            row.nodeType != node.type.name ||
            row.displayOrder != treeIndex[row.screenId]) {
          structureMatches = false;
          break;
        }
      }
      if (structureMatches) {
        return false;
      }
    }
    final now = DateTime.now();
    // A rebuild after an app update must not wipe the surveyor's progress:
    // carry each screen's completed tick, phrase text, manual-edit flag and
    // note over to the new row (answers live in a separate table).
    final previous = {for (final row in existingRows) row.screenId: row};
    final entries = <InspectionV2ScreensCompanion>[];
    for (final section in tree.sections) {
      for (var i = 0; i < section.nodes.length; i += 1) {
        final node = section.nodes[i];
        final old = previous[node.id];
        final held = _carryHeldScreens(old, [
          for (final id in _heldScreens(node.id))
            if (previous[id] != null) previous[id]!,
        ]);
        entries.add(InspectionV2ScreensCompanion.insert(
          id: '${surveyId}_$_idPrefix${node.id}',
          surveyId: surveyId,
          sectionKey: section.key,
          screenId: node.id,
          title: node.title,
          groupKey: const Value(null),
          nodeType: Value(node.type.name),
          parentId: Value(node.parentId),
          displayOrder: i,
          createdAt: old?.createdAt ?? now,
          isCompleted: Value(held.completed),
          phraseOutput: Value(held.phraseOutput),
          phraseEditedManually: Value(held.manual),
          userNote: Value(held.note),
          updatedAt: Value(old?.updatedAt),
        ));
      }
    }

    await _db.transaction(() async {
      if (existingRows.isNotEmpty) {
        await (_db.delete(_db.inspectionV2Screens)
              ..where((tbl) => tbl.surveyId.equals(surveyId)))
            .go();
      }
      await _db.batch((batch) {
        batch.insertAllOnConflictUpdate(_db.inspectionV2Screens, entries);
      });
    });

    final totalScreens =
        entries.where((e) => e.nodeType.value == 'screen').length;
    await updateSurveyProgress(surveyId, totalOverride: totalScreens);

    return true;
  }

  /// The completed tick, the note and the phrase text of a screen after it absorbed [heldRows] (the rows of the screens it
  /// holds now, the first of them the screen that stood in its place before). A screen that is new takes the tick of that
  /// first one. A note is kept in full. Phrases the surveyor edited by hand on any of them stay as they were printed, one
  /// after the other, and the screen keeps them as its own edited text; otherwise the sentences are made again from the
  /// answers.
  ({bool completed, String? note, String? phraseOutput, bool manual}) _carryHeldScreens(
    InspectionV2Screen? own,
    List<InspectionV2Screen> heldRows,
  ) {
    if (heldRows.isEmpty) {
      return (
        completed: own?.isCompleted ?? false,
        note: own?.userNote,
        phraseOutput: own?.phraseOutput,
        manual: own?.phraseEditedManually ?? false,
      );
    }
    final completed = own?.isCompleted ?? heldRows.first.isCompleted;
    final rows = [if (own != null) own, ...heldRows];
    final notes = [
      for (final r in rows)
        if ((r.userNote ?? '').trim().isNotEmpty) r.userNote!,
    ];
    final note = notes.isEmpty ? null : notes.join('\n\n');
    if (!rows.any((r) => r.phraseEditedManually && (r.phraseOutput ?? '').isNotEmpty)) {
      return (completed: completed, note: note, phraseOutput: own?.phraseOutput, manual: false);
    }
    final lines = <String>[];
    for (final r in rows) {
      final raw = r.phraseOutput;
      if (raw == null || raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) lines.addAll(decoded.map((e) => '$e'));
      } catch (_) {
        // Not a phrase list: nothing to carry.
      }
    }
    return (completed: completed, note: note, phraseOutput: jsonEncode(lines), manual: true);
  }

  Future<List<InspectionV2Screen>> getNodesForSection(
    String surveyId,
    String sectionKey,
  ) async {
    final query = _db.select(_db.inspectionV2Screens)
      ..where((tbl) =>
          tbl.surveyId.equals(surveyId) & tbl.sectionKey.equals(sectionKey))
      ..orderBy([(tbl) => OrderingTerm.asc(tbl.displayOrder)]);
    return query.get();
  }

  Future<List<InspectionNodeDefinition>> getChildScreens(
    String parentId,
  ) async {
    final tree = await loadTree();
    final screens = <InspectionNodeDefinition>[];
    for (final section in tree.sections) {
      for (final node in section.nodes) {
        if (node.type == InspectionNodeType.screen &&
            node.parentId == parentId) {
          screens.add(node);
        }
      }
    }
    return screens;
  }

  Future<InspectionV2Screen?> getScreen(
    String surveyId,
    String screenId,
  ) async {
    return (_db.select(_db.inspectionV2Screens)
          ..where((tbl) =>
              tbl.surveyId.equals(surveyId) & tbl.screenId.equals(screenId))
          ..limit(1))
        .getSingleOrNull();
  }

  Future<InspectionNodeDefinition?> getNodeDefinition(String nodeId) async {
    final map = await loadNodeMap();
    return map[nodeId];
  }

  Future<Map<String, Map<String, String>>> getAllAnswersForSurvey(
    String surveyId,
  ) async {
    final rows = await (_db.select(_db.inspectionV2Answers)
          ..where((tbl) => tbl.surveyId.equals(surveyId)))
        .get();
    final result = <String, Map<String, String>>{};
    for (final row in rows) {
      result.putIfAbsent(row.screenId, () => {})[row.fieldKey] =
          row.value ?? '';
    }
    for (final entry in movedAnswers.entries) {
      final old = result[entry.value.fromScreen];
      if (old == null) continue;
      result[entry.key] =
          mergeMovedAnswers(entry.key, result[entry.key] ?? const {}, old);
    }
    // A survey whose answers sit only on the screens a merged screen holds still has that screen's answers.
    for (final primary in mergedScreens.keys) {
      if (!result.containsKey(primary) && _heldScreens(primary).any(result.containsKey)) result[primary] = {};
    }
    return {
      for (final entry in result.entries)
        entry.key: migrateLegacyAnswers(
          entry.key,
          mergeAbsorbedAnswers(entry.key, entry.value, {
            for (final held in _heldScreens(entry.key))
              if (result[held] != null) held: migrateLegacyAnswers(held, result[held]!),
          }),
        ),
    };
  }

  Future<List<InspectionV2Screen>> getAllScreensForSurvey(
    String surveyId,
  ) async {
    return (_db.select(_db.inspectionV2Screens)
          ..where((tbl) => tbl.surveyId.equals(surveyId))
          ..orderBy([(tbl) => OrderingTerm.asc(tbl.displayOrder)]))
        .get();
  }

  Future<Map<String, String>> getScreenAnswersMap(
    String surveyId,
    String screenId,
  ) async {
    final rows = await (_db.select(_db.inspectionV2Answers)
          ..where((tbl) =>
              tbl.surveyId.equals(surveyId) & tbl.screenId.equals(screenId)))
        .get();
    var answers = {for (final row in rows) row.fieldKey: row.value ?? ''};
    final held = _heldScreens(screenId);
    if (held.isNotEmpty) {
      final heldRows = await (_db.select(_db.inspectionV2Answers)
            ..where((tbl) => tbl.surveyId.equals(surveyId) & tbl.screenId.isIn(held)))
          .get();
      final byScreen = <String, Map<String, String>>{};
      for (final row in heldRows) {
        (byScreen[row.screenId] ??= {})[row.fieldKey] = row.value ?? '';
      }
      answers = mergeAbsorbedAnswers(screenId, answers, {
        for (final e in byScreen.entries) e.key: migrateLegacyAnswers(e.key, e.value),
      });
    }
    final moved = movedAnswers[screenId];
    if (moved == null) return migrateLegacyAnswers(screenId, answers);

    final oldRows = await (_db.select(_db.inspectionV2Answers)
          ..where((tbl) =>
              tbl.surveyId.equals(surveyId) &
              tbl.screenId.equals(moved.fromScreen)))
        .get();
    return migrateLegacyAnswers(
      screenId,
      mergeMovedAnswers(screenId, answers, {
        for (final row in oldRows) row.fieldKey: row.value ?? '',
      }),
    );
  }

  Future<void> saveScreenAnswers({
    required String surveyId,
    required String screenId,
    required Map<String, String> answers,
  }) async {
    final now = DateTime.now();

    // The AI commentary of a screen is written only by [saveAiEnhancement]: a screen that was opened before the surveyor
    // decided on it must not write its old copy back.
    final rows = answers.entries.where((entry) => entry.key != kAiEnhancementKey).map((entry) {
      return InspectionV2AnswersCompanion.insert(
        id: '${surveyId}_$_idPrefix${screenId}_${entry.key}',
        surveyId: surveyId,
        screenId: screenId,
        fieldKey: entry.key,
        value: Value(entry.value),
        createdAt: now,
        updatedAt: Value(now),
      );
    }).toList();

    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(_db.inspectionV2Answers, rows);
    });
  }

  /// The AI commentary kept for a screen, or null when it has none.
  Future<SectionAiEnhancement?> getAiEnhancement(String surveyId, String screenId) async {
    final row = await (_db.select(_db.inspectionV2Answers)
          ..where((tbl) =>
              tbl.surveyId.equals(surveyId) &
              tbl.screenId.equals(screenId) &
              tbl.fieldKey.equals(kAiEnhancementKey)))
        .getSingleOrNull();
    return SectionAiEnhancement.tryParse(row?.value);
  }

  /// Keeps [enhancement] as an answer row of the screen (the surveyor's own answers are not touched). True when the
  /// screen had no commentary row before.
  Future<bool> saveAiEnhancement(
    String surveyId,
    String screenId,
    SectionAiEnhancement enhancement,
  ) async {
    final id = '${surveyId}_$_idPrefix${screenId}_$kAiEnhancementKey';
    final existing = await (_db.select(_db.inspectionV2Answers)..where((tbl) => tbl.id.equals(id))).getSingleOrNull();
    final now = DateTime.now();
    await _db.into(_db.inspectionV2Answers).insertOnConflictUpdate(
          InspectionV2AnswersCompanion.insert(
            id: id,
            surveyId: surveyId,
            screenId: screenId,
            fieldKey: kAiEnhancementKey,
            value: Value(enhancement.toJsonString()),
            createdAt: existing?.createdAt ?? now,
            updatedAt: Value(now),
          ),
        );
    return existing == null;
  }

  Future<void> setScreenCompleted({
    required String surveyId,
    required String screenId,
    required bool isCompleted,
  }) async {
    await (_db.update(_db.inspectionV2Screens)
          ..where((tbl) =>
              tbl.surveyId.equals(surveyId) & tbl.screenId.equals(screenId)))
        .write(
      InspectionV2ScreensCompanion(
        isCompleted: Value(isCompleted),
        updatedAt: Value(DateTime.now()),
      ),
    );

    await updateSurveyProgress(surveyId);
  }

  Future<void> updateSurveyProgress(String surveyId,
      {int? totalOverride}) async {
    final screens = await (_db.select(_db.inspectionV2Screens)
          ..where((tbl) => tbl.surveyId.equals(surveyId)))
        .get();

    final screenRows = screens.where((s) => s.nodeType == 'screen');
    final total = totalOverride ?? screenRows.length;
    final completed = screenRows.where((s) => s.isCompleted).length;
    final progress = total == 0 ? 0.0 : completed / total;

    await (_db.update(_db.surveys)..where((tbl) => tbl.id.equals(surveyId)))
        .write(
      SurveysCompanion(
        totalSections: Value(total),
        completedSections: Value(completed),
        progress: Value(progress),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  // ─── Phrase Output ─────────────────────────────────────────────

  /// Persist JSON-encoded phrase engine output for a single screen.
  Future<void> savePhraseOutput({
    required String surveyId,
    required String screenId,
    required String phraseJson,
    bool phraseEditedManually = false,
  }) async {
    await (_db.update(_db.inspectionV2Screens)
          ..where((tbl) =>
              tbl.surveyId.equals(surveyId) & tbl.screenId.equals(screenId)))
        .write(
      InspectionV2ScreensCompanion(
        phraseOutput: Value(phraseJson),
        phraseEditedManually: Value(phraseEditedManually),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Returns the aggregated phrase output for all screens in a section.
  ///
  /// Result is a JSON map: `{ screenId: [phrase1, phrase2, ...] }`.
  /// Screens with no phrases are omitted.
  Future<String> getAggregatedPhraseOutput(String surveyId, String sectionKey,
      {List<String> Function(String screenId, Map<String, String> answers)?
          buildEnginePhrases}) async {
    final screens = await getNodesForSection(surveyId, sectionKey);
    final nodeMap = buildEnginePhrases != null ? await loadNodeMap() : null;
    final map = <String, dynamic>{};
    for (final screen in screens) {
      if (screen.phraseEditedManually &&
          screen.phraseOutput != null &&
          screen.phraseOutput!.isNotEmpty) {
        map[screen.screenId] = jsonDecode(screen.phraseOutput!);
        continue;
      }

      if (buildEnginePhrases != null) {
        final answers = await getScreenAnswersMap(surveyId, screen.screenId);
        if (answers.isEmpty) continue;
        final enginePhrases = buildEnginePhrases(screen.screenId, answers);
        final fields = nodeMap?[screen.screenId]?.fields ?? const [];
        final fieldPhrases = FieldPhraseProcessor.buildFieldPhrases(
          fields,
          answers,
        );
        final phrases = [...enginePhrases, ...fieldPhrases];
        if (phrases.isNotEmpty) {
          map[screen.screenId] = phrases;
        }
        continue;
      }

      if (screen.phraseOutput != null && screen.phraseOutput!.isNotEmpty) {
        map[screen.screenId] = jsonDecode(screen.phraseOutput!);
      }
    }
    return jsonEncode(map);
  }

  // ─── User Notes ──────────────────────────────────────────────────

  /// Persist a surveyor's custom note for a single screen.
  Future<void> saveUserNote({
    required String surveyId,
    required String screenId,
    required String note,
  }) async {
    await (_db.update(_db.inspectionV2Screens)
          ..where((tbl) =>
              tbl.surveyId.equals(surveyId) & tbl.screenId.equals(screenId)))
        .write(
      InspectionV2ScreensCompanion(
        userNote: Value(note),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Returns the aggregated user notes for all screens in a section.
  ///
  /// Result is a JSON map: `{ screenId: "note text" }`.
  /// Screens with no notes are omitted.
  Future<String> getAggregatedUserNotes(
    String surveyId,
    String sectionKey,
  ) async {
    final screens = await getNodesForSection(surveyId, sectionKey);
    final map = <String, dynamic>{};
    for (final screen in screens) {
      if (screen.userNote != null && screen.userNote!.isNotEmpty) {
        map[screen.screenId] = screen.userNote;
      }
    }
    return jsonEncode(map);
  }

  // ─── Sync Helpers ────────────────────────────────────────────────

  /// Returns the sectionKey for a given screen in a survey.
  ///
  /// Used by notifiers to map screenId → sectionKey → deterministic
  /// section UUID for answer sync payloads.
  Future<String?> getSectionKeyForScreen(
    String surveyId,
    String screenId,
  ) async {
    final screen = await getScreen(surveyId, screenId);
    return screen?.sectionKey;
  }

  /// Returns V2 section metadata from the tree definition.
  ///
  /// Each entry contains the section key, title, and display order.
  /// Used by notifiers to queue section CREATE operations for sync.
  Future<List<({String key, String title, int order})>>
      getV2SectionMeta() async {
    final tree = await loadTree();
    return tree.sections
        .asMap()
        .entries
        .map(
          (entry) => (
            key: entry.value.key,
            title: entry.value.title,
            order: entry.key,
          ),
        )
        .toList();
  }
}
