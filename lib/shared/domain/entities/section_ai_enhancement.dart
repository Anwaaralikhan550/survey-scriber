import 'dart:convert';

/// The field key under which a screen keeps its AI commentary. It is stored as one more answer of the screen, so it
/// travels through the same save, sync and pull as every answer; it is never a form field.
const String kAiEnhancementKey = 'ai_enhancement';

enum AiEnhancementStatus {
  /// The AI proposed this text; the surveyor has not decided.
  suggested,

  /// The surveyor accepted it (as proposed or after editing). Only this prints in the report.
  approved,

  /// The surveyor turned it down.
  rejected,
}

/// What the AI wrote for one inspection screen and what the surveyor did with it.
///
/// The surveyor's own observation (the screen's answers, notes and sentences) is never changed by this: the commentary sits
/// beside it. [baseHash] is a fingerprint of what the AI was given, so a later change to the observation shows.
class SectionAiEnhancement {
  const SectionAiEnhancement({
    required this.rev,
    required this.status,
    required this.suggestion,
    required this.baseHash,
    this.edited,
    this.model,
    this.promptVersion,
    this.generatedAt,
    this.decidedAt,
  });

  /// Counts every change, so a copy that arrives late from another device cannot replace a newer one.
  final int rev;
  final AiEnhancementStatus status;

  /// The text as the AI wrote it. Kept even after the surveyor edits it.
  final String suggestion;

  /// The surveyor's own version of [suggestion], if they changed it.
  final String? edited;

  /// Fingerprint of the observation the AI was given.
  final String baseHash;
  final String? model;
  final String? promptVersion;
  final DateTime? generatedAt;
  final DateTime? decidedAt;

  /// What the report prints: the surveyor's version if there is one, otherwise the AI's, and only once approved.
  String? get approvedText {
    if (status != AiEnhancementStatus.approved) return null;
    final own = edited?.trim();
    final text = own != null && own.isNotEmpty ? own : suggestion.trim();
    return text.isEmpty ? null : text;
  }

  /// The text to show for review: the surveyor's version if there is one.
  String get workingText {
    final own = edited?.trim();
    return own != null && own.isNotEmpty ? own : suggestion;
  }

  /// True when the observation is no longer the one the AI wrote for.
  bool isStale(String currentBaseHash) => baseHash != currentBaseHash;

  SectionAiEnhancement copyWith({
    int? rev,
    AiEnhancementStatus? status,
    String? suggestion,
    String? edited,
    bool clearEdited = false,
    String? baseHash,
    DateTime? decidedAt,
  }) =>
      SectionAiEnhancement(
        rev: rev ?? this.rev,
        status: status ?? this.status,
        suggestion: suggestion ?? this.suggestion,
        edited: clearEdited ? null : (edited ?? this.edited),
        baseHash: baseHash ?? this.baseHash,
        model: model,
        promptVersion: promptVersion,
        generatedAt: generatedAt,
        decidedAt: decidedAt ?? this.decidedAt,
      );

  /// A new suggestion from the AI replaces whatever was there; it starts undecided.
  static SectionAiEnhancement suggested({
    required SectionAiEnhancement? previous,
    required String suggestion,
    required String baseHash,
    String? model,
    String? promptVersion,
    DateTime? now,
  }) =>
      SectionAiEnhancement(
        rev: (previous?.rev ?? 0) + 1,
        status: AiEnhancementStatus.suggested,
        suggestion: suggestion,
        baseHash: baseHash,
        model: model,
        promptVersion: promptVersion,
        generatedAt: now ?? DateTime.now(),
      );

  /// The surveyor edits the text (it stays undecided until they accept it).
  SectionAiEnhancement withEdit(String text) => SectionAiEnhancement(
        rev: rev + 1,
        status: status == AiEnhancementStatus.approved ? AiEnhancementStatus.suggested : status,
        suggestion: suggestion,
        edited: text,
        baseHash: baseHash,
        model: model,
        promptVersion: promptVersion,
        generatedAt: generatedAt,
      );

  SectionAiEnhancement approve({DateTime? now}) => SectionAiEnhancement(
        rev: rev + 1,
        status: AiEnhancementStatus.approved,
        suggestion: suggestion,
        edited: edited,
        baseHash: baseHash,
        model: model,
        promptVersion: promptVersion,
        generatedAt: generatedAt,
        decidedAt: now ?? DateTime.now(),
      );

  SectionAiEnhancement reject({DateTime? now}) => SectionAiEnhancement(
        rev: rev + 1,
        status: AiEnhancementStatus.rejected,
        suggestion: suggestion,
        edited: edited,
        baseHash: baseHash,
        model: model,
        promptVersion: promptVersion,
        generatedAt: generatedAt,
        decidedAt: now ?? DateTime.now(),
      );

  /// Which of two copies of the same screen's commentary is kept: the one with the higher [rev]; at the same [rev] the
  /// decided one beats the undecided one, approved beats rejected, then the later decision; otherwise [local] stays.
  static SectionAiEnhancement merge(SectionAiEnhancement local, SectionAiEnhancement remote) {
    if (remote.rev != local.rev) return remote.rev > local.rev ? remote : local;
    int rank(SectionAiEnhancement e) => switch (e.status) {
          AiEnhancementStatus.approved => 2,
          AiEnhancementStatus.rejected => 1,
          AiEnhancementStatus.suggested => 0,
        };
    if (rank(remote) != rank(local)) return rank(remote) > rank(local) ? remote : local;
    final a = remote.decidedAt ?? remote.generatedAt;
    final b = local.decidedAt ?? local.generatedAt;
    if (a != null && b != null && a.isAfter(b)) return remote;
    return local;
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'rev': rev,
        'status': status.name,
        'suggestion': suggestion,
        if (edited != null) 'edited': edited,
        'baseHash': baseHash,
        if (model != null) 'model': model,
        if (promptVersion != null) 'promptVersion': promptVersion,
        if (generatedAt != null) 'generatedAt': generatedAt!.toUtc().toIso8601String(),
        if (decidedAt != null) 'decidedAt': decidedAt!.toUtc().toIso8601String(),
      };

  String toJsonString() => jsonEncode(toJson());

  /// Null for a missing, empty or unreadable value (a screen with no commentary).
  static SectionAiEnhancement? tryParse(String? source) {
    if (source == null || source.trim().isEmpty) return null;
    try {
      final j = jsonDecode(source);
      if (j is! Map<String, dynamic>) return null;
      final status = AiEnhancementStatus.values.where((s) => s.name == j['status']).firstOrNull;
      final suggestion = j['suggestion'];
      final baseHash = j['baseHash'];
      if (status == null || suggestion is! String || baseHash is! String) return null;
      return SectionAiEnhancement(
        rev: (j['rev'] as num?)?.toInt() ?? 1,
        status: status,
        suggestion: suggestion,
        edited: j['edited'] as String?,
        baseHash: baseHash,
        model: j['model'] as String?,
        promptVersion: j['promptVersion'] as String?,
        generatedAt: DateTime.tryParse(j['generatedAt'] as String? ?? ''),
        decidedAt: DateTime.tryParse(j['decidedAt'] as String? ?? ''),
      );
    } catch (_) {
      return null;
    }
  }
}
