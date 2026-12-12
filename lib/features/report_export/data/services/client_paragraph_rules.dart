/// Paragraph breaks the client marked on the report (edit list, 2 Nov 2026).
///
/// Only the elements he named are affected. Inside them every labelled item
/// ("Condition:", "No repair required:", "Painted Walls:") starts a new
/// paragraph, including a second label inside one approved sentence. The approved
/// phrase bank is not changed; this runs on the finished text of the element.
library;

import '../../../property_inspection/domain/recommended_priority_lines.dart';
import 'pdf_shared_utils.dart';

const _chimneyGroup = 'group_e1_chimney_5';

const _constructionGroup = 'group_construction_2';

const _otherJoineryGroup = 'group_e8_other_joinery_and_finishes_31';

const clientParagraphGroups = <String>{
  _chimneyGroup,
  'group_e3_rain_water_goods_13',
  'group_e4_main_walls_15',
  'group_e5_windows_20',
  'group_e7_conservatory_and_porches_26',
  'group_e8_other_joinery_and_finishes_31',
};

final _labelStart =
    RegExp(r"(?<=[.!?)])\s+(?=[A-Z][A-Za-z0-9&/'() -]{0,48}:\s)");

final _priorityLine = RegExp(
  r'^(?:immediate|urgent|short-term|planned|monitor|investigate|recommended action / priority):\s',
  caseSensitive: false,
);

/// The "<value>: <meaning>" line (for example "Urgent: Action required urgently ...") a repair screen prints once a value
/// is chosen (client, 4 and 5 Dec 2026); the first bank of 4 Dec printed "Recommended Action / Priority: <value>".
/// Every repair screen has its own line, so equal lines inside one element are separate answers, not repeats.
/// The words of the line can be changed (renamed options, an edited line in the phrase portal): a line the engine made is
/// one whatever it says.
bool isRecommendedPriorityLine(String phrase) =>
    _priorityLine.hasMatch(phrase.trimLeft()) || RecommendedPriorityLines.wasMade(phrase);

List<String> applyClientParagraphRules(
  String groupId,
  List<String> phrases, {
  List<String> basement = const [],
}) {
  if (groupId == _insideOtherGroup) return _cellarParagraphs(phrases, basement);
  if (groupId == _constructionGroup) return _constructionParagraphs(phrases);
  if (!clientParagraphGroups.contains(groupId)) return phrases;
  final items = [
    for (final p in phrases)
      for (final item in p.split(_labelStart)) ..._splitRating(item),
  ];
  if (groupId == _otherJoineryGroup) return _otherJoineryParagraphs(items);
  return groupId == _chimneyGroup ? _chimneyParagraphs(items) : items;
}

// E8 Other Joinery and Finishes (client, 23 Nov 2026): Inspected and Not Inspected first, then Description,
// Decorations and Condition; Timber Weathering, Timber Decay and Defective Joinery sit above Asbestos Cement
// Components; Repair (and its Hazards line) is last.
const _otherJoineryOrder = <String>[
  'Inspected: ',
  'Not Inspected: ',
  'Description: ',
  'Decorations: ',
  'Condition: ',
  'Timber Weathering: ',
  'Timber Decay: ',
  'Defective Joinery',
  'Asbestos Cement Components: ',
  'General Maintenance: ',
];
const _otherJoineryRepair = <String>['Repair: ', 'Hazards: '];

List<String> _otherJoineryParagraphs(List<String> items) {
  int rank(String p) {
    final text = p.trimLeft();
    // A repair's priority line belongs to the Repair paragraph above it, so it follows Repair and Hazards.
    if (isRecommendedPriorityLine(text)) {
      return _otherJoineryOrder.length + 1 + _otherJoineryRepair.length;
    }
    final lead = _otherJoineryOrder.indexWhere(text.startsWith);
    if (lead >= 0) return lead;
    final tail = _otherJoineryRepair.indexWhere(text.startsWith);
    // Everything else (the leasehold paragraph, notes) stays after General Maintenance and before Repair.
    return tail >= 0
        ? _otherJoineryOrder.length + 1 + tail
        : _otherJoineryOrder.length;
  }

  final indexed = items.asMap().entries.toList()
    ..sort((a, b) {
      final byRank = rank(a.value).compareTo(rank(b.value));
      return byRank != 0 ? byRank : a.key.compareTo(b.key);
    });
  return [for (final e in indexed) e.value];
}

