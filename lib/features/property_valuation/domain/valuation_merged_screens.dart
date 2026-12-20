import '../../property_inspection/domain/option_labels.dart';

/// Screens the client folded into one (marked file "Valuation Edit Dec3.docx", 3 Dec 2026).
///
/// Each entry is a screen of the Valuation form and the screens it now holds, in the order of the form, the screen itself
/// first. The fields keep their ids, so the report asks every held screen's rules (same bank keys) with the answers of the
/// one screen. The held screens are no longer nodes of the tree; their ids stay valid for the engine, for answers saved
/// before the merge and for the golden baseline.
const Map<String, List<String>> kValuationMergedScreens = {
  // Chimney Stacks Condition and Removed chimney or pots (client 15 Dec 2026) are part of Chimney Stacks.
  'activity_outside_property_stacks': [
    'activity_outside_property_stacks',
    'activity_outside_property_chimney_removed_pots',
    'activity_outside_property_condition',
  ],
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
  // Main Walls: one screen, the wall type is a list on it. Its own id is new; the five construction screens are held.
  kValuationWallsScreen: [
    kValuationWallsScreen,
    _wallsSolid,
    _wallsCavityBrick,
    _wallsCavityBlock,
    _wallsTimberFrame,
    _wallsOther,
    'activity_outside_property_main_walls_cladding',
    'activity_outside_property_main_walls_ews1',
    'activity_outside_property_main_walls_damp',
    'activity_outside_property_main_walls_movements',
    'activity_outside_property_main_wall_repairs_near_by_tress',
    'val_wall_tie_corrosion',
  ],
  // Roof Covering: one screen, the roof type (Pitched, Mansard, Other) is a list on it; Flat Roof and Flashings are subs.
  kValuationRoofScreen: [kValuationRoofScreen, _roofPitched, _roofMansard, _roofFlat, 'val_flashings'],
};

/// The Roof Covering screen of the Valuation form (client, 3 Dec 2026).
const String kValuationRoofScreen = 'outside_property_roof_covering';

const String _roofPitched = 'outside_property_about_roof_layout';
const String _roofMansard = 'outside_property_about_roof_layout__mansard';
const String _roofOther = 'outside_property_about_roof_layout__other';
const String _roofFlat = 'outside_property_about_roof_layout__flat';

/// The Flat Roof screen's fields that share an id with the Pitched ones: the id the rules use -> the id on Roof Covering.
const Map<String, String> kValuationRoofFlatFields = {
  'label_rc_material': 'label_rc_material_flat',
  'cb_other_78': 'cb_other_78_flat',
  'etRoofMaterialOther': 'etRoofMaterialOther_flat',
  'actv_condition': 'actv_condition_flat',
  'cb_old_roof_covering': 'cb_old_roof_covering_flat',
};

/// Held screen -> its fields that have another id on the screen that holds it (rule id -> id on that screen).
const Map<String, Map<String, String>> kValuationRenamedFields = {_roofFlat: kValuationRoofFlatFields};

/// The Main Walls screen of the Valuation form (client, 3 Dec 2026): the wall type, then Cladding, EWS1, Damp, Movements,
/// Nearby Tree and Wall Tie Corrosion as subs.
const String kValuationWallsScreen = 'activity_outside_property_main_walls';

const String _wallsSolid = 'activity_outside_property_main_walls_about_wall';
const String _wallsCavityBrick = 'activity_outside_property_main_walls_about_wall__cavity_brick_wall';
const String _wallsCavityBlock = 'activity_outside_property_main_walls_about_wall__cavity_block_wall';
const String _wallsTimberFrame = 'activity_outside_property_main_walls_about_wall__cavity_stud_wall';
const String _wallsOther = 'activity_outside_property_main_walls_about_wall__other';

/// The wall types that had a construction screen of their own: stored value of the list -> that screen's rules. Every
/// other value of the list ("Solid masonry", "Cavity", "Steel frame", "Concrete", "Precast concrete panels", "Other") is
/// worded by the Other construction rules with the type as its words. "Cavity blockwork" is no longer offered (it is not
/// in the client's list), but a survey that chose it keeps its words.
const Map<String, String> kValuationWallTypeScreens = {
  'Solid brick': _wallsSolid,
  'Cavity brick': _wallsCavityBrick,
  'Timber frame': _wallsTimberFrame,
  'Cavity blockwork': _wallsCavityBlock,
};

/// The construction screen of the earlier form -> the wall type it stands for (the Other screen has its own list).
const Map<String, String> _wallTypeOfScreen = {
  _wallsSolid: 'Solid brick',
  _wallsCavityBrick: 'Cavity brick',
  _wallsCavityBlock: 'Cavity blockwork',
  _wallsTimberFrame: 'Timber frame',
};

