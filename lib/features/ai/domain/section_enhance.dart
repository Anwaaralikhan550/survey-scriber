/// Request and response of `POST /ai/section-enhance`: the Level 3 commentary of one inspection screen.
///
/// The request carries what the surveyor recorded as items with ids; the answer's parts cite those ids.
library;

/// What an item is: the surveyor's choice, a sentence already prepared for the report, a note, a measurement, a limitation
/// of the inspection, or a summary of another screen of the same survey.
enum EnhanceItemKind { observation, phrase, note, limitation, measurement, related }

class EnhanceItemInput {
  const EnhanceItemInput({required this.id, required this.kind, required this.text, this.label});

  final String id;
  final EnhanceItemKind kind;
  final String? label;
  final String text;

  EnhanceItemInput withText(String newText) => EnhanceItemInput(id: id, kind: kind, text: newText, label: label);

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        if (label != null && label!.trim().isNotEmpty) 'label': label,
        'text': text,
      };
}

class SectionEnhanceRequest {
  const SectionEnhanceRequest({
    required this.surveyId,
    required this.screenId,
    required this.screenTitle,
    required this.items,
    this.skipCache = false,
  });

  final String surveyId;
  final String screenId;
  final String screenTitle;
  final List<EnhanceItemInput> items;
  final bool skipCache;

  Map<String, dynamic> toJson() => {
        'surveyId': surveyId,
        'surveyLevel': 'LEVEL_3',
        'screenId': screenId,
        'screenTitle': screenTitle,
        'items': [for (final i in items) i.toJson()],
        if (skipCache) 'skipCache': true,
      };
}

class SectionEnhanceViolation {
  const SectionEnhanceViolation({required this.code, required this.message});

  final String code;
  final String message;

  factory SectionEnhanceViolation.fromJson(Map<String, dynamic> json) => SectionEnhanceViolation(
        code: json['code'] as String? ?? '',
        message: json['message'] as String? ?? '',
      );
}

class SectionEnhanceResponse {
  const SectionEnhanceResponse({
    required this.text,
    required this.refused,
    this.violations = const [],
    this.model,
    this.promptVersion,
    this.fromCache = false,
    this.disclaimer,
  });

  /// The commentary as plain paragraphs; empty when the safeguards refused the model's answer.
  final String text;
  final bool refused;
  final List<SectionEnhanceViolation> violations;
  final String? model;
  final String? promptVersion;
  final bool fromCache;
  final String? disclaimer;

  factory SectionEnhanceResponse.fromJson(Map<String, dynamic> json) => SectionEnhanceResponse(
        text: json['text'] as String? ?? '',
        refused: json['refused'] as bool? ?? false,
        violations: [
          for (final v in (json['violations'] as List<dynamic>? ?? const []))
            SectionEnhanceViolation.fromJson(v as Map<String, dynamic>),
        ],
        model: json['model'] as String?,
        promptVersion: json['promptVersion'] as String?,
        fromCache: json['fromCache'] as bool? ?? false,
        disclaimer: json['disclaimer'] as String?,
      );
}

/// The call to the backend, kept apart from [AiRepository] so the other AI features are untouched.
abstract class SectionEnhanceApi {
  Future<SectionEnhanceResponse> enhanceSection(SectionEnhanceRequest request);
}
