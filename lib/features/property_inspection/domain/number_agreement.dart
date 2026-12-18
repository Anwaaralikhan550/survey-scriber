/// Singular or plural wording of the bank sentences that carry "(s)" (client file "Valuation Edit Dec3 (1).docx", 4 Dec 2026:
/// "The bathroom(s) is/are ..." should read "The bathroom is ..." or "The bathrooms are ...", deterministic, no AI,
/// existing entries stay valid).
///
/// A sentence is resolved only where the surveyor's own answers say how many there are: the number of ticked choices of the
/// token that lists the things (rooms, locations, features), or the "Number of stacks" dropdown. Where the number is not known
/// the sentence stays exactly as it is today, "(s)" included. The table below is keyed by the rule that prints the sentence;
/// each fix names a fragment of the bank text and its singular and plural wording. A fragment the bank text no longer has
/// (the client edited it in the portal) is left alone.
library;

import 'grammar_resolver.dart';

/// One fragment of a bank sentence and how it reads for one thing and for several.
class AgreementFix {
  const AgreementFix(this.from, this.singular, this.plural);

  /// The fragment as the bank has it, "(s)" included.
  final String from;
  final String singular;
  final String plural;
}

/// How a rule's sentence is made singular or plural, and where the number comes from.
class NumberAgreement {
  const NumberAgreement({this.countToken, this.countField, required this.fixes})
      : assert((countToken == null) != (countField == null));

  /// Placeholder of the token whose ticked choices are counted, e.g. `{FIRE_LOCATIONS}`.
  final String? countToken;

  /// Dropdown of the same screen that holds the number: One, Two, Three or Multiple.
  final String? countField;

  final List<AgreementFix> fixes;

  /// [template] worded for one ([plural] false) or several things.
  String apply(String template, bool plural) {
    var out = template;
    for (final f in fixes) {
      out = out.replaceAll(f.from, plural ? f.plural : f.singular);
    }
    return out;
  }

  /// The bank text as it stands and as it reads for one and for several things: what a matcher of the bank's templates has
  /// to accept for this sentence.
  List<String> variants(String template) {
    final one = apply(template, false);
    final several = apply(template, true);
    // A sentence may also carry structured placeholders (grammar_resolver.dart): their wordings count too.
    return {
      template,
      one,
      several,
      ...GrammarTemplate.variants(template),
      ...GrammarTemplate.variants(one),
      ...GrammarTemplate.variants(several),
    }.toList();
  }

  /// Several (true), one (false) or not known (null) from the value of a "Number of stacks" dropdown.
  static bool? ofNumberDropdown(String? value) {
    switch ((value ?? '').trim().toLowerCase()) {
      case 'one':
        return false;
      case 'two':
      case 'three':
      case 'multiple':
        return true;
    }
    return null;
  }

  static final _namesSeveral = RegExp(r'[,;&/]|\band\b|\bplus\b', caseSensitive: false);

  /// Words typed under "Other" can name several things in one item ("kitchen and utility"): the number is then not known.
  static bool typedWordsNameSeveral(String item) => _namesSeveral.hasMatch(item);
}

