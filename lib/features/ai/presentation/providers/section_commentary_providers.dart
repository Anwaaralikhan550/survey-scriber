import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database_providers.dart';
import '../../../../core/feature_flags/feature_flag_providers.dart';
import '../../../../core/sync/sync_manager.dart';
import '../../../../shared/domain/entities/section_ai_enhancement.dart';
import '../../../property_inspection/presentation/providers/inspection_providers.dart';
import '../../data/section_ai_store.dart';
import '../../domain/section_enhance.dart';
import '../../domain/services/section_commentary_input_builder.dart';
import '../../domain/services/section_commentary_service.dart';
import 'ai_inspection_providers.dart';
import 'ai_providers.dart';

/// True for a Level 3 survey: only those get the AI commentary.
final isLevel3SurveyProvider = FutureProvider.autoDispose.family<bool, String>((ref, surveyId) async {
  final survey = await ref.watch(surveysDaoProvider).getSurveyById(surveyId);
  return survey?.isLevel3 ?? false;
});

/// Which parts of a survey the commentary looks at together (assets/property_inspection/level3_ai_relations.json).
final level3AiRelationsProvider = FutureProvider<AiRelations>((ref) async {
  return AiRelations.parse(await rootBundle.loadString('assets/property_inspection/level3_ai_relations.json'));
});

final sectionAiStoreProvider = Provider<SectionAiStore>((ref) {
  return SectionAiStore(
    ref.watch(inspectionRepositoryProvider),
    ({required entityType, required entityId, required action, required payload}) =>
        ref.read(syncStateProvider.notifier).queueSync(
              entityType: entityType,
              entityId: entityId,
              action: action,
              payload: payload,
            ),
  );
});

final sectionCommentaryServiceProvider = Provider<SectionCommentaryService>((ref) {
  return SectionCommentaryService(
    api: ref.watch(aiRemoteDataSourceProvider),
    flags: ref.watch(featureFlagServiceProvider),
    store: ref.watch(sectionAiStoreProvider),
    redactor: ref.watch(piiRedactorProvider),
  );
});

/// What the surveyor sees for one screen's commentary.
class SectionCommentaryState {
  const SectionCommentaryState({
    this.enhancement,
    this.busy = false,
    this.ready = false,
    this.currentHash,
    this.message,
    this.disclaimer,
  });

  /// The commentary kept for the screen, if any.
  final SectionAiEnhancement? enhancement;

  /// Waiting for the AI or for a save.
  final bool busy;

  /// The first load is done.
  final bool ready;

  /// Fingerprint of what is recorded now; null when nothing is recorded.
  final String? currentHash;

  /// Why the last request gave nothing (refused, offline, switched off).
  final String? message;
  final String? disclaimer;

  bool get hasRecord => currentHash != null;

  /// The observation was changed after the AI wrote.
  bool get isStale => enhancement != null && currentHash != null && enhancement!.isStale(currentHash!);

  SectionCommentaryState copyWith({
    SectionAiEnhancement? enhancement,
    bool? busy,
    bool? ready,
    String? currentHash,
    bool clearHash = false,
    String? message,
    bool clearMessage = false,
    String? disclaimer,
  }) =>
      SectionCommentaryState(
        enhancement: enhancement ?? this.enhancement,
        busy: busy ?? this.busy,
        ready: ready ?? this.ready,
        currentHash: clearHash ? null : (currentHash ?? this.currentHash),
        message: clearMessage ? null : (message ?? this.message),
        disclaimer: disclaimer ?? this.disclaimer,
      );
}

typedef SectionCommentaryKey = ({String surveyId, String screenId});

class SectionCommentaryController extends StateNotifier<SectionCommentaryState> {
  SectionCommentaryController(this._ref, this._key) : super(const SectionCommentaryState()) {
    refresh();
  }

  final Ref _ref;
  final SectionCommentaryKey _key;

