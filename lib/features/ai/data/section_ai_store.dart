import '../../../core/database/base_survey_repository.dart';
import '../../../core/sync/sync_state.dart';
import '../../../core/sync/v2_sync_helper.dart';
import '../../../shared/domain/entities/section_ai_enhancement.dart';

/// Puts one sync entry in the queue (the signature of `SyncStateNotifier.queueSync`).
typedef QueueSync = Future<void> Function({
  required SyncEntityType entityType,
  required String entityId,
  required SyncAction action,
  required Map<String, dynamic> payload,
});

/// Reads and writes the AI commentary of an inspection screen, and queues it for sync like any other answer of the screen.
class SectionAiStore {
  SectionAiStore(this._repo, this._queue);

  final BaseSurveyRepository _repo;
  final QueueSync _queue;

  /// The backend keeps an answer value up to 10,000 characters; the rest of the stored form is well under 1,000.
  static const int maxTextLength = 4000;

  Future<SectionAiEnhancement?> load(String surveyId, String screenId) => _repo.getAiEnhancement(surveyId, screenId);

  Future<void> save(String surveyId, String screenId, SectionAiEnhancement enhancement) async {
    final value = enhancement.toJsonString();
    if (enhancement.suggestion.length > maxTextLength || (enhancement.edited?.length ?? 0) > maxTextLength) {
      throw ArgumentError('The commentary is longer than $maxTextLength characters.');
    }
    final isNew = await _repo.saveAiEnhancement(surveyId, screenId, enhancement);
    final sectionKey = await _repo.getSectionKeyForScreen(surveyId, screenId);
    // The local copy is saved either way; with no section the sync catches up when the screen is known.
    if (sectionKey == null) return;
    await _queue(
      entityType: SyncEntityType.answer,
      entityId: V2SyncHelper.answerSyncId(surveyId, screenId, kAiEnhancementKey),
      action: isNew ? SyncAction.create : SyncAction.update,
      payload: {
        'sectionId': V2SyncHelper.sectionSyncId(surveyId, sectionKey),
        'surveyId': surveyId,
        // always the composite key, also on the main walls screens: the pull reads the screen from it
        'questionKey': V2SyncHelper.answerQuestionKey(screenId, kAiEnhancementKey),
        'value': value,
      },
    );
  }
}
