/// Singular or plural wording of a report sentence, decided by code from what the surveyor ticked (no AI).
///
/// A bank sentence can carry structured placeholders instead of awkward forms such as "door(s)" or "require(s)":
///
///   `{item:door}`         a noun; "door" for one thing, "doors" for several. `{item:child|children}` names the plural.
///                         More than one word is fine: `{item:chimney stack}` makes "chimney stacks".
///   `{verb:requires}`     a verb given in its singular form; "requires" for one, "require" for several.
///                         `{verb:is}` makes is/are, `{verb:has}` has/have, `{verb:does}` does/do, `{verb:was}` was/were.
///   `{pron:it}`           it/they; also its/their, itself/themselves, this/these, that/those.
///   `{art:a}`             "a" or "an" in front of the next word for one thing, nothing for several.
///
/// A capital in the kind (`{Item:door}`, `{Pron:it}`, `{Art:a}`) capitalises the result, for a sentence start.
///
/// The number is a bool: several (true), one (false), or not known (null). Where it is not known the sentence reads as the
/// bank has always read: `door(s)`, `require(s)`, `is/are`, `it/they`, no article.
///
/// Placeholders are lower case with a colon, so they never meet the `{UPPER_CASE}` blanks the engine fills from the answers.
/// Resolve after the blanks are filled: an article looks at the word that follows it.
library;

class Grammar {
  Grammar._();

  static const Map<String, String> _irregularPlurals = {
    'child': 'children',
    'man': 'men',
    'woman': 'women',
    'person': 'people',
    'foot': 'feet',
    'tooth': 'teeth',
    'mouse': 'mice',
    'louse': 'lice',
    'leaf': 'leaves',
    'loaf': 'loaves',
    'knife': 'knives',
    'life': 'lives',
    'wife': 'wives',
    'shelf': 'shelves',
    'half': 'halves',
    'wolf': 'wolves',
    'thief': 'thieves',
    'self': 'selves',
    'calf': 'calves',
    'basis': 'bases',
    'axis': 'axes',
    'analysis': 'analyses',
    'crisis': 'crises',
    'thesis': 'theses',
    'criterion': 'criteria',
    'phenomenon': 'phenomena',
    'fungus': 'fungi',
    'cactus': 'cacti',
    'matrix': 'matrices',
    'index': 'indices',
    'appendix': 'appendices',
  };

  static const Set<String> _sameInBoth = {'sheep', 'series', 'species', 'fish', 'deer', 'aircraft'};

  static const Set<String> _oPlusEs = {'potato', 'tomato', 'hero', 'echo', 'veto', 'volcano', 'torpedo'};

  /// Verbs whose singular and plural forms are not a plain add/remove of "s".
  static const Map<String, String> _irregularVerbs = {
    'is': 'are',
    'was': 'were',
    'has': 'have',
    'does': 'do',
    'goes': 'go',
  };

  static const Map<String, List<String>> _pronouns = {
    'it': ['it', 'they'],
    'its': ['its', 'their'],
    'itself': ['itself', 'themselves'],
    'this': ['this', 'these'],
    'that': ['that', 'those'],
  };

  /// The plural of [noun]; with several words only the last one changes ("chimney stack" gives "chimney stacks").
  static String plural(String noun) {
    final trimmed = noun.trim();
    if (trimmed.isEmpty) return trimmed;
    final at = trimmed.lastIndexOf(' ');
    final head = at < 0 ? '' : trimmed.substring(0, at + 1);
    final word = at < 0 ? trimmed : trimmed.substring(at + 1);
    return head + _pluralWord(word);
  }

  static String _pluralWord(String word) {
    final lower = word.toLowerCase();
    if (_sameInBoth.contains(lower)) return word;
    final irregular = _irregularPlurals[lower];
    if (irregular != null) return _matchCase(word, irregular);
    if (RegExp(r'(s|x|z|ch|sh)$').hasMatch(lower)) return '${word}es';
    if (RegExp(r'[^aeiou]y$').hasMatch(lower)) return '${word.substring(0, word.length - 1)}ies';
    if (_oPlusEs.contains(lower)) return '${word}es';
    return '${word}s';
  }

  /// [replacement] in the capitalisation of [original] ("Leaf" gives "Leaves").
  static String _matchCase(String original, String replacement) =>
      original.isNotEmpty && original[0] == original[0].toUpperCase() && original[0] != original[0].toLowerCase()
          ? replacement[0].toUpperCase() + replacement.substring(1)
          : replacement;

  /// The form of a verb for several things, from its singular form ("requires" gives "require", "is" gives "are").
  static String pluralVerb(String singular) {
    final lower = singular.toLowerCase();
    final irregular = _irregularVerbs[lower];
    if (irregular != null) return _matchCase(singular, irregular);
    if (lower.length > 4 && lower.endsWith('ies')) return '${singular.substring(0, singular.length - 3)}y';
    if (lower.endsWith('ies')) return singular.substring(0, singular.length - 1);
    if (RegExp(r'(sses|shes|ches|xes|zes|oes)$').hasMatch(lower)) return singular.substring(0, singular.length - 2);
    if (lower.endsWith('s')) return singular.substring(0, singular.length - 1);
    return singular;
  }