  SectionCommentaryService get _service => _ref.read(sectionCommentaryServiceProvider);

  Future<CommentaryInput?> _input() async {
    final engine = _ref.read(inspectionPhraseEngineProvider);
    if (engine == null) return null;
    final tree = await _ref.read(aiInspectionTreeProvider.future);
    final answers = await _ref.read(aiInspectionAllAnswersProvider(_key.surveyId).future);
    final relations = await _ref.read(level3AiRelationsProvider.future);
    final screen = await _ref.read(inspectionRepositoryProvider).getScreen(_key.surveyId, _key.screenId);
    return SectionCommentaryInputBuilder(tree: tree, engine: engine, relations: relations).build(
      screenId: _key.screenId,
      allAnswers: answers,
      userNote: screen?.userNote,
      persistedPhrases: _savedPhrases(screen?.phraseOutput),
    );
  }

  /// The sentences saved with the screen (JSON list), which the surveyor may have reworded.
  static List<String>? _savedPhrases(String? json) {
    if (json == null || json.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(json);
      return decoded is List ? [for (final p in decoded) p.toString()] : null;
    } catch (_) {
      return null;
    }
  }

  /// Reads the stored commentary and what is recorded now.
  Future<void> refresh() async {
    try {
      final enhancement = await _service.load(_key.surveyId, _key.screenId);
      final input = await _input();
      if (!mounted) return;
      state = SectionCommentaryState(
        enhancement: enhancement,
        ready: true,
        currentHash: input?.baseHash,
        message: state.message,
        disclaimer: state.disclaimer,
      );
    } catch (_) {
      if (mounted) state = state.copyWith(ready: true);
    }
  }

  /// Asks the AI. Whatever happens, the inspection itself is untouched.
  Future<void> generate({bool again = false}) async {
    if (state.busy) return;
    state = state.copyWith(busy: true, clearMessage: true);
    final input = await _input();
    if (input == null) {
      if (mounted) state = state.copyWith(busy: false, message: 'Record something on this screen first: the commentary is written from it.');
      return;
    }
    final outcome = await _service.generate(
      surveyId: _key.surveyId,
      screenId: _key.screenId,
      input: input,
      previous: state.enhancement,
      skipCache: again,
    );
    if (!mounted) return;
    switch (outcome) {
      case CommentarySuggested(:final enhancement, :final disclaimer):
        state = state.copyWith(enhancement: enhancement, busy: false, currentHash: input.baseHash, disclaimer: disclaimer, clearMessage: true);
      case CommentaryRefused():
        state = state.copyWith(
          busy: false,
          currentHash: input.baseHash,
          message: 'The AI could not write commentary that stays within what you recorded. Try again, or write it yourself.',
        );
      case CommentaryUnavailable(:final reason):
        state = state.copyWith(busy: false, currentHash: input.baseHash, message: reason);
    }
  }

  Future<void> _decide(Future<SectionAiEnhancement> Function(SectionAiEnhancement) change) async {
    final current = state.enhancement;
    if (current == null || state.busy) return;
    state = state.copyWith(busy: true, clearMessage: true);
    try {
      final next = await change(current);
      if (mounted) state = state.copyWith(enhancement: next, busy: false);
    } catch (_) {
      if (mounted) state = state.copyWith(busy: false, message: 'Could not save. Try again.');
    }
  }

  Future<void> edit(String text) => _decide((c) => _service.edit(_key.surveyId, _key.screenId, c, text));

  Future<void> approve() => _decide((c) => _service.approve(_key.surveyId, _key.screenId, c));

  Future<void> reject() => _decide((c) => _service.reject(_key.surveyId, _key.screenId, c));
}

final sectionCommentaryProvider = StateNotifierProvider.autoDispose
    .family<SectionCommentaryController, SectionCommentaryState, SectionCommentaryKey>(
  (ref, key) => SectionCommentaryController(ref, key),
);