/// An element's condition rating sits directly under its heading (client, 3 Nov
/// 2026). The rating's fixed explanation, when it has one, stays right below it.
List<String> conditionRatingFirst(
  List<String> phrases,
  Set<String> explanations,
) {
  final top = <String>[];
  final rest = <String>[];
  for (var i = 0; i < phrases.length; i++) {
    if (!PdfSharedUtils.conditionRatingLine.hasMatch(phrases[i].trim())) {
      rest.add(phrases[i]);
      continue;
    }
    top.add(phrases[i]);
    // A note with no paragraph of its own can follow the explanation in one line.
    if (i + 1 < phrases.length &&
        explanations.any(phrases[i + 1].trimLeft().startsWith)) {
      top.add(phrases[++i]);
    }
  }
  return top.isEmpty ? phrases : [...top, ...rest];
}

// Cellar and Basement are two elements (client, 11 Nov 2026): each has his heading, then
// his paragraphs in his order. Basement follows Cellar.
const _insideOtherGroup = 'group_f9_other_81';
const _cellarHeading = '[[SUBHEADING]] Cellar';
const _basementHeading = '[[SUBHEADING]] Basement';
const _basementNotInspectedBank = 'Basement Not inspected: ';
const _basementConditionStart = 'Condition: Where visible, the basement appears';
const _cellarNotInspectedBank = 'Cellar/Basement Not inspected: ';
const _cellarConditionStart = 'Condition: Where visible, the cellar appears';
const _noDefectsLabel = ' No defects noted: ';
const _generalMaintenanceStart = 'General Maintenance: Ancillary internal areas';
const _cellarStarts = <String>[
  'Not inspected: The property has a cellar',
  'Walls: The property incorporates a cellar',
  'Floor: The floor is constructed of',
  _cellarConditionStart,
  'No defects noted: No significant defects requiring immediate attention were identified unless otherwise stated below. Routine maintenance is recommended.',
  'Not in use: The property has a cellar',
  'In use: The cellar or basement',
  'Unsuitable: The cellar or basement',
  'Flooded: The cellar or basement',
  'Damp: Dampness was noted on the',
  'Waterproofing failure: The extent of dampness',
  'Timber decay: Decay was noted',
];

/// The paragraphs of one element: the bank's label on the not-inspected sentence becomes
/// "Not inspected:", and the Condition sentence gives "No defects noted:" its own paragraph.
List<String> _elementItems(
  List<String> phrases,
  String notInspectedBank,
  String conditionStart,
) {
  final items = <String>[];
  for (final raw in phrases) {
    var phrase = raw;
    if (phrase.startsWith(notInspectedBank)) {
      phrase = 'Not inspected: ${phrase.substring(notInspectedBank.length)}';
    }
    final split =
        phrase.startsWith(conditionStart) ? phrase.indexOf(_noDefectsLabel) : -1;
    if (split > 0) {
      items
        ..add(phrase.substring(0, split))
        ..add(phrase.substring(split + 1));
    } else {
      items.add(phrase);
    }
  }
  return items;
}

List<String> _cellarParagraphs(List<String> phrases, List<String> basement) {
  final items =
      _elementItems(phrases, _cellarNotInspectedBank, _cellarConditionStart);
  final basementItems =
      _elementItems(basement, _basementNotInspectedBank, _basementConditionStart);
  final basementBlock = basementItems.isEmpty
      ? const <String>[]
      : [_basementHeading, ...basementItems];

  bool isCellar(String p) => _cellarStarts.any(p.startsWith);
  final first = items.indexWhere(isCellar);
  final general = items.indexWhere((p) => p.startsWith(_generalMaintenanceStart));
  if (first < 0) {
    if (basementBlock.isEmpty) return items;
    // No Cellar text: Basement goes before General Maintenance, or at the end.
    final at = general >= 0 ? general : items.length;
    return [...items.sublist(0, at), ...basementBlock, ...items.sublist(at)];
  }
  final last = items.lastIndexWhere(isCellar);

  final out = <String>[
    for (var i = 0; i < first; i++)
      if (i != general) items[i],
    _cellarHeading,
    for (var i = first; i <= last; i++)
      if (i != general) items[i],
    ...basementBlock,
    if (general >= 0) items[general],
    for (var i = last + 1; i < items.length; i++)
      if (i != general) items[i],
  ];
  return out;
}

