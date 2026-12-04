/// Screens the client folded into one (marked file "Valuation Edit Dec3.docx", 3 Dec 2026).
///
/// Each entry is a screen of the Valuation form and the screens it now holds, in the order of the form, the screen itself
/// first. The fields keep their ids, so the report asks every held screen's rules (same bank keys) with the answers of the
/// one screen. The held screens are no longer nodes of the tree; their ids stay valid for the engine, for answers saved
/// before the merge and for the golden baseline.
const Map<String, List<String>> kValuationMergedScreens = {
  // Chimney Stacks Condition is part of Chimney Stacks.
  'activity_outside_property_stacks': ['activity_outside_property_stacks', 'activity_outside_property_condition'],
  // Floor: DPC and Sub Floor Vents are subs of it.
  'val_floor_ext': ['val_floor_ext', 'val_dpc', 'val_sub_floor_vents'],
  // Roof Structure: Wood Boring and Timber Decay are subs of it.
  'activity_inside_property_about_roof_structure': [
    'activity_inside_property_about_roof_structure',
    'activity_inside_property_repair_insect_infestation',
    'activity_inside_property_repair_timber_rot',
  ],
  // Walls and Partitions: Internal Decorations and Damp are subs of it.
  'activity_inside_property_wap_walls': ['activity_inside_property_wap_walls', 'val_decorations_int', 'val_damp_meter'],
};

/// Held screen -> the screen of the form that holds it now.
final Map<String, String> kValuationHeldBy = {
  for (final e in kValuationMergedScreens.entries)
    for (final held in e.value.skip(1)) held: e.key,
};

/// The screens [screenId] absorbed (empty when it is not a merged screen).
List<String> valuationAbsorbedScreens(String screenId) {
  final all = kValuationMergedScreens[screenId];
  return all == null ? const [] : all.skip(1).toList(growable: false);
}

/// [own] (what is saved on the screen itself) plus what a survey saved before the merge holds on the screens the form
/// folded into it. A field that has its own saved answer keeps it, so a box the surveyor cleared stays cleared.
Map<String, String> mergeValuationAnswers(
  String screenId,
  Map<String, String> own,
  Map<String, Map<String, String>> absorbed,
) {
  final sources = valuationAbsorbedScreens(screenId);
  if (sources.isEmpty) return own;
  final out = Map<String, String>.from(own);
  for (final source in sources) {
    final old = absorbed[source];
    if (old == null) continue;
    for (final e in old.entries) {
      out.putIfAbsent(e.key, () => e.value);
    }
  }
  return out;
}