/// The sentences whose number the answers decide, by rule id (the Inspection rule and the Valuation sentence made from it).
const Map<String, NumberAgreement> kNumberAgreement = {
  // E1 Chimney stacks: "Number of stacks" on the stacks screen
  'e1_stack_construction': NumberAgreement(countField: 'actv_stack_number', fixes: [
    AgreementFix('The chimney stack(s) are constructed of', 'The chimney stack is constructed of', 'The chimney stacks are constructed of'),
  ]),
  'e1_stack_appearance': NumberAgreement(countField: 'actv_stack_number', fixes: [
    AgreementFix('The chimney stack(s) appear', 'The chimney stack appears', 'The chimney stacks appear'),
  ]),
  'e1_stack_pots': NumberAgreement(countField: 'actv_stack_number', fixes: [
    AgreementFix('The chimney stack(s) are fitted with', 'The chimney stack is fitted with', 'The chimney stacks are fitted with'),
  ]),
  'e1l_number': NumberAgreement(countField: 'actv_stack_number', fixes: [
    AgreementFix('stacks(s)', 'stack', 'stacks'),
  ]),
  'e1l_removed': NumberAgreement(countToken: '{CS_REMOVED_LOCATIONS}', fixes: [
    AgreementFix('The chimney stack(s) or pots', 'The chimney stack or pots', 'The chimney stacks or pots'),
    AgreementFix('the removed chimney stack(s) received', 'the removed chimney stack received', 'the removed chimney stacks received'),
  ]),
  'e1l_poor': NumberAgreement(countToken: '{CS_POOR_LOCATIONS}', fixes: [
    AgreementFix('The chimney stack(s) on the', 'The chimney stack on the', 'The chimney stacks on the'),
    AgreementFix('of the building are in poor condition', 'of the building is in poor condition', 'of the building are in poor condition'),
  ]),
  'e1l_location': NumberAgreement(countToken: '{CS_LOCATIONS}', fixes: [
    AgreementFix('The chimney stack(s) are located to the', 'The chimney stack is located to the', 'The chimney stacks are located to the'),
  ]),
  // E2 Roof Covering
  'e2_struct_defect': NumberAgreement(countToken: '{RC_ROOF_INVESTIGATE_LOCATION}', fixes: [
    AgreementFix('roof slope(s) of the building', 'roof slope of the building', 'roof slopes of the building'),
  ]),
  // E4 Main Walls
  'e4_mv_recurring': NumberAgreement(countToken: '{MOVE_LOCATIONS_RECURRING}', fixes: [
    AgreementFix('The outside wall(s) to the', 'The outside wall to the', 'The outside walls to the'),
    AgreementFix('{MOVE_LOCATIONS_RECURRING} have been repaired', '{MOVE_LOCATIONS_RECURRING} has been repaired', '{MOVE_LOCATIONS_RECURRING} have been repaired'),
  ]),
  // E5 Windows
  'e5_fire_trap': NumberAgreement(countToken: '{FIRE_LOCATIONS}', fixes: [
    AgreementFix('The design of the window(s) does not provide', 'The design of the window does not provide', 'The design of the windows does not provide'),
    AgreementFix('The affected window(s) in the', 'The affected window in the', 'The affected windows in the'),
    AgreementFix('{FIRE_LOCATIONS} have {FIRE_OPENINGS}', '{FIRE_LOCATIONS} has {FIRE_OPENINGS}', '{FIRE_LOCATIONS} have {FIRE_OPENINGS}'),
  ]),
  // E7 Conservatory and Porches
  'e7c_floor': NumberAgreement(countToken: '{CP_FLOOR_COVERING}', fixes: [
    AgreementFix('{CP_FLOOR_COVERING} covering(s)', '{CP_FLOOR_COVERING} covering', '{CP_FLOOR_COVERING} coverings'),
  ]),
  'e7p_floor': NumberAgreement(countToken: '{CP_FLOOR_COVERING}', fixes: [
    AgreementFix('{CP_FLOOR_COVERING} covering(s)', '{CP_FLOOR_COVERING} covering', '{CP_FLOOR_COVERING} coverings'),
  ]),
  'e7c_loc': NumberAgreement(countToken: '{CP_LOCATIONS}', fixes: [
    AgreementFix('The conservatory(s) is located', 'The conservatory is located', 'The conservatories are located'),
  ]),
  // E9 Other areas
  'e9_r_rails': NumberAgreement(countToken: '{E9_R_STRUCTURES}', fixes: [
    AgreementFix('The handrail(s) of the {E9_R_STRUCTURES} are', 'The handrail of the {E9_R_STRUCTURES} is', 'The handrails of the {E9_R_STRUCTURES} are'),
    AgreementFix('The defective handrail(s) should', 'The defective handrail should', 'The defective handrails should'),
  ]),
  // F Inside
  'f4_repair': NumberAgreement(countToken: '{FLOOR_DEFECTS}', fixes: [
    AgreementFix('the defect(s) is considered', 'the defect is considered', 'the defects are considered'),
  ]),
  'f5_vented': NumberAgreement(countToken: '{BLOCKED_LOCATIONS}', fixes: [
    AgreementFix('The fireplace(s) in the {BLOCKED_LOCATIONS} are vented', 'The fireplace in the {BLOCKED_LOCATIONS} is vented', 'The fireplaces in the {BLOCKED_LOCATIONS} are vented'),
  ]),
  'f5_unvented': NumberAgreement(countToken: '{BLOCKED_LOCATIONS}', fixes: [
    AgreementFix('The fireplace(s) in the {BLOCKED_LOCATIONS} have been sealed', 'The fireplace in the {BLOCKED_LOCATIONS} has been sealed', 'The fireplaces in the {BLOCKED_LOCATIONS} have been sealed'),
  ]),
  'f6_sink': NumberAgreement(countToken: '{SINK_ROOMS}', fixes: [
    AgreementFix('sink(s) is formed in', 'sink is formed in', 'sinks are formed in'),
    AgreementFix('Where visible, it appears in', 'Where visible, it appears in', 'Where visible, they appear in'),
    AgreementFix('The sink was inspected', 'The sink was inspected', 'The sinks were inspected'),
    AgreementFix('and was not assessed', 'and was not assessed', 'and were not assessed'),
  ]),
  // G Services
  'g1_cu': NumberAgreement(countToken: '{ELE_CU_LOCATION}', fixes: [
    AgreementFix('There is a consumer unit(s) installed', 'There is a consumer unit installed', 'There are consumer units installed'),
  ]),
  // D About the property
  'a4_lenv': NumberAgreement(countToken: '{A4_FEATURES}', fixes: [
    AgreementFix('environmental feature(s) that', 'environmental feature that', 'environmental features that'),
  ]),
};

/// Every wording a bank sentence can print as, for a matcher of the bank's templates: the sentence itself, the forms the
/// number agreement gives it, and the forms of its structured placeholders. [agreement] is null for a sentence with none.
Set<String> bankTextVariants(String template, NumberAgreement? agreement) =>
    agreement?.variants(template).toSet() ?? {template, ...GrammarTemplate.variants(template)};