// "Condition rating is: 1." stands alone (it prints bold), its explanation follows.
final _ratingThenText = RegExp(r'^(Condition rating is: [^.]+\.)\s+(.+)$', dotAll: true);

List<String> _splitRating(String item) {
  final match = _ratingThenText.firstMatch(item);
  return match == null ? [item] : [match.group(1)!, match.group(2)!];
}

// Chimney Description reads as one paragraph without the inner titles, and the
// flashing and flaunching condition sentences stay with the item they describe.
final _descriptionTitle = RegExp(r'^(Pots|Number|Location): ');
final _waterproofingCondition =
    RegExp(r'^Condition: (?=Where visible, the (flashings|flaunching) )');

List<String> _chimneyParagraphs(List<String> items) {
  final out = <String>[];
  int? descriptionAt;
  // The Description paragraph (client, 11 Dec 2026): how many stacks and where they are, then what they are built of and
  // that they are fitted with pots, then the rest (appearance, rendering).
  final built = <String>[];
  final pots = <String>[];
  final number = <String>[];
  final location = <String>[];
  var labelled = false;
  for (final raw in items) {
    final item = raw.replaceAll('stacks(s)', 'stack(s)');

    final isDescription = item.startsWith('Description: ');
    if (isDescription || _descriptionTitle.hasMatch(item)) {
      descriptionAt ??= out.length;
      if (descriptionAt == out.length) out.add('');
      final sentence = item.replaceFirst(_descriptionTitle, '');
      if (isDescription) {
        labelled = true;
        built.add(sentence.substring('Description: '.length));
      } else if (item.startsWith('Pots: ')) {
        pots.add(sentence);
      } else if (item.startsWith('Number: ')) {
        number.add(sentence);
      } else {
        location.add(sentence);
      }
      continue;
    }

    if (_waterproofingCondition.hasMatch(item)) {
      final sentence = item.replaceFirst(_waterproofingCondition, '');
      final parent = out.isEmpty ? '' : out.last;
      if (parent.startsWith('Flashings: ') || parent.startsWith('Flaunching: ')) {
        out.last = '$parent $sentence';
      } else {
        out.add(sentence);
      }
      continue;
    }

    out.add(item);
  }
  if (descriptionAt != null) {
    out[descriptionAt] = _stackDescription(labelled, built, pots, number, location);
  }
  return out;
}

final _builtOf = RegExp(r'^The chimney stack(?:\(s\)|s)? (?:are|is) (?:built|constructed) of ');
final _stackSubject = RegExp(r'^The chimney stack(?:\(s\)|s)? ');
final _sentenceEnd = RegExp(r'(?<=[.!?])\s+');

/// "Description: The property has one stack(s), and the chimney stack(s) are located at side of the building. The chimney
/// stack(s) are built of brick and is fitted with clay pots." The number and the place come first, what the stacks are built
/// of and the pots are one sentence, the rest of the description (appearance, rendering) follows.
String _stackDescription(bool labelled, List<String> built, List<String> pots, List<String> number, List<String> location) {
  final sentences = <String>[
    for (final b in built) ...b.split(_sentenceEnd),
  ];
  final builtOf = sentences.indexWhere(_builtOf.hasMatch);
  final parts = <String>[];
  final where = location.join(' ');
  final count = number.join(' ');
  if (count.isNotEmpty && where.isNotEmpty) {
    parts.add(_joinDescription(count, where));
  } else if (count.isNotEmpty || where.isNotEmpty) {
    parts.add(count.isNotEmpty ? count : where);
  }
  final potsSentence = pots.join(' ');
  final rest = [...sentences];
  if (builtOf >= 0) {
    final first = rest.removeAt(builtOf);
    if (potsSentence.isNotEmpty && _stackSubject.hasMatch(potsSentence)) {
      parts.add('${first.replaceFirst(RegExp(r'\.$'), '')} and ${potsSentence.replaceFirst(_stackSubject, '')}');
    } else {
      parts.add(first);
      if (potsSentence.isNotEmpty) parts.add(potsSentence);
    }
  } else if (potsSentence.isNotEmpty) {
    parts.add(potsSentence);
  }
  parts.addAll(rest);
  final text = parts.where((p) => p.trim().isNotEmpty).join(' ');
  return labelled ? 'Description: $text' : text;
}

