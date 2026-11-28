/// Bank-driven sentences for the Valuation report.
///
/// A rule names one bank template (`VB.<screen>.<SUB>`) and says where each `{TOKEN}` of its text comes from: a group
/// of ticks (joined "a, b and c"), a dropdown, a typed text, a fixed word or a value the engine works out (a price in
/// words). The wording lives in the bank, so the admin portal changes it; the code only fills the blanks.
///
/// A rule prints nothing when its bank text is missing, empty or only spaces (that is how a sentence is switched off
/// in the portal), or when a token has no value and is not optional.
class ValuationToken {
  const ValuationToken(
    this.token, {
    this.options = const {},
    this.otherCheckbox,
    this.otherText,
    this.dropdown,
    this.text,
    this.lower = false,
    this.cap = false,
    this.constant,
    this.optional = false,
    this.fallback,
    this.computed = false,
  });

  /// Placeholder in the bank text, e.g. `{LIST}`.
  final String token;

  /// Tick id -> words printed (in this order).
  final Map<String, String> options;

  /// "Other" tick and the field with the typed words (printed in lower case, as the engine always did).
  final String? otherCheckbox;
  final String? otherText;

  /// Single-choice field; what the surveyor sees is printed (renamed option words included).
  final String? dropdown;

  /// Free-text field, printed as typed.
  final String? text;

  /// Print the dropdown or typed value in lower case.
  final bool lower;

  /// Capitalise the first letter (the token starts a sentence).
  final bool cap;

  /// A fixed word (never asked of the surveyor).
  final String? constant;

  /// With no value the token is removed instead of dropping the sentence.
  final bool optional;

  /// Printed when a text field was left empty.
  final String? fallback;

  /// The engine supplies the value (see `values` of [renderValuationRule]).
  final bool computed;
}

class ValuationRule {
  const ValuationRule(
    this.id,
    this.screen,
    this.sub,
    this.tokens, {
    this.isAre = false,
  });

  /// Name used by the engine and in test output.
  final String id;
  final String screen;
  final String sub;
  final List<ValuationToken> tokens;

  /// Replace `{IS_ARE}` with is/are from the number of items of the first token.
  final bool isAre;

  /// Bank key of the sentence.
  String get key => 'VB.$screen.$sub';
}

bool _isChecked(String? value) {
  final v = (value ?? '').trim().toLowerCase();
  return v == 'true' || v == '1' || v == 'yes';
}

String _toWords(List<String> items) {
  if (items.isEmpty) return '';
  if (items.length == 1) return items.first;
  return '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';
}

String _capitalizeFirst(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

String _tidy(String text) => text
    .replaceAll(' ', ' ')
    .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAllMapped(RegExp(r' +([.,;:])'), (m) => m[1]!)
    .trim();

/// The words of one token, in order. Empty when nothing is chosen.
List<String> valuationTokenItems(
  ValuationToken token,
  Map<String, String> answers,
  String Function(Map<String, String> answers, String field) say,
) {
  if (token.constant != null) return [token.constant!];
  if (token.dropdown != null) {
    // "Other" with nothing typed names nothing, so it prints nothing (never the word "other").
    final stored = (answers[token.dropdown] ?? '').trim().toLowerCase();
    final v = say(answers, token.dropdown!);
    if (v.isEmpty || (stored == 'other' && v.toLowerCase() == 'other')) return const [];
    return [token.lower ? v.toLowerCase() : v];
  }
  if (token.text != null) {
    final v = (answers[token.text] ?? '').trim();
    if (v.isEmpty) return token.fallback == null ? const [] : [token.fallback!];
    return [token.lower ? v.toLowerCase() : v];
  }
  final items = <String>[];
  token.options.forEach((id, label) {
    if (_isChecked(answers[id])) items.add(label);
  });
  if (token.otherCheckbox != null && token.otherText != null && _isChecked(answers[token.otherCheckbox])) {
    final typed = (answers[token.otherText] ?? '').trim();
    if (typed.isNotEmpty) items.add(typed.toLowerCase());
  }
  return items;
}

final RegExp _leftOver = RegExp(r'\{[A-Za-z0-9_]+\}');

/// The sentence of [rule], or null when there is nothing to print.
///
/// [bankText] gives the bank text of a key (null when the bank lacks it). [values] holds the words for tokens marked
/// `computed`.
String? renderValuationRule({
  required ValuationRule rule,
  required String? Function(String key) bankText,
  required Map<String, String> answers,
  required String Function(Map<String, String> answers, String field) say,
  Map<String, String> values = const {},
}) {
  var text = bankText(rule.key) ?? '';
  if (text.trim().isEmpty) return null;
  var count = 0;
  for (final token in rule.tokens) {
    if (token.computed) {
      final v = (values[token.token] ?? '').trim();
      if (v.isEmpty && !token.optional) return null;
      text = text.replaceAll(token.token, v);
      continue;
    }
    final items = valuationTokenItems(token, answers, say);
    if (items.isEmpty) {
      if (!token.optional) return null;
      text = text.replaceAll(token.token, '');
      continue;
    }
    if (count == 0) count = items.length;
    var value = _toWords(items);
    if (token.cap) value = _capitalizeFirst(value);
    text = text.replaceAll(token.token, value);
  }
  if (rule.isAre) text = text.replaceAll('{IS_ARE}', count > 1 ? 'are' : 'is');
  text = _tidy(text);
  // A token the code does not know (a typing slip in the portal) must never reach a client's report.
  if (text.isEmpty || _leftOver.hasMatch(text)) return null;
  return text;
}

/// Sentences (some possibly cleared) as one paragraph: cleared ones leave no gap, double space or stray mark.
String joinSentences(Iterable<String?> sentences) => [
      for (final s in sentences)
        if (s != null && _tidy(s).isNotEmpty) _tidy(s),
    ].join(' ');

/// The sentence of bank text [text] with each `{TOKEN}` of [values] filled in, or null when there is nothing to print.
///
/// Null when the text is missing or blank (switched off in the portal), when a value that is not in [optional] is
/// empty, or when a token the code does not know is left in the text (a typing slip in the portal).
String? fillValuationTemplate(
  String? text,
  Map<String, String> values, {
  Set<String> optional = const {},
}) {
  var out = text ?? '';
  if (out.trim().isEmpty) return null;
  for (final entry in values.entries) {
    final v = entry.value.trim();
    if (v.isEmpty && !optional.contains(entry.key)) return null;
    out = out.replaceAll(entry.key, v);
  }
  out = _tidy(out);
  if (out.isEmpty || _leftOver.hasMatch(out)) return null;
  return out;
}
