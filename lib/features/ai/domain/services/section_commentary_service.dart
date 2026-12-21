import '../../../../core/ai/pii_redactor.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/feature_flags/feature_flags.dart';
import '../../../../core/utils/logger.dart';
import '../../../../shared/domain/entities/section_ai_enhancement.dart';
import '../../data/section_ai_store.dart';
import '../section_enhance.dart';

/// What the surveyor gave the AI for one screen, and a fingerprint of it.
class CommentaryInput {
  const CommentaryInput({required this.screenTitle, required this.items, required this.baseHash});

  final String screenTitle;
  final List<EnhanceItemInput> items;

  /// Changes when anything the AI was given changes, so a later change to the observation shows.
  final String baseHash;
}

/// How a request for commentary ended. None of them stops the surveyor: the inspection is saved whatever happens here.
sealed class CommentaryOutcome {
  const CommentaryOutcome();
}

/// The AI wrote text; it is kept as "suggested" and waits for the surveyor's decision.
class CommentarySuggested extends CommentaryOutcome {
  const CommentarySuggested(this.enhancement, {this.disclaimer});

  final SectionAiEnhancement enhancement;
  final String? disclaimer;
}

/// The backend's safeguards turned the model's answer down; nothing was kept.
class CommentaryRefused extends CommentaryOutcome {
  const CommentaryRefused(this.violations);

  final List<SectionEnhanceViolation> violations;
}

/// No commentary could be had now (offline, switched off, a server error).
class CommentaryUnavailable extends CommentaryOutcome {
  const CommentaryUnavailable(this.reason, {this.offline = false, this.switchedOff = false});

  final String reason;

  /// The phone had no connection (or the request timed out): the request can wait in the queue and be sent later.
  final bool offline;

  /// The surveyor turned the AI commentary off in the settings: there is nothing to wait for.
  final bool switchedOff;
}

/// Asks the AI for the commentary of a screen and records the surveyor's decision on it.
///
/// The surveyor's observation is never changed here. A failure of any kind comes back as an outcome, not an exception, so a
/// screen can always be saved and left.
class SectionCommentaryService {
  SectionCommentaryService({
    required SectionEnhanceApi api,
    required FeatureFlagService flags,
    required SectionAiStore store,
    PiiRedactor? redactor,
  })  : _api = api,
        _flags = flags,
        _store = store,
        _redactor = redactor ?? PiiRedactor();

  final SectionEnhanceApi _api;
  final FeatureFlagService _flags;
  final SectionAiStore _store;
  final PiiRedactor _redactor;

  static const _tag = 'SectionCommentary';
  static const _separator = '\u0001';

  Future<SectionAiEnhancement?> load(String surveyId, String screenId) => _store.load(surveyId, screenId);

  Future<CommentaryOutcome> generate({
    required String surveyId,
    required String screenId,
    required CommentaryInput input,
    SectionAiEnhancement? previous,
    bool skipCache = false,
  }) async {
    if (!_flags.isEnabled(AiFeature.level3Commentary)) {
      return const CommentaryUnavailable('AI commentary is switched off in the settings.', switchedOff: true);
    }
    try {
      // One redaction over all the texts, so the tokens are numbered once and cannot repeat between items.
      final joined = _redactor.redactText(input.items.map((i) => i.text).join(_separator));
      final texts = joined.redacted.split(_separator);
      final items = [for (var i = 0; i < input.items.length; i++) input.items[i].withText(texts[i])];

      final response = await _api.enhanceSection(SectionEnhanceRequest(
        surveyId: surveyId,
        screenId: screenId,
        screenTitle: input.screenTitle,
        items: items,
        skipCache: skipCache,
      ));

      final text = _redactor.unredact(response.text, joined.mapping).trim();
      if (response.refused || text.isEmpty) return CommentaryRefused(response.violations);
      if (text.length > SectionAiStore.maxTextLength) {
        return const CommentaryUnavailable('The commentary came back too long to keep. Try again.');
      }

      final enhancement = SectionAiEnhancement.suggested(
        previous: previous,
        suggestion: text,
        baseHash: input.baseHash,
        model: response.model,
        promptVersion: response.promptVersion,
      );
      await _store.save(surveyId, screenId, enhancement);
      return CommentarySuggested(enhancement, disclaimer: response.disclaimer);
    } catch (e) {
      AppLogger.w(_tag, 'Commentary not available: $e');
      if (e is NetworkException) {
        return const CommentaryUnavailable('There is no internet connection right now.', offline: true);
      }
      return const CommentaryUnavailable('AI commentary is not available right now. Your inspection is saved; try again later.');
    }
  }

  /// The surveyor edits the text. It stays undecided until they accept it.
  Future<SectionAiEnhancement> edit(String surveyId, String screenId, SectionAiEnhancement current, String text) async {
    final next = current.withEdit(text);
    await _store.save(surveyId, screenId, next);
    return next;
  }

  Future<SectionAiEnhancement> approve(String surveyId, String screenId, SectionAiEnhancement current) async {
    final next = current.approve();
    await _store.save(surveyId, screenId, next);
    return next;
  }

  Future<SectionAiEnhancement> reject(String surveyId, String screenId, SectionAiEnhancement current) async {
    final next = current.reject();
    await _store.save(surveyId, screenId, next);
    return next;
  }
}