/// "The property has two stacks" and "The chimney stacks are located ..."
/// become one sentence, as in the client's corrected text. The sentences read "stack(s)" when the number of stacks is
/// not known and "stack" or "stacks" when it is.
final _stacksLocated = RegExp(r'^The chimney stack(?:\(s\)|s)? (?:are|is) located');
final _stackNumber = RegExp(r'stack(?:\(s\)|s)?\.$');

String _joinDescription(String current, String next) {
  if (_stacksLocated.hasMatch(next) && _stackNumber.hasMatch(current)) {
    final number = current.substring(0, current.length - 1);
    return '$number, and the${next.substring(3)}';
  }
  return '$current $next';
}

// Construction (client, 11 Dec 2026): one continuous paragraph without the titles ("Type:", "Roof type:" ...), the
// external and the internal walls in one sentence. What else Construction says (visible inspection only, modern design,
// concrete advice) stays its own paragraph after it.
const _constructionTitles = <String>['Type', 'Roof type', 'Roof cover', 'External walls', 'Internal walls', 'Floors', 'Windows'];
final _constructionTitle = RegExp('^(${_constructionTitles.join('|')}): ');
final _externalWallsSentence = RegExp(r'^The external walls are constructed of .+\.$');
final _internalWallsSentence = RegExp(r'^Internal walls are constructed of (.+)\.$');

List<String> _constructionParagraphs(List<String> phrases) {
  final items = [
    for (final p in phrases) ...p.split(_labelStart),
  ];
  final byTitle = <String, String>{};
  final firstAt = items.indexWhere(_constructionTitle.hasMatch);
  if (firstAt < 0) return phrases;
  final rest = <String>[];
  final restAt = <int>[];
  for (var i = 0; i < items.length; i++) {
    final m = _constructionTitle.firstMatch(items[i]);
    if (m == null) {
      rest.add(items[i]);
      restAt.add(i);
      continue;
    }
    final title = m.group(1)!;
    final sentence = items[i].substring(m.end).trim();
    byTitle[title] = byTitle.containsKey(title) ? '${byTitle[title]} $sentence' : sentence;
  }
  final sentences = <String>[];
  for (final title in _constructionTitles) {
    final sentence = byTitle[title];
    if (sentence == null || sentence.isEmpty) continue;
    if (title == 'Internal walls' && sentences.isNotEmpty && byTitle.containsKey('External walls')) {
      final internal = _internalWallsSentence.firstMatch(sentence);
      if (internal != null && _externalWallsSentence.hasMatch(sentences.last)) {
        final external = sentences.removeLast();
        sentences.add('${external.substring(0, external.length - 1)}, and the internal walls are constructed of ${internal.group(1)}.');
        continue;
      }
    }
    sentences.add(sentence);
  }
  final paragraph = sentences.join(' ');
  // the paragraph takes the place of the first Construction sentence; the other paragraphs keep their order
  final out = <String>[];
  var placed = false;
  for (var i = 0; i < items.length; i++) {
    if (_constructionTitle.hasMatch(items[i])) {
      if (!placed) {
        out.add(paragraph);
        placed = true;
      }
    } else {
      out.add(items[i]);
    }
  }
  return out;
}

/// Grounds (client, 11 Dec 2026): the fencing of a garden belongs to that garden's sentence ("Front garden: The front garden is laid
/// to paving. The property boundaries are formed by timber fencing sections."). Only the phrases of one garden screen are given,
/// so a screen that has a fence and no finishes keeps its "Fencing:" line.
List<String> gardenWithFencing(List<String> phrases) {
  if (phrases.length < 2) return phrases;
  final fence = phrases.last;
  if (!fence.startsWith('Fencing: ') || phrases.first.startsWith('Fencing: ')) return phrases;
  final head = phrases.sublist(0, phrases.length - 1);
  return [
    ...head.sublist(0, head.length - 1),
    '${head.last} ${fence.substring('Fencing: '.length)}',
  ];
}
