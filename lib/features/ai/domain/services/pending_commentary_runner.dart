import '../../../../core/utils/logger.dart';
import '../pending_commentary_queue.dart';
import 'section_commentary_service.dart';

/// What ended up happening to the waiting requests in one run.
class PendingCommentaryRunResult {
  const PendingCommentaryRunResult({this.suggested = 0, this.dropped = 0, this.stillWaiting = 0});

  /// Commentaries written and kept as "suggested", waiting for the surveyor's review.
  final int suggested;

  /// Requests taken off the queue without a commentary (nothing recorded any more, switched off, refused, failed too often).
  final int dropped;

  /// Requests left in the queue.
  final int stillWaiting;

  bool get changedAnything => suggested > 0 || dropped > 0;
}

/// Sends the commentary requests that were queued while the phone had no connection.
///
/// The commentary is written from what is recorded on the screen at this moment. It is kept as "suggested", exactly as if the
/// surveyor had asked with a connection: it still waits for their review and nothing reaches the report before they accept it.
class PendingCommentaryRunner {
  PendingCommentaryRunner({required this.queue, required this.service, required this.buildInput});

  final PendingCommentaryQueue queue;
  final SectionCommentaryService service;

  /// What the surveyor recorded on the screen now; null when the survey or the screen is gone or has nothing recorded.
  final Future<CommentaryInput?> Function(String surveyId, String screenId) buildInput;

  static const _tag = 'PendingCommentary';

  bool _running = false;

  Future<PendingCommentaryRunResult> run() async {
    if (_running) return PendingCommentaryRunResult(stillWaiting: queue.items.length);
    _running = true;
    var suggested = 0;
    var dropped = 0;
    try {
      for (final item in queue.items) {
        final CommentaryInput? input;
        try {
          input = await buildInput(item.surveyId, item.screenId);
        } catch (e) {
          AppLogger.w(_tag, 'Could not read ${item.screenId} of ${item.surveyId}: $e');
          if (!await queue.recordFailure(item.surveyId, item.screenId)) dropped++;
          continue;
        }
        if (input == null) {
          await queue.remove(item.surveyId, item.screenId);
          dropped++;
          continue;
        }
        final outcome = await service.generate(
          surveyId: item.surveyId,
          screenId: item.screenId,
          input: input,
          previous: await service.load(item.surveyId, item.screenId),
        );
        switch (outcome) {
          case CommentarySuggested():
            await queue.remove(item.surveyId, item.screenId);
            suggested++;
          case CommentaryRefused():
            // An answer the safeguards turned down: the surveyor asks again by hand if they still want one.
            await queue.remove(item.surveyId, item.screenId);
            dropped++;
          case CommentaryUnavailable(:final offline, :final switchedOff):
            if (offline) {
              // Still no connection: leave this and the rest as they are, the next connection tries again.
              return PendingCommentaryRunResult(suggested: suggested, dropped: dropped, stillWaiting: queue.items.length);
            }
            if (switchedOff) {
              await queue.remove(item.surveyId, item.screenId);
              dropped++;
            } else if (!await queue.recordFailure(item.surveyId, item.screenId)) {
              dropped++;
            }
        }
      }
      return PendingCommentaryRunResult(suggested: suggested, dropped: dropped, stillWaiting: queue.items.length);
    } finally {
      _running = false;
    }
  }
}