  /// "an" before a vowel sound, otherwise "a".
  static String indefiniteArticle(String nextWord) {
    final w = nextWord.replaceAll(RegExp(r'^[^A-Za-z0-9]+'), '');
    if (w.isEmpty) return 'a';
    final lower = w.toLowerCase();
    const anFirst = ['hour', 'honest', 'honour', 'heir'];
    if (anFirst.any(lower.startsWith)) return 'an';
    const aFirst = ['uni', 'use', 'usu', 'uti', 'eur', 'one', 'once', 'ubiq', 'upvc'];
    if (aFirst.any(lower.startsWith)) return 'a';
    // An all-capital word is read letter by letter: "an MOT", "a PVC".
    if (w.length > 1 && w == w.toUpperCase() && RegExp(r'^[A-Z]+$').hasMatch(w)) {
      return 'AEFHILMNORSX'.contains(w[0]) ? 'an' : 'a';
    }
    return 'aeiou'.contains(lower[0]) ? 'an' : 'a';
  }

  static List<String> pronounForms(String word) => _pronouns[word.toLowerCase()] ?? const [];
}

/// Fills the structured placeholders of a sentence for one thing, several things, or a number that is not known.
class GrammarTemplate {
  GrammarTemplate._();

  /// `{kind:argument}` or `{kind:one|several}`, the kind being item, verb, pron or art, in either case.
  static final RegExp _placeholder = RegExp(r'\{([A-Za-z]+):([^{}|]*)(?:\|([^{}]*))?\}');

  static const Set<String> _kinds = {'item', 'verb', 'pron', 'art'};

  static bool _isOurs(Match m) => _kinds.contains(m.group(1)!.toLowerCase());

  /// True when [text] has at least one structured placeholder.
  static bool hasPlaceholders(String text) => _placeholder.allMatches(text).any(_isOurs);

  /// [text] with every structured placeholder filled for [plural]: several (true), one (false), not known (null).
  /// Text without placeholders comes back as it is.
  static String resolve(String text, bool? plural) => _resolve(text, plural, articleBeforeBlank: null);

  static const String _art = '\u0001'; // an article, lower case
  static const String _artCap = '\u0002'; // an article at a sentence start

  static String _resolve(String text, bool? plural, {required String? articleBeforeBlank}) {
    if (!hasPlaceholders(text)) return text;
    // Nouns, verbs and pronouns first; the articles then look at the word that really follows.
    final first = StringBuffer();
    var last = 0;
    for (final m in _placeholder.allMatches(text)) {
      if (!_isOurs(m)) continue;
      first.write(text.substring(last, m.start));
      last = m.end;
      final kind = m.group(1)!;
      final capital = kind[0] == kind[0].toUpperCase();
      if (kind.toLowerCase() == 'art') {
        first.write(capital ? _artCap : _art);
        continue;
      }
      final word = _word(kind.toLowerCase(), m.group(2)!.trim(), m.group(3)?.trim(), plural);
      first.write(capital ? _capitalise(word) : word);
    }
    first.write(text.substring(last));
    final mid = first.toString();
    if (!mid.contains(_art) && !mid.contains(_artCap)) return mid;

    final out = StringBuffer();
    var i = 0;
    var capitaliseNext = false;
    while (i < mid.length) {
      final ch = mid[i];
      if (ch != _art && ch != _artCap) {
        out.write(capitaliseNext ? _capitalise(ch) : ch);
        capitaliseNext = false;
        i++;
        continue;
      }
      final capital = ch == _artCap;
      i++;
      if (plural != false) {
        // several or not known: no article, and the space that followed it goes too
        while (i < mid.length && (mid[i] == ' ' || mid[i] == '\t')) {
          i++;
        }
        capitaliseNext = capital;
        continue;
      }
      final next = RegExp(r'^\s*(\S+)').firstMatch(mid.substring(i))?.group(1) ?? '';
      final article = next.startsWith('{') ? (articleBeforeBlank ?? 'a') : Grammar.indefiniteArticle(next);
      out.write(capital ? _capitalise(article) : article);
    }
    return out.toString();
  }

  static String _capitalise(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  static String _word(String kind, String arg, String? several, bool? plural) {
    switch (kind) {
      case 'item':
        final plur = (several == null || several.isEmpty) ? Grammar.plural(arg) : several;
        if (plural == true) return plur;
        if (plural == false) return arg;
        return '$arg(s)';
      case 'verb':
        final plur = (several == null || several.isEmpty) ? Grammar.pluralVerb(arg) : several;
        if (plural == true) return plur;
        if (plural == false) return arg;
        return arg == '${plur}s' ? '$plur(s)' : '$arg/$plur';
      case 'pron':
        final forms = Grammar.pronounForms(arg);
        if (forms.isEmpty) return arg;
        if (plural == true) return forms[1];
        if (plural == false) return forms[0];
        return '${forms[0]}/${forms[1]}';
      default: // art: written by the second pass
        return '';
    }
  }

  /// The sentence as it reads for one thing, for several, and when the number is not known. The matchers of the report use
  /// these to recognise a bank sentence in the printed text; an article in front of a blank can be "a" or "an".
  static Set<String> variants(String template) {
    if (!hasPlaceholders(template)) return {template};
    return {
      for (final p in const [false, true, null])
        for (final a in const ['a', 'an']) _resolve(template, p, articleBeforeBlank: a),
    };
  }
}
