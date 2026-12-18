// Level 3 plan, G2: the grammar resolver (spec 7.2): structured placeholders give singular or plural wording by code.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/grammar_resolver.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';

String one(String t) => GrammarTemplate.resolve(t, false);
String many(String t) => GrammarTemplate.resolve(t, true);
String unknown(String t) => GrammarTemplate.resolve(t, null);

void main() {
  group('Grammar.plural', () {
    const cases = {
      'window': 'windows',
      'door': 'doors',
      'porch': 'porches',
      'box': 'boxes',
      'glass': 'glasses',
      'balcony': 'balconies',
      'boundary': 'boundaries',
      'key': 'keys',
      'roof': 'roofs',
      'leaf': 'leaves',
      'shelf': 'shelves',
      'child': 'children',
      'potato': 'potatoes',
      'photo': 'photos',
      'basis': 'bases',
      'fish': 'fish',
      'sheep': 'sheep',
      'chimney stack': 'chimney stacks',
      'bay window': 'bay windows',
      'Leaf': 'Leaves',
    };
    cases.forEach((singular, plural) => test('$singular gives $plural', () => expect(Grammar.plural(singular), plural)));
  });

  group('Grammar.pluralVerb', () {
    const cases = {
      'requires': 'require',
      'appears': 'appear',
      'is': 'are',
      'was': 'were',
      'has': 'have',
      'does': 'do',
      'goes': 'go',
      'tries': 'try',
      'carries': 'carry',
      'dies': 'die',
      'passes': 'pass',
      'fixes': 'fix',
      'washes': 'wash',
      'Is': 'Are',
    };
    cases.forEach((singular, plural) => test('$singular gives $plural', () => expect(Grammar.pluralVerb(singular), plural)));
  });

  group('Grammar.indefiniteArticle', () {
    const cases = {
      'window': 'a',
      'extractor': 'an',
      'hour': 'an',
      'university': 'a',
      'unusual': 'an',
      'uPVC': 'a',
      'MOT': 'an',
      'PVC': 'a',
      'one': 'a',
      'Juliet': 'a',
      '': 'a',
    };
    cases.forEach((word, article) => test('"$word" takes $article', () => expect(Grammar.indefiniteArticle(word), article)));
  });

  group('GrammarTemplate.resolve', () {
    test('the example of the specification: noun and verb', () {
      const t = 'The {item:door} {verb:requires} adjustment.';
      expect(one(t), 'The door requires adjustment.');
      expect(many(t), 'The doors require adjustment.');
      expect(unknown(t), 'The door(s) require(s) adjustment.');
    });

    test('irregular verbs read is/are, has/have, does/do, was/were', () {
      expect(one('The {item:fan} {verb:is} working and {verb:has} a switch.'), 'The fan is working and has a switch.');
      expect(many('The {item:fan} {verb:is} working and {verb:has} a switch.'), 'The fans are working and have a switch.');
      expect(unknown('{verb:is} {verb:has} {verb:does} {verb:was}'), 'is/are has/have does/do was/were');
      expect(many('{verb:does} {verb:was}'), 'do were');
    });

    test('pronouns', () {
      expect(one('{Pron:it} should be repaired; {pron:its} frame is rotten.'), 'It should be repaired; its frame is rotten.');
      expect(many('{Pron:it} should be repaired; {pron:its} frame is rotten.'), 'They should be repaired; their frame is rotten.');
      expect(many('{pron:this} and {pron:that} and {pron:itself}'), 'these and those and themselves');
      expect(unknown('{pron:it}'), 'it/they');
    });

    test('an article is a or an for one thing, and nothing for several or when not known', () {
      expect(one('The property has {art:a} {item:balcony}.'), 'The property has a balcony.');
      expect(one('There is {art:a} {item:extractor fan}.'), 'There is an extractor fan.');
      expect(many('The property has {art:a} {item:balcony}.'), 'The property has balconies.');
      expect(unknown('The property has {art:a} {item:balcony}.'), 'The property has balcony(s).');
    });

    test('a capital in the kind capitalises the result, also after a dropped article', () {
      expect(one('{Art:a} {item:window} {verb:is} damaged.'), 'A window is damaged.');
      expect(many('{Art:a} {item:window} {verb:is} damaged.'), 'Windows are damaged.');
      expect(many('{Item:window} {verb:is} damaged.'), 'Windows are damaged.');
      expect(many('{Art:a} juliet {item:balcony}'), 'Juliet balconies');
    });

    test('the plural can be given, and several words are fine', () {
      expect(many('{item:child|children} {verb:is} here'), 'children are here');
      expect(one('{item:child|children} {verb:is} here'), 'child is here');
      expect(many('The {item:chimney stack} {verb:is} sound.'), 'The chimney stacks are sound.');
    });

    test('the blanks of the engine and the old "(s)" are left alone', () {
      const t = 'The {item:window} in the {FIRE_LOCATIONS} {verb:is} damaged, door(s) too.';
      expect(many(t), 'The windows in the {FIRE_LOCATIONS} are damaged, door(s) too.');
      expect(one(t), 'The window in the {FIRE_LOCATIONS} is damaged, door(s) too.');
    });

    test('an article in front of a blank takes the word the blank is later filled with', () {
      // resolved after the blank is filled, as the engine does
      expect(one('{art:a} elm {item:fence}'), 'an elm fence');
      expect(GrammarTemplate.variants('{art:a} {FENCE_TYPE} {item:fence}'), containsAll(['a {FENCE_TYPE} fence', 'an {FENCE_TYPE} fence']));
    });

    test('anything that is not a placeholder of ours comes back unchanged', () {
      const t = 'Text with {UPPER_CASE}, {foo:bar}, (s) and {IS_ARE} stays.';
      expect(GrammarTemplate.hasPlaceholders(t), isFalse);
      expect(one(t), t);
      expect(many(t), t);
      expect(unknown(t), t);
    });

    test('variants list the wordings a matcher has to accept', () {
      expect(GrammarTemplate.variants('The {item:door} {verb:requires} adjustment.'), {
        'The door requires adjustment.',
        'The doors require adjustment.',
        'The door(s) require(s) adjustment.',
      });
      expect(GrammarTemplate.variants('No placeholders.'), {'No placeholders.'});
    });
  });

  group('number agreement of existing rules is untouched', () {
    test('a rule with fixes gives the same variants plus the structured ones', () {
      final a = kNumberAgreement['e1_stack_construction']!;
      const bankText = 'The chimney stack(s) are constructed of {CS_STACK_CONSTRUCTION}.';
      final v = a.variants(bankText);
      expect(v, contains(bankText));
      expect(v, contains('The chimney stack is constructed of {CS_STACK_CONSTRUCTION}.'));
      expect(v, contains('The chimney stacks are constructed of {CS_STACK_CONSTRUCTION}.'));
    });

    test('bankTextVariants with no agreement is the text and its structured wordings', () {
      expect(bankTextVariants('Plain text.', null), {'Plain text.'});
      expect(bankTextVariants('The {item:door} {verb:is} open.', null), {
        'The {item:door} {verb:is} open.',
        'The door is open.',
        'The doors are open.',
        'The door(s) is/are open.',
      });
    });
  });

  group('in the engine', () {
    const screen = 'activity_outside_property_other_other_external__construction__4';
    const key = '{E_OTHER_AREA}::{E9_JULIET}';
    final bank = (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, v.toString()));

    List<String> phrases(String text, Map<String, String> answers) {
      final engine = InspectionPhraseEngine({...bank, key: text});
      return engine.buildPhrases(screen, answers);
    }

    const structured = '{Art:a} Juliet {item:balcony} {verb:is} formed in {E9_JULIET_MATERIALS} materials.';

    test('one ticked choice counts one thing', () {
      expect(phrases(structured, {'e94c_steel': 'true'}).join(' '), contains('A Juliet balcony is formed in steel materials.'));
    });

    test('two ticked choices count several things', () {
      expect(phrases(structured, {'e94c_steel': 'true', 'e94c_glass': 'true'}).join(' '),
          contains('Juliet balconies are formed in steel and glass materials.'));
    });

    test('words typed under Other that name several things leave the number not known', () {
      final out = phrases(structured, {'e94c_other': 'true', 'e94c_other_text': 'steel and glass'}).join(' ');
      expect(out, contains('Juliet balcony(s) is/are formed in'));
      expect(out, isNot(contains('{')));
    });

    test('the sentence as the bank has it today still prints as before', () {
      final today = bank[key]!;
      expect(today, contains('(s)'));
      final out = phrases(today, {'e94c_steel': 'true'}).join(' ');
      expect(out, contains('balcony(s)'));
    });

    test('a placeholder is never printed as braces, whichever way the sentence is made', () {
      final out = phrases('{Item:balcony} {verb:is} {E9_JULIET_MATERIALS}.', {'e94c_steel': 'true'}).join(' ');
      expect(out, isNot(contains('{item')));
      expect(out, isNot(contains('{Item')));
      expect(out, isNot(contains('{verb')));
    });
  });
}