/// The sub screens of Main Walls that always print on their own fields.
const List<String> _wallSubScreens = [
  'activity_outside_property_main_walls_cladding',
  'activity_outside_property_main_walls_ews1',
  'activity_outside_property_main_walls_damp',
  'activity_outside_property_main_walls_movements',
  'activity_outside_property_main_wall_repairs_near_by_tress',
  'val_wall_tie_corrosion',
];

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

/// The screens whose rules print the sentences of merged screen [screenId] for [answers], in the order of the form. Main
/// Walls prints the one construction screen its wall type stands for (the Other construction rules when no type is
/// chosen: its description needs the type's words, the rest prints on its own fields), then each sub.
List<String> valuationSourcesFor(String screenId, Map<String, String> answers) {
  if (screenId == kValuationRoofScreen) {
    // The roof type picks the rules of its screen; with no type the Other roof rules print what needs no type (the
    // condition, the old covering). The flat roof and the flashings print on their own fields.
    final type = (answers['actv_roof_type'] ?? '').trim();
    return [if (type == 'Pitched') _roofPitched else if (type == 'Mansard') _roofMansard else _roofOther, _roofFlat, 'val_flashings'];
  }
  if (screenId != kValuationWallsScreen) return kValuationMergedScreens[screenId] ?? [screenId];
  final type = (answers['actv_wall_type'] ?? '').trim();
  return [kValuationWallTypeScreens[type] ?? _wallsOther, ..._wallSubScreens];
}

bool _hasAnswers(Map<String, String>? m) => m != null && m.isNotEmpty;

/// [rules] ids -> the ids the held screen's fields have on the screen that holds it (keys of [kValuationRenamedFields]).
Map<String, String> _renamedBack(String heldScreen) => {
      for (final e in (kValuationRenamedFields[heldScreen] ?? const <String, String>{}).entries) e.value: e.key,
    };

/// The answers the rules of held screen [source] read, from [answers] of the screen that holds it: the ids it had to change
/// are put back.
Map<String, String> valuationAnswersFor(String source, Map<String, String> answers) {
  final back = _renamedBack(source);
  return back.isEmpty ? answers : OptionLabels.withIds(answers, back);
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
  if (screenId == kValuationWallsScreen) return _mergeWalls(own, absorbed);
  if (screenId == kValuationRoofScreen) return _mergeRoof(own, absorbed);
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

/// Main Walls: the surveyor of the earlier form filled in the construction screen of the wall type, so the wall type is that
/// screen's, and its fields (the same ids on all five) are taken from it alone. The first of them that holds answers wins.
/// Once the Main Walls screen has answers of its own, nothing of the construction screens is taken over.
Map<String, String> _mergeWalls(Map<String, String> own, Map<String, Map<String, String>> absorbed) {
  final out = Map<String, String>.from(own);
  if (own.isEmpty) {
    for (final screen in [..._wallTypeOfScreen.keys, _wallsOther]) {
      final old = absorbed[screen];
      if (!_hasAnswers(old)) continue;
      out.addAll(old!);
      final type = _wallTypeOfScreen[screen];
      if (type != null) {
        out['actv_wall_type'] = type;
      } else if ((out['actv_wall_type'] ?? '').trim().isEmpty) {
        // The Other screen before its list: the words of the type were typed in its "other" box.
        final typed = (out.remove('other') ?? '').trim();
        out.remove('actv_wall_type');
        if (typed.isNotEmpty) {
          out['actv_wall_type'] = 'Other';
          out['actv_wall_type_other_text'] = typed;
        }
      }
      break;
    }
  }
  for (final screen in _wallSubScreens) {
    final old = absorbed[screen];
    if (old == null) continue;
    for (final e in old.entries) {
      out.putIfAbsent(e.key, () => e.value);
    }
  }
  return out;
}

/// Roof Covering: the Pitched and the Mansard screens had the same fields, so the roof type is the screen that held answers
/// (Pitched first) and its fields are taken from it alone; once Roof Covering has answers of its own nothing of them is taken
/// over. The Flat Roof fields that share an id with them come over under the ids they have on Roof Covering. Flashings come
/// over as they are.
Map<String, String> _mergeRoof(Map<String, String> own, Map<String, Map<String, String>> absorbed) {
  final out = Map<String, String>.from(own);
  if (own.isEmpty) {
    for (final entry in const {_roofPitched: 'Pitched', _roofMansard: 'Mansard'}.entries) {
      final old = absorbed[entry.key];
      if (!_hasAnswers(old)) continue;
      out.addAll(old!);
      out['actv_roof_type'] = entry.value;
      break;
    }
  }
  final flat = absorbed[_roofFlat];
  if (flat != null) {
    for (final e in flat.entries) {
      out.putIfAbsent(kValuationRoofFlatFields[e.key] ?? e.key, () => e.value);
    }
  }
  final flashings = absorbed['val_flashings'];
  if (flashings != null) {
    for (final e in flashings.entries) {
      out.putIfAbsent(e.key, () => e.value);
    }
  }
  return out;
}
