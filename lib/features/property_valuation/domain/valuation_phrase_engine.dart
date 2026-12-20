import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../../core/utils/number_to_words.dart';
import '../../property_inspection/domain/inspection_phrase_engine.dart';
import '../../property_inspection/domain/models/inspection_models.dart';
import '../../property_inspection/domain/option_labels.dart';
import 'valuation_inspection_screens.dart';
import 'valuation_merged_screens.dart';
import 'valuation_phrase_catalog.dart';
import 'valuation_verbatim.dart';
import 'valuation_verbatim_spec.dart';

/// Live-preview phrase engine for Valuation screens.
///
/// Produces RICS-style professional draft narrative text. The bundled
/// valuation bank is a candidate source pending client/RICS-qualified
/// reviewer sign-off, not a certified RICS phrase database.
class ValuationPhraseEngine {
  ValuationPhraseEngine([Map<String, String> phraseTexts = const {}])
      : _catalog = phraseTexts.isEmpty && ValuationPhraseCatalog.bundledCache != null
            ? ValuationPhraseCatalog.bundledCache!
            : ValuationPhraseCatalog.fromLegacyMap(phraseTexts),
        optionLabels = OptionLabels.empty;

  ValuationPhraseEngine.catalog(
    ValuationPhraseCatalog catalog, {
    this.optionLabels = OptionLabels.empty,
  }) : _catalog = catalog;

  final ValuationPhraseCatalog _catalog;

  /// Dropdown words chosen in the admin; rules still match the stored value.
  final OptionLabels optionLabels;

  /// This engine with the admin's dropdown words for [sections].
  ValuationPhraseEngine withLabelsFrom(Iterable<InspectionSectionDefinition> sections) =>
      ValuationPhraseEngine.catalog(_catalog, optionLabels: OptionLabels.fromSections(sections));

  /// Read-only view of the candidate valuation phrase bank backing this
  /// engine. The bank is a professional draft source pending client/RICS
  /// reviewer sign-off; it must not be described as RICS-certified.
  Map<String, String> get phraseTexts => _catalog.texts;

  ValuationPhraseCatalog get catalog => _catalog;

  /// The sentence of bank-driven rule [id], or null when the bank text is missing, empty or switched off, or a
  /// needed value is not answered. [values] fills tokens the engine works out itself.
  String? _rule(String id, Map<String, String> answers, {Map<String, String> values = const {}}) {
    final rule = kValuationRules[id];
    assert(rule != null, 'Unknown valuation rule $id');
    if (rule == null) return null;
    return renderValuationRule(
      rule: rule,
      bankText: _catalog.textOf,
      answers: answers,
      say: OptionLabels.say,
      values: values,
    );
  }

  /// Bank sentence [key] with the [values] filled in; null when it is switched off, missing or a value is empty.
  /// Tokens in [optional] may be empty (they are removed).
  String? _k(String key, [Map<String, String> values = const {}, Set<String> optional = const {}]) =>
      fillValuationTemplate(_catalog.textOf(key), values, optional: optional);

  // ─── public entry point ──────────────────────────────────────────────

  List<String> buildPhrases(String screenId, Map<String, String> answers) {
    final words = optionLabels.withWords(screenId, answers);
    return _cleanupPhrases([..._buildPhrasesRaw(screenId, words), ..._screenNotes(words)]);
  }

  /// Answer id of the Notes box of a Property Inspection screen (client 15 Dec 2026: "Add Notes to all sections").
  static const screenNotesField = 'et_screen_notes';

  /// What the surveyor typed under Notes: their own words, capitalised and ended with a full stop, after the sentences
  /// of the screen.
  List<String> _screenNotes(Map<String, String> answers) {
    final note = _val(answers, screenNotesField);
    return note.isEmpty ? const [] : [_endWithStop(_capitalizeFirst(note))];
  }

  /// What [screenId] prints, by the screen whose rules print it: one group for a screen of its own, one for each screen a
  /// merged screen prints (see [kValuationMergedScreens]). The report keeps the paragraphs of each group as they were when
  /// the screens were apart.
  List<({String screen, List<String> phrases})> buildPhraseGroups(String screenId, Map<String, String> answers) {
    final words = optionLabels.withWords(screenId, answers);
    final held = kValuationMergedScreens[screenId];
    if (held == null) {
      return [(screen: screenId, phrases: _cleanupPhrases([..._screenPhrases(screenId, words), ..._screenNotes(words)]))];
    }
    final engine = ValuationPhraseEngine.catalog(
      _catalog,
      optionLabels: optionLabels.alsoFor(held, screenId, renamed: kValuationRenamedFields),
    );
    final notes = _cleanupPhrases(_screenNotes(words));
    return [
      for (final id in valuationSourcesFor(screenId, answers))
        (screen: id, phrases: _cleanupPhrases(engine._screenPhrases(id, valuationAnswersFor(id, words)))),
      if (notes.isNotEmpty) (screen: '${screenId}__notes', phrases: notes),
    ];
  }

  /// What [screenId] prints on its own, without the screens it holds (see [kValuationMergedScreens]).
  @visibleForTesting
  List<String> buildPhrasesWithoutHeld(String screenId, Map<String, String> answers) =>
      _cleanupPhrases(_screenPhrases(screenId, optionLabels.withWords(screenId, answers)));

  /// What to print for a dropdown; `_val` is what rules compare against.
  static String _say(Map<String, String> a, String key) => OptionLabels.say(a, key);

  /// Exposes phrase provenance to the audit and reviewer tooling while
  /// preserving [buildPhrases] for existing preview, persistence and export
  /// callers.
  List<ValuationPhraseEmission> buildEmissions(
    String screenId,
    Map<String, String> answers,
  ) {
    return buildPhrases(screenId, answers)
        .map(
          (text) => ValuationPhraseEmission(
            templateId: _catalog.matchTemplateId(text) ?? 'UNREGISTERED',
            text: text,
          ),
        )
        .toList(growable: false);
  }

  /// A screen of the form that holds other screens (see [kValuationMergedScreens]) prints what each of them prints, in the
  /// order of the form; any other screen prints its own sentences.
  List<String> _buildPhrasesRaw(String screenId, Map<String, String> answers) {
    final held = kValuationMergedScreens[screenId];
    if (held == null) return _screenPhrases(screenId, answers);
    // The rules ask for dropdown words by the id of the screen they were written for: the words chosen for the merged
    // screen apply to each screen it holds.
    final engine = ValuationPhraseEngine.catalog(
      _catalog,
      optionLabels: optionLabels.alsoFor(held, screenId, renamed: kValuationRenamedFields),
    );
    return [
      for (final id in valuationSourcesFor(screenId, answers)) ...engine._screenPhrases(id, valuationAnswersFor(id, answers)),
    ];
  }

  /// Client list sentences (13 Nov 2026) come first; surveys saved with the earlier ticks keep
  /// printing theirs through [_buildPhrasesLegacy], which is empty for the new ticks.
  static const _keepStackWording = {'e1_stack_construction', 'e1_stack_appearance', 'e1_stack_pots'};

  List<String> _screenPhrases(String screenId, Map<String, String> answers) {
    // Screens that are Inspection screens in the Valuation form: the Inspection rules (same ticks, same gates), the
    // client's own Valuation sentence for each, one bank key per rule.
    if (kValuationInspectionScreens.contains(screenId)) {
      final inputs = _ruleInputs(screenId, answers);
      final phrases = InspectionPhraseEngine(const {}, optionLabels: optionLabels).verbatimPhrasesWithTexts(
        screenId,
        {...answers, ...?kValuationAlwaysTicked[screenId], ..._wallTypeAnswers(screenId, answers), ...inputs.answers},
        (rule) => kValuationRetiredRules.contains(rule.id) ? null : _catalog.textOf(valuationRuleKey(screenId, rule.id)),
        // the chimney sentence is joined to the next one by its wording ("... brick and some or all the stacks are ...")
        keepWording: _keepStackWording,
        labelOverrides: inputs.labels,
        optionalTokens: inputs.optional,
      );
      if (screenId == _stacksScreen) return _joinStackSentences(phrases);
      // The client's list reads "... concrete walls / precast concrete panels / other walls": the panels are not "walls".
      if (screenId == _wallsOtherScreen && _say(answers, 'actv_wall_type') == 'Precast concrete panels') {
        return [for (final p in phrases) p.replaceFirst(RegExp(r'precast concrete panels walls\.$'), 'precast concrete panels.')];
      }
      if (screenId == _heatingScreen) return [...?_heatingSentence(answers), ...phrases];
      return phrases;
    }
    final override = _clientOverride(screenId, answers);
    if (override != null) return override;
    return [
      ..._clientLead(screenId, answers),
      ..._buildPhrasesLegacy(screenId, answers),
    ];
  }

  /// Roof sentence (client 7 Dec 2026): "Original" / "Replacement" is a choice of its own that completes the cover types, "original
  /// natural slate", "replacement concrete tiles". The two clay ticks of the earlier form ("original clay tiles", "replacement
  /// clay tiles") keep their words for the surveys saved with them.
  static const _roofLayoutScreens = {
    'outside_property_about_roof_layout',
    'outside_property_about_roof_layout__mansard',
    _roofOtherScreen,
  };

  /// Main Walls description (client 7 Dec 2026): the thickness the surveyor typed is part of the sentence ("... constructed of
  /// 280 mm solid brick walls"), and the sentence still prints when none is typed.
  static const _wallDescriptionScreens = {
    'activity_outside_property_main_walls_about_wall',
    'activity_outside_property_main_walls_about_wall__cavity_brick_wall',
    'activity_outside_property_main_walls_about_wall__cavity_block_wall',
    'activity_outside_property_main_walls_about_wall__cavity_stud_wall',
    _wallsOtherScreen,
  };

  static const _clayTicks = {'rc_mat_original_clay', 'rc_mat_replacement_clay'};

  /// What the Inspection rules of a screen are given besides the answers: ticks that stand in for the screen's own, the words
  /// printed for a tick, and the blanks that may stay empty.
  ({Map<String, String> answers, Map<String, String> labels, Set<String> optional}) _ruleInputs(
    String screenId,
    Map<String, String> a,
  ) {
    const none = (answers: <String, String>{}, labels: <String, String>{}, optional: <String>{});
    if (_roofLayoutScreens.contains(screenId)) {
      final age = _say(a, 'actv_roof_age').trim().toLowerCase();
      final answers = <String, String>{};
      final labels = <String, String>{};
      bool ticked(String id) => (a[id] ?? '').trim().toLowerCase() == 'true';
      final clay = ticked('rc_mat_clay');
      if (clay) {
        // "clay tiles" is the rule's own tick of the original clay tiles, worded without the word original
        answers['rc_mat_original_clay'] = 'true';
        labels['rc_mat_original_clay'] = 'clay tiles';
      }
      if (age.isNotEmpty) {
        // "original" or "replacement" leads the list of cover types: "original natural slate and concrete tiles"
        final material = kVerbatimRules.firstWhere((r) => r.id == 'e2_desc_pitched').tokens.firstWhere((t) => t.token == '{RC_MATERIAL}');
        String? first;
        for (final id in material.options.keys) {
          if (_clayTicks.contains(id) ? (id == 'rc_mat_original_clay' && clay) : ticked(id)) {
            first = id;
            break;
          }
        }
        final typed = (a['etRoofMaterialOther'] ?? '').trim();
        if (first != null) {
          labels[first] = '$age ${labels[first] ?? material.options[first]}';
        } else if (typed.isNotEmpty) {
          answers['etRoofMaterialOther'] = '$age $typed';
        }
      }
      return (answers: answers, labels: labels, optional: const <String>{});
    }
    if (_wallDescriptionScreens.contains(screenId)) {
      final typed = (a['et_thickness'] ?? '').trim();
      return (
        // digits are millimetres; words the surveyor typed with their own unit stay as typed
        answers: typed.isEmpty ? const <String, String>{} : {'et_thickness': RegExp(r'[A-Za-z]').hasMatch(typed) ? typed : '$typed mm'},
        labels: const <String, String>{},
        optional: const {'{WALL_THICKNESS}'},
      );
    }
    return none;
  }

  static const _stacksScreen = 'activity_outside_property_stacks';
  static const _heatingScreen = 'activity_services_heating_about_heating';
  static const _wallsOtherScreen = 'activity_outside_property_main_walls_about_wall__other';
  static const _roofOtherScreen = 'outside_property_about_roof_layout__other';

  /// The client's wall types (solid masonry, cavity, steel frame, concrete, precast concrete panels, other) that have no
  /// screen of their own are a dropdown on the Other walls screen; the Inspection rule words the typed type.
  static Map<String, String> _wallTypeAnswers(String screenId, Map<String, String> answers) {
    // The Other roof type (client, 3 Dec 2026) is worded the same way: its typed words complete the Pitched sentence.
    final field = screenId == _wallsOtherScreen
        ? 'actv_wall_type'
        : screenId == _roofOtherScreen
            ? 'actv_roof_type'
            : null;
    if (field == null) return const {};
    final type = _say(answers, field);
    if (type.isEmpty || !OptionLabels.named(answers, field)) return const {};
    return {'other': type.toLowerCase()};
  }

  /// Client sentence "Boiler: The property is heated by a combination boiler/.../other." One sentence for the boiler types and
  /// the heat pumps / forced air ticks;
  /// the earlier tick ids stay in so a survey saved with them keeps its words.
  static const _heatingTypes = {
    'g4b_combination_boiler': 'combination boiler',
    'g4b_conventional_boiler': 'conventional boiler',
    'g4b_oil_fired_boiler': 'oil-fired boiler',
    'cb_air_source_heat_pump': 'Air Source Heat Pump',
    'cb_forced_air': 'Forced Air Heating',
    'cb_ground_source_heat_pump': 'Ground Source Heat Pump',
    'g4b_sealed_boiler_system': 'sealed boiler system',
    'g4b_electrical_boiler': 'electrical boiler',
  };
  List<String>? _heatingSentence(Map<String, String> answers) {
    final types = _checkedLabels(answers, _heatingTypes.keys.toList(), _heatingTypes);
    _addOther(types, answers, 'g4b_other', 'g4b_other_text');
    // A boiler type has to be chosen (the heat pump and forced air ticks alone are not a boiler); the place is not asked any more.
    final boilers = _checkedLabels(answers, [for (final k in _heatingTypes.keys) if (k.startsWith('g4b_')) k], _heatingTypes);
    _addOther(boilers, answers, 'g4b_other', 'g4b_other_text');
    if (types.isEmpty || boilers.isEmpty) return null;
    final list = _toWords(types);
    final article = RegExp(r'^[aeiouAEIOU]').hasMatch(list) ? 'an' : 'a';
    // Client 7 Dec 2026: one sentence for all the boiler types and no place ("remove all location").
    final text = _k('VB.activity_services_heating_about_heating.BOILER_CLIENT', {
      '{TYPE}': '$article $list',
    });
    return text == null ? null : [text];
  }

  /// The client's chimney sentence is one: "...constructed of brick and some or all the stacks are original." The two
  /// Inspection rules (construction, appearance) each print their own sentence; when both did, they become one. The
  /// sentences are found by the words before their first {TOKEN} in the bank, so a portal edit of the wording keeps working.
  List<String> _joinStackSentences(List<String> phrases) {
    String lead(String ruleId) =>
        (_catalog.textOf(valuationRuleKey(_stacksScreen, ruleId)) ?? '').split('{').first.trim();
    final first = lead('e1_stack_construction');
    final second = lead('e1_stack_appearance');
    if (first.isEmpty || second.isEmpty) return phrases;
    final i = phrases.indexWhere((p) => p.startsWith(first));
    final j = phrases.indexWhere((p) => p.startsWith(second));
    if (i < 0 || j < 0) return phrases;
    final tail = phrases[j];
    final merged = '${phrases[i].replaceFirst(RegExp(r'\.\s*$'), '')} and ${tail[0].toLowerCase()}${tail.substring(1)}';
    return [
      for (var k = 0; k < phrases.length; k++)
        if (k == i) merged else if (k != j) phrases[k],
    ];
  }

  static bool _hasAny(Map<String, String> a, Iterable<String> ids) =>
      ids.any((id) => _val(a, id).isNotEmpty && _val(a, id).toLowerCase() != 'false');

  /// "a, b and c" from the ticked items of [labels] (client order) plus the typed Other words.
  static String _clientList(
    Map<String, String> a,
    Map<String, String> labels, {
    String? otherCb,
    String? otherText,
  }) {
    final items = _checkedLabels(a, labels.keys.toList(), labels);
    if (otherCb != null && otherText != null) _addOther(items, a, otherCb, otherText);
    return _toWords(items);
  }

  static const _roofIds = {
    'cb_r_clay': 'clay tiles',
    'cb_r_concrete': 'concrete tiles',
    'cb_r_natural': 'natural slate',
    'cb_r_artificial': 'artificial slate',
    'cb_r_fibre': 'fibre cement slates',
    'cb_r_metal': 'metal sheeting',
    'cb_r_felt': 'mineral felt',
    'cb_r_rubber': 'rubber membrane',
    'cb_r_single': 'single-ply membrane',
  };
  static const _flatRoofIds = {
    'cb_fr_felt': 'mineral felt',
    'cb_fr_rubber': 'rubber membrane',
    'cb_fr_single': 'single-ply membrane',
  };
  static const _otherRoofIds = {
    'cb_or_clay': 'clay tiles',
    'cb_or_concrete': 'concrete tiles',
    'cb_or_natural': 'natural slate',
    'cb_or_artificial': 'artificial slate',
    'cb_or_fibre': 'fibre cement slates',
    'cb_or_metal': 'metal sheeting',
    'cb_or_felt': 'mineral felt',
    'cb_or_rubber': 'rubber membrane',
    'cb_or_single': 'single-ply membrane',
  };
  static const _oilFuelIds = {'cb_ol_oil': 'Oil-fired', 'cb_ol_lpg': 'LPG-fired'};
  static const _oilTankIds = {'cb_ot_plastic': 'plastic', 'cb_ot_metal': 'metal'};
  static const _oilWhereIds = {
    'cb_ol_front': 'front garden',
    'cb_ol_side': 'side garden',
    'cb_ol_rear': 'rear garden',
  };
  static const _rainwaterIds = {
    'cb_rw_pvc': 'PVC',
    'cb_rw_cast': 'cast iron',
    'cb_rw_alum': 'aluminium',
    'cb_rw_steel': 'steel',
    'cb_rw_concrete': 'concrete',
    'cb_rw_asbestos': 'asbestos cement',
    'cb_rw_gutters': 'gutters',
    'cb_rw_down': 'downpipes',
    'cb_rw_hoppers': 'hoppers',
  };
  static const _rainwaterMaterialIds = ['cb_rw_pvc', 'cb_rw_cast', 'cb_rw_alum', 'cb_rw_steel', 'cb_rw_concrete', 'cb_rw_asbestos'];
  static const _chimneyIds = {
    'cb_ch_brick': 'brick',
    'cb_ch_stone': 'stone',
    'cb_ch_rendered': 'rendered masonry',
  };
  static const _chimneyAppear = {
    'cb_ch_original': 'original',
    'cb_ch_replaced': 'replaced',
    'cb_ch_rebuilt': 'rebuilt',
  };
  static const _wallIds = {
    'cb_w_solid': 'solid brick',
    'cb_w_cavity': 'cavity brick',
    'cb_w_stone': 'stone',
    'cb_w_timber': 'timber frame',
    'cb_w_steel': 'steel frame',
    'cb_w_rendered': 'rendered masonry',
  };
  static const _windowPrefix = {
    'cb_wn_replacement': 'replacement',
    'cb_wn_original': 'original',
    'cb_wn_old': 'old',
  };
  static const _windowIds = {
    'cb_wn_pvcu': 'PVCu',
    'cb_wn_timber': 'timber',
    'cb_wn_old_sash': 'old style timber sash',
    'cb_wn_pvc_sash': 'modern PVC sash',
    'cb_wn_timber_sash': 'modern timber sash',
    'cb_wn_aluminium': 'aluminium',
    'cb_wn_composite': 'composite',
  };
  static const _floorIds = {
    'cb_f_concrete': 'solid concrete',
    'cb_f_timber': 'suspended timber',
    'cb_f_beam': 'beam and block',
  };
  static const _garageIds = {
    'cb_g_block': 'a garage in a block of garages',
    'cb_g_attached': 'an attached garage',
    'cb_g_detached': 'a detached garage',
    'cb_g_integral': 'an integral garage',
    'cb_g_croft': 'an under croft garage',
  };
  static const _outbuildingIds = {
    'cb_o_shed': 'a large shed',
    'cb_o_workshop': 'a workshop',
    'cb_o_annex': 'an annex',
    'cb_o_summer': 'a summer house',
    'cb_o_office': 'an office',
    'cb_o_studio': 'a studio',
  };

  static const _roofStructureIds = {
    'cb_rs_timber': 'traditional cut timber',
    'cb_rs_trussed': 'prefabricated trussed rafters',
    'cb_rs_steel': 'steel',
  };
  static const _internalWallIds = {
    'cb_wi_masonry': 'solid masonry',
    'cb_wi_stud': 'timber stud partitions',
    'cb_wi_plasterboard': 'plasterboard partitions',
    'cb_wi_lath': 'lath and plaster',
  };
  static const _kitchenWhere = {
    'cb_k_loc_kitchen': 'kitchen',
    'cb_k_loc_utility': 'utility room',
  };
  static const _worktopIds = {
    'cb_k_laminate': 'laminate particle board',
    'cb_k_timber': 'solid timber',
    'cb_k_granite': 'granite',
    'cb_k_quartz': 'quartz',
    'cb_k_stone': 'stone',
    'cb_k_corian': 'Corian',
    'cb_k_composite': 'compressed composite',
    'cb_k_marble': 'marble',
    'cb_k_steel': 'steel',
  };
  static const _bathroomIds = {
    'cb_b_family': 'family bathroom(s)',
    'cb_b_shower': 'shower room(s)',
    'cb_b_ensuite_shower': 'ensuite shower room(s)',
    'cb_b_ensuite_bath': 'ensuite bathroom(s)',
    'cb_b_toilet': 'separate toilet(s)',
    'cb_b_utility': 'utility room',
  };
  static const _dampWhere = {
    'cb_dw_lounge': 'lounge',
    'cb_dw_dining': 'dining room',
    'cb_dw_bedroom': 'bedroom',
    'cb_dw_kitchen': 'kitchen',
    'cb_dw_bathroom': 'bathroom',
  };
  static const _dampSource = {
    'cb_ds_rainwater': 'defective rainwater goods',
    'cb_ds_gullies': 'blocked gullies',
    'cb_ds_pipework': 'leaking pipework',
    'cb_ds_dpc': 'bridged damp-proof course',
  };

  static const _elecMeterIds = {
    'cb_em_stairs': 'under the stairs',
    'cb_em_outside': 'in an outside box',
    'cb_em_hall': 'in the entrance hall',
    'cb_em_kitchen': 'in the kitchen',
    'cb_em_garage': 'in the garage',
    'cb_em_cupboard': 'in a communal cupboard',
  };
  static const _gasMeterIds = {
    'cb_gm_stairs': 'under the stairs',
    'cb_gm_outside': 'in an outside box',
    'cb_gm_kitchen': 'in the kitchen',
    'cb_gm_garage': 'in the garage',
    'cb_gm_cupboard': 'in a communal cupboard',
  };
  static const _stopcockIds = {
    'cb_sc_stairs': 'under the stairs',
    'cb_sc_sink': 'under the kitchen sink',
    'cb_sc_bathroom': 'in the bathroom',
    'cb_sc_hall': 'in the hall',
    'cb_sc_garage': 'in the garage',
  };
  static const _heatingIds = {
    'cb_h_combi': 'a combination boiler',
    'cb_h_conventional': 'a conventional boiler',
    'cb_h_sealed': 'a sealed boiler system',
    'cb_h_electric': 'an electrical boiler',
    'cb_h_oil': 'an oil-fired boiler',
  };
  static const _hotWaterIds = {
    'cb_hw_combi': 'the combination boiler',
    'cb_hw_conventional': 'the conventional boiler',
    'cb_hw_sealed': 'the sealed boiler system',
    'cb_hw_electric': 'the electrical boiler',
    'cb_hw_oil': 'the oil-fired boiler',
  };

  /// The client's own sentences for the Outside Property elements.
  List<String> _clientLead(String screenId, Map<String, String> a) {
    // One bank sentence, or nothing when it is switched off.
    List<String> one(String? s) => s == null ? const [] : [s];
    switch (screenId) {
      case 'val_pitched_roof':
        final l = _clientList(a, _roofIds, otherCb: 'cb_r_other', otherText: 'et_r_other_text');
        return l.isEmpty ? const [] : one(_k('VB.val_pitched_roof.ROOF_COVERING', {'{LIST}': l}));
      case 'val_flat_roof':
        final l = _clientList(a, _flatRoofIds, otherCb: 'cb_fr_other', otherText: 'et_fr_other_text');
        return l.isEmpty ? const [] : one(_k('VB.val_flat_roof.FLAT_ROOF_COVERING', {'{LIST}': l}));
      case 'val_other_roof':
        final l = _clientList(a, _otherRoofIds, otherCb: 'cb_or_other', otherText: 'et_or_other_text');
        if (l.isEmpty) return const [];
        final name = _val(a, 'et_other_roof_name');
        return one(name.isEmpty
            ? _k('VB.val_other_roof.COVERING', {'{LIST}': l})
            : _k('VB.val_other_roof.COVERING_NAMED', {'{NAME}': _capitalizeFirst(name), '{LIST}': l}));
      case 'val_rainwater_goods':
        // Client 17 Nov: "and associated fittings" is part of the sentence, not a tick.
        final items = _checkedLabels(a, _rainwaterMaterialIds, _rainwaterIds);
        _addOther(items, a, 'cb_rw_other', 'et_rw_other_text');
        items.addAll(_checkedLabels(a, const ['cb_rw_gutters', 'cb_rw_down', 'cb_rw_hoppers'], _rainwaterIds));
        return items.isEmpty ? const [] : one(_k('VB.val_rainwater_goods.COMPRISE', {'{LIST}': items.join(', ')}));
      case 'val_chimney_stacks':
        final built = _clientList(a, _chimneyIds, otherCb: 'cb_ch_other', otherText: 'et_ch_other_text');
        final appear = _clientList(a, _chimneyAppear);
        if (built.isNotEmpty) {
          return one(appear.isEmpty
              ? _k('VB.val_chimney_stacks.BUILT', {'{BUILT}': built})
              : _k('VB.val_chimney_stacks.BUILT_APPEAR', {'{BUILT}': built, '{APPEAR}': appear}));
        }
        return appear.isEmpty ? const [] : one(_k('VB.val_chimney_stacks.APPEAR', {'{APPEAR}': appear}));
      case 'val_walls_type':
        final l = _clientList(a, _wallIds, otherCb: 'cb_w_other', otherText: 'et_w_other_text');
        return l.isEmpty ? const [] : one(_k('VB.val_walls_type.EXTERNAL_WALLS', {'{LIST}': l}));
      case 'val_external_joinery':
        final prefix = _clientList(a, _windowPrefix);
        final rest = _clientList(a, _windowIds, otherCb: 'cb_wn_other', otherText: 'et_wn_other_text');
        final words = [if (prefix.isNotEmpty) prefix.replaceAll(' and ', ' '), if (rest.isNotEmpty) rest].join(' ');
        return words.isEmpty ? const [] : one(_k('VB.val_external_joinery.WINDOWS', {'{LIST}': words}));
      case 'val_garage':
        final items = _checkedLabels(a, _garageIds.keys.toList(), _garageIds);
        if (_isChecked(a['cb_g_other']) && _val(a, 'et_g_other_text').isNotEmpty) {
          final t = _val(a, 'et_g_other_text').toLowerCase();
          final item = _k('VB.val_garage.OTHER_GARAGE', {'{ARTICLE}': _article(t), '{TEXT}': t});
          if (item != null) items.add(item);
        }
        return items.isEmpty ? const [] : one(_k('VB.val_garage.INCORPORATES', {'{LIST}': _toWords(items)}));
      case 'val_outbuildings':
        final items = _checkedLabels(a, _outbuildingIds.keys.toList(), _outbuildingIds);
        if (_isChecked(a['cb_o_other']) && _val(a, 'et_o_other_text').isNotEmpty) {
          final t = _val(a, 'et_o_other_text').toLowerCase();
          items.add('${_article(t)} $t');
        }
        return items.isEmpty ? const [] : one(_k('VB.val_outbuildings.INCORPORATES', {'{LIST}': _toWords(items)}));
      case 'val_roof_space':
        final l = _clientList(a, _roofStructureIds, otherCb: 'cb_rs_other', otherText: 'et_rs_other_text');
        return l.isEmpty ? const [] : one(_k('VB.val_roof_space.ROOF_STRUCTURE', {'{LIST}': l}));
      case 'val_walls_internal':
        final l = _clientList(a, _internalWallIds, otherCb: 'cb_wi_other', otherText: 'et_wi_other_text');
        return l.isEmpty ? const [] : one(_k('VB.val_walls_internal.WALLS', {'{LIST}': l}));
      case 'val_electric_material':
        final l = _clientList(a, _elecMeterIds, otherCb: 'cb_em_other', otherText: 'et_em_other_text');
        return [
          if (l.isNotEmpty) ...one(_k('VB.val_electric_material.MAINS_METER', {'{LIST}': l})),
          if (_isChecked(a['cb_em_dated'])) ...one(_k('VB.val_electric_material.METER_DATED')),
        ];
      case 'val_limitations':
        return [
          ...one(_k('VB.val_limitations.VISUAL_ONLY')),
          if (_isChecked(a['cb_lim_no_restrictions'])) ...one(_k('VB.val_limitations.NO_RESTRICTIONS')),
          if (_isChecked(a['cb_lim_no_rear_access'])) ...one(_k('VB.val_limitations.NO_REAR_ACCESS')),
        ];
      case 'val_oil_lpg':
        final fuel = _checkedLabels(a, _oilFuelIds.keys.toList(), _oilFuelIds).join(' / ');
        if (fuel.isEmpty) return const [];
        final tank = _clientList(a, _oilTankIds, otherCb: 'cb_ot_other', otherText: 'et_ot_other_text');
        final where = _clientList(a, _oilWhereIds, otherCb: 'cb_ol_other', otherText: 'et_ol_other_text');
        final tankText = tank.isEmpty ? '' : '${_article(tank)} $tank';
        if (tank.isEmpty && where.isEmpty) return one(_k('VB.val_oil_lpg.SERVED', {'{FUEL}': fuel}));
        if (where.isEmpty) return one(_k('VB.val_oil_lpg.SERVED_TANK', {'{FUEL}': fuel, '{TANK}': tankText}));
        if (tank.isEmpty) return one(_k('VB.val_oil_lpg.SERVED_WHERE', {'{FUEL}': fuel, '{WHERE}': where}));
        return one(_k('VB.val_oil_lpg.SERVED_TANK_WHERE', {'{FUEL}': fuel, '{TANK}': tankText, '{WHERE}': where}));
      case 'val_hot_water_central_heating':
        final heat = _clientList(a, _heatingIds, otherCb: 'cb_h_other', otherText: 'et_h_other_text');
        final water = _clientList(a, _hotWaterIds, otherCb: 'cb_hw_other', otherText: 'et_hw_other_text');
        return [
          if (heat.isNotEmpty) ...one(_k('VB.val_hot_water_central_heating.HEATED', {'{LIST}': heat})),
          if (water.isNotEmpty) ...one(_k('VB.val_hot_water_central_heating.HOT_WATER', {'{LIST}': water})),
        ];
      default:
        return const [];
    }
  }

  /// Screens whose whole output changes with the client's wording (null = use the usual path).
  List<String>? _clientOverride(String screenId, Map<String, String> a) {
    const conditions = {'good', 'reasonable', 'fair', 'poor', 'very poor'};
    List<String> one(String? s) => s == null ? const [] : [s];
    if (screenId == 'val_decorations_ext' &&
        !_hasAny(a, const ['cb_lead_de', 'cb_paint_de', 'cb_stain_de', 'cb_other_895'])) {
      final phrases = <String>[];
      final c = _val(a, 'actv_condition_dec_ext');
      if (conditions.contains(c.toLowerCase())) {
        phrases.addAll(one(_k('VB.val_decorations_ext.WALLS_APPEAR',
            {'{CONDITION}': _say(a, 'actv_condition_dec_ext').toLowerCase()})));
        final lc = c.toLowerCase();
        if (lc == 'fair' || lc == 'poor' || lc == 'very poor') {
          final n = _val(a, 'et_notes_dec_ext');
          if (n.isNotEmpty) phrases.add(_capitalizeFirst(n));
        }
      }
      _addRemarks(phrases, a, 'et_general_remarks_dec_ext');
      return phrases;
    }
    if (screenId == 'val_floor_ext' &&
        !_hasAny(a, const [
          'cb_solid_gf',
          'cb_timber_gf',
          'cb_other_327',
          'cb_solid_uf',
          'cb_timber_uf',
          'cb_other_327_u',
          'actv_condition_upper_floor',
          'et_general_remarks_upper_floor',
        ])) {
      final phrases = <String>[];
      final l = _clientList(a, _floorIds, otherCb: 'cb_f_other', otherText: 'et_f_other_text');
      if (l.isNotEmpty) phrases.addAll(one(_k('VB.val_floor_ext.FLOORS', {'{LIST}': l})));
      _addConditionNotes(phrases, a, 'actv_condition_floor_ext', 'et_notes_floor_ext', component: 'floors');
      _addRemarks(phrases, a, 'et_general_remarks_floor_ext');
      return phrases;
    }
    if (screenId == 'val_kitchen') {
      final phrases = <String>[];
      final where = _clientList(a, _kitchenWhere, otherCb: 'cb_k_loc_other', otherText: 'et_k_loc_other_text');
      final what = _clientList(a, _worktopIds, otherCb: 'cb_k_other', otherText: 'et_k_other_text');
      if (what.isNotEmpty) {
        phrases.addAll(one(where.isEmpty
            ? _k('VB.val_kitchen.WORKTOPS', {'{WHAT}': what})
            : _k('VB.val_kitchen.WORKTOPS_WHERE', {'{WHERE}': where, '{WHAT}': what})));
      }
      _addConditionNotes(phrases, a, 'actv_condition_kitchen', 'et_notes_kitchen', component: 'kitchen');
      _addRemarks(phrases, a, 'et_general_remarks_kitchen');
      return phrases;
    }
    if (screenId == 'val_bathroom') {
      final phrases = <String>[];
      final l = _clientList(a, _bathroomIds, otherCb: 'cb_b_other', otherText: 'et_b_other_text');
      if (l.isNotEmpty) phrases.addAll(one(_k('VB.val_bathroom.INCORPORATES', {'{LIST}': l})));
      _addConditionNotes(phrases, a, 'actv_condition_bathroom', 'et_notes_bathroom', component: 'bathroom');
      _addRemarks(phrases, a, 'et_general_remarks_bathroom');
      return phrases;
    }
    if (screenId == 'val_damp_meter' && _val(a, 'et_damp_found').isEmpty) {
      final phrases = <String>[];
      final meter = _val(a, 'actv_damp_meter');
      if (meter.isNotEmpty) {
        if (meter == 'Damp Found') {
          final where = _clientList(a, _dampWhere, otherCb: 'cb_dw_other', otherText: 'et_dw_other_text');
          final block = where.isEmpty
              ? joinSentences([_k('VB.val_damp_meter.READINGS_TAKEN'), _k('VB.val_damp_meter.ELEVATED_DETECTED')])
              : (_k('VB.val_damp_meter.ELEVATED_WHERE', {'{LIST}': where}) ?? '');
          if (block.isNotEmpty) phrases.add(block);
          final source = _clientList(a, _dampSource, otherCb: 'cb_ds_other', otherText: 'et_ds_other_text');
          if (source.isNotEmpty) phrases.addAll(one(_k('VB.val_damp_meter.SUSPECTED_CAUSE', {'{LIST}': source})));
        } else if (meter == 'Damp Not Found') {
          // Client 7 Dec 2026: "incorrect sentence for damp not found, see phrase from inspection"
          phrases.addAll(one(_k('VB.val_damp_meter.NO_DAMP_FOUND')));
        } else if (meter.toLowerCase() == 'no damp') {
          final s = joinSentences([_k('VB.val_damp_meter.NO_DAMP_READINGS'), _k('VB.val_damp_meter.NO_DAMP_ACCEPTABLE')]);
          if (s.isNotEmpty) phrases.add(s);
        } else {
          phrases.addAll(one(_k('VB.val_damp_meter.READINGS_INDICATED',
              {'{READING}': _say(a, 'actv_damp_meter').toLowerCase()})));
        }
      }
      _addConditionNotes(phrases, a, 'actv_condition_damp', 'et_notes_damp', component: 'dampness');
      _addRemarks(phrases, a, 'et_general_remarks_damp');
      return phrases;
    }
    if (screenId == 'val_gas' && _val(a, 'actv_gas_supply').toLowerCase() == 'mains') {
      final l = _clientList(a, _gasMeterIds, otherCb: 'cb_gm_other', otherText: 'et_gm_other_text');
      if (l.isNotEmpty) {
        final usual = _buildPhrasesLegacy(screenId, a);
        return [
          ...one(_k('VB.val_gas.MAINS_METER', {'{LIST}': l})),
          ...usual.skip(1),
        ];
      }
    }
    if (screenId == 'val_water' && _val(a, 'actv_water_supply').toLowerCase() == 'mains') {
      final l = _clientList(a, _stopcockIds, otherCb: 'cb_sc_other', otherText: 'et_sc_other_text');
      if (l.isNotEmpty) {
        final usual = _buildPhrasesLegacy(screenId, a);
        final lead = joinSentences([_k('VB.val_water.MAINS_SUPPLY'), _k('VB.val_water.STOPCOCK', {'{LIST}': l})]);
        return [
          if (lead.isNotEmpty) lead,
          ...usual.skip(1),
        ];
      }
    }
    if (screenId == 'overall_condition' &&
        const {'reasonable', 'reasonable with repair'}.contains(_val(a, 'actv_overall_condition').toLowerCase())) {
      final pleased = joinSentences([
        _k('VB.overall_condition.PLEASED_REASONABLE'),
        if (_val(a, 'actv_overall_condition').toLowerCase() == 'reasonable with repair')
          _k('VB.overall_condition.REPAIR_NOTE'),
      ]);
      final phrases = <String>[if (pleased.isNotEmpty) pleased];
      final restrictions = _val(a, 'et_restrictions');
      if (restrictions.isNotEmpty) {
        phrases.addAll(one(_k('VB.overall_condition.RESTRICTIONS', {'{RESTRICTIONS}': restrictions})));
      }
      return phrases;
    }
    // Significant Valuation Consideration (client file, 13 Nov 2026, second version).
    // Each screen's lead-in sentence is the bank key VB.<screen>.CONCERNS with {LIST}.
    const significant = {
      'val_sv_roof': (
        {
          'cb_svr_structural': 'Poor Structural Condition',
          'cb_svr_covering': 'Old/Dilapidated Roof Covering',
          'cb_svr_spray': 'Spray Form Insulation',
        },
        'cb_svr_other',
        'et_svr_other_text',
      ),
      'val_sv_cladding': (
        {
          'cb_svc_ews1': 'No Compliant Fire Inspection Form (EWS1)',
          'cb_svc_remediation': 'EWS1 Remediation Required',
          'cb_svc_ongoing': 'Ongoing Remediation Work',
        },
        'cb_svc_other',
        'et_svc_other_text',
      ),
      'val_sv_movement': (
        {
          'cb_svm_structural': 'Structural Movement',
          'cb_svm_subsidence': 'Subsidence',
          'cb_svm_bowing': 'Bowing Walls',
          'cb_svm_tie': 'Wall Tie Failure',
        },
        'cb_svm_other',
        'et_svm_other_text',
      ),
      'val_sv_damp': (
        {
          'cb_svd_penetrating': 'Significant Penetrating Damp',
          'cb_svd_rising': 'Rising Damp',
        },
        'cb_svd_other',
        'et_svd_other_text',
      ),
      'val_sv_timber': (
        {
          'cb_svt_insects': 'Wood-boring Insects',
          'cb_svt_rot': 'Extensive Dry Rot',
          'cb_svt_wet': 'Extensive Wet Rot',
        },
        'cb_svt_other',
        'et_svt_other_text',
      ),
    };
    final sv = significant[screenId];
    if (sv != null) {
      final items = _checkedLabels(a, sv.$1.keys.toList(), sv.$1);
      if (_isChecked(a[sv.$2]) && _val(a, sv.$3).isNotEmpty) items.add(_val(a, sv.$3));
      return items.isEmpty ? const [] : one(_k('VB.$screenId.CONCERNS', {'{LIST}': _toWords(items)}));
    }
    if (screenId == 'val_sv_other') {
      final notes = _val(a, 'et_sv_other_notes');
      if (notes.isEmpty) return const [];
      final end = notes.trimRight();
      return one(_k('VB.val_sv_other.OTHER_CONCERNS',
          {'{NOTES}': '$end${RegExp(r'[.!?]$').hasMatch(end) ? '' : '.'}'}));
    }
    return null;
  }

  List<String> _buildPhrasesLegacy(String screenId, Map<String, String> answers) {
    switch (screenId) {
      // ── Valuation Details ──
      case 'general_details':
        return _generalDetails(answers);

      // ── Property Assessment ──
      case 'no_of_rooms':
        return _noOfRooms(answers);
      case 'accommodation_summary':
        return _accommodationSummary(answers);

      // ── Property Inspection – Outside ──
      case 'val_pitched_roof':
        return _pitchedRoof(answers);
      case 'val_flat_roof':
        return _flatRoof(answers);
      case 'val_other_roof':
        return _otherRoof(answers);
      case 'val_flashings':
        return _standardPid(
          answers,
          componentName: 'flashings',
          componentArticle: 'The',
          componentVerb: 'are',
          cbIds: [
            'cb_lead_fl',
            'cb_zinc_fl',
            'cb_mortar_fl',
            'cb_capped_fl',
            'cb_vented_fl'
          ],
          cbLabels: {
            'cb_lead_fl': 'lead',
            'cb_zinc_fl': 'zinc',
            'cb_mortar_fl': 'mortar',
            'cb_capped_fl': 'capped',
            'cb_vented_fl': 'vented'
          },
          otherCb: 'cb_other_429',
          otherText: 'et_other_222',
          conditionKey: 'actv_condition_flashings',
          notesKey: 'et_notes_flashings',
          remarksKey: 'et_general_remarks_flashings',
        );
      case 'val_rainwater_goods':
        return _standardPid(
          answers,
          componentName: 'rainwater goods',
          componentArticle: 'The',
          componentVerb: 'are',
          cbIds: ['cb_cast_iron', 'cb_alum', 'cb_upvc_rw', 'cb_asbestos_rw'],
          cbLabels: {
            'cb_cast_iron': 'cast iron',
            'cb_alum': 'aluminium',
            'cb_upvc_rw': 'UPVC',
            'cb_asbestos_rw': 'asbestos cement'
          },
          otherCb: 'cb_other_723',
          otherText: 'et_other_477',
          conditionKey: 'actv_condition_rainwater',
          notesKey: 'et_notes_rainwater',
          remarksKey: 'et_general_remarks_rainwater',
        );
      case 'val_chimney_stacks':
        return _standardPid(
          answers,
          componentName: 'chimney stacks',
          componentArticle: 'The',
          componentVerb: 'are',
          descriptionKey: 'VB.val_chimney_stacks.DESCRIPTION',
          cbIds: ['cb_brick_cs', 'cb_stone_cs', 'cb_rendered_cs'],
          cbLabels: {
            'cb_brick_cs': 'brick',
            'cb_stone_cs': 'stone',
            'cb_rendered_cs': 'rendered'
          },
          otherCb: 'cb_other_922',
          otherText: 'et_other_177',
          conditionKey: 'actv_condition_chimney',
          notesKey: 'et_notes_chimney',
          remarksKey: 'et_general_remarks_chimney',
        );
      case 'val_walls_type':
        return _wallsType(answers);
      case 'val_wall_tie_corrosion':
        return _wallTieCorrosion(answers);
      case 'val_floor_ext':
        return _floorExt(answers);
      case 'val_dpc':
        return _standardPid(
          answers,
          componentName: 'damp proof course',
          componentArticle: 'The',
          componentVerb: 'is',
          descriptionKey: 'VB.val_dpc.DESCRIPTION',
          cbIds: [
            'cb_eng_brick',
            'cb_felt_dpc',
            'cb_plastic_dpc',
            'cb_slate_dpc',
            'cb_injected_dpc',
            'cb_electro_osmotic',
          ],
          cbLabels: {
            'cb_eng_brick': 'engineering brick',
            'cb_felt_dpc': 'felt',
            'cb_plastic_dpc': 'plastic',
            'cb_slate_dpc': 'slate',
            'cb_injected_dpc': 'injected',
            'cb_electro_osmotic': 'electro-osmotic',
          },
          otherCb: 'cb_other_457',
          otherText: 'et_other_115',
          conditionKey: 'actv_condition_dpc',
          notesKey: 'et_notes_dpc',
          remarksKey: 'et_general_remarks_dpc',
        );
      case 'val_sub_floor_vents':
        return _subFloorVents(answers);
      case 'val_decorations_ext':
        return _standardPid(
          answers,
          componentName: 'external decorations',
          componentArticle: 'The',
          componentVerb: 'comprise',
          descriptionKey: 'VB.val_decorations_ext.DESCRIPTION',
          cbIds: ['cb_lead_de', 'cb_paint_de', 'cb_stain_de'],
          cbLabels: {
            'cb_lead_de': 'lead',
            'cb_paint_de': 'paint',
            'cb_stain_de': 'stain'
          },
          otherCb: 'cb_other_895',
          otherText: 'et_other_315',
          conditionKey: 'actv_condition_dec_ext',
          notesKey: 'et_notes_dec_ext',
          remarksKey: 'et_general_remarks_dec_ext',
        );
      case 'val_garage':
        return _garage(answers);
      case 'val_outbuildings':
        return _outbuildings(answers);
      case 'val_site':
        return _site(answers);
      case 'val_drainage':
        return _drainage(answers);

      // ── Property Inspection – Inside ──
      case 'val_roof_space':
        return _roofSpace(answers);
      case 'val_ceilings':
        return _standardPid(
          answers,
          componentName: 'ceilings',
          componentArticle: 'The',
          componentVerb: 'are',
          descriptionKey: 'VB.val_ceilings.DESCRIPTION',
          cbIds: [
            'cb_plasterboard',
            'cb_lath',
            'cb_asbestos_cl',
            'cb_fibreboard',
            'cb_polystyrene_tiles'
          ],
          cbLabels: {
            'cb_plasterboard': 'plasterboard',
            'cb_lath': 'lath and plaster',
            'cb_asbestos_cl': 'asbestos',
            'cb_fibreboard': 'fibreboard',
            'cb_polystyrene_tiles': 'polystyrene tile',
          },
          otherCb: 'cb_other_690',
          otherText: 'et_other_571',
          conditionKey: 'actv_condition_ceilings',
          notesKey: 'et_notes_ceilings',
          remarksKey: 'et_general_remarks_ceilings',
        );
      case 'val_walls_internal':
        return _standardPid(
          answers,
          componentName: 'internal walls and partitions',
          componentArticle: 'The',
          componentVerb: 'are',
          descriptionKey: 'VB.val_walls_internal.DESCRIPTION',
          cbIds: ['cb_solid_wi', 'cb_stud', 'cb_dry_lined', 'cb_removed_wi'],
          cbLabels: {
            'cb_solid_wi': 'solid',
            'cb_stud': 'stud partition',
            'cb_dry_lined': 'dry-lined',
            'cb_removed_wi': 'removed section',
          },
          otherCb: 'cb_other_914',
          otherText: 'et_other_791',
          conditionKey: 'actv_condition_walls_int',
          notesKey: 'et_notes_walls_int',
          remarksKey: 'et_general_remarks_walls_int',
        );
      case 'val_chimney_breasts':
        return _chimneyBreasts(answers);
      case 'val_external_joinery':
        return _externalJoinery(answers);
      case 'val_decorations_int':
        return _standardPid(
          answers,
          componentName: 'internal decorations',
          componentArticle: 'The',
          componentVerb: 'comprise',
          descriptionKey: 'VB.val_decorations_int.DESCRIPTION',
          cbIds: ['cb_artex', 'cb_paint_di', 'cb_wallpaper'],
          cbLabels: {
            'cb_artex': 'artex textured',
            'cb_paint_di': 'painted',
            'cb_wallpaper': 'wallpapered',
          },
          otherCb: 'cb_other_504',
          otherText: 'et_other_278',
          conditionKey: 'actv_condition_dec_int',
          notesKey: 'et_notes_dec_int',
          remarksKey: 'et_general_remarks_dec_int',
          fullStop: true, // client 7 Dec 2026: no punctuation in the internal decoration sentence
        );
      case 'val_damp_meter':
        return _dampMeter(answers);
      case 'val_timber_defects':
        return _timberDefects(answers);
      case 'val_electric_material':
        return _electricMaterial(answers);
      case 'val_gas':
        return _gasSupply(answers);
      case 'val_water':
        return _waterSupply(answers);
      case 'val_hot_water_central_heating':
        return _hotWaterCH(answers);
      case 'val_smoke_detectors':
        return _smokeDetectors(answers);

      // ── Condition & Restrictions ──
      case 'overall_condition':
        return _overallCondition(answers);

      // ── Valuation & Completion ──
      case 'valuation':
        return _valuation(answers);
      case 'general_remarks':
        return _generalRemarks(answers);

      // ── Floor Plan ──
      case 'scan_floor_plan':
        return _k('VB.scan_floor_plan.SCANNED') == null ? const [] : [_k('VB.scan_floor_plan.SCANNED')!];

      default:
        return const [];
    }
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  HELPERS
  // ═══════════════════════════════════════════════════════════════════════

  static bool _isChecked(String? value) {
    final v = (value ?? '').toLowerCase();
    return v == 'true' || v == '1' || v == 'yes';
  }

  static String _val(Map<String, String> a, String key) =>
      (a[key] ?? '').trim();


  /// One paragraph per sentence: spaces collapsed, empty ones dropped. The wording itself is never rewritten here;
  /// it comes from the bank exactly as the admin wrote it.
  List<String> _cleanupPhrases(List<String> phrases) {
    final cleaned = <String>[];
    for (final phrase in phrases) {
      final p = phrase.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (p.isNotEmpty) cleaned.add(p);
    }
    return cleaned;
  }

  /// Returns "a" or "an" for the word that follows, based on its leading
  /// letter (dropdown values here are plain English words/names - "end",
  /// "other", "ex", "Arch", "integral" - so a vowel-letter check is correct
  /// for this option set; it is not a full phonetic rule).
  static String _article(String followingWord) {
    if (followingWord.isEmpty) return 'a';
    return 'aeiouAEIOU'.contains(followingWord[0]) ? 'an' : 'a';
  }

  static String _propertySubTypeDescription(String value) =>
      switch (value.trim().toLowerCase()) {
        'semi' => 'semi-detached',
        'mid' => 'mid-terrace',
        'end' => 'end-terrace',
        'terrace' => 'terraced',
        _ => value.trim().toLowerCase(),
      };

  /// Capitalises the first letter of surveyor-typed free text before it is
  /// used as a sentence subject or as its own standalone sentence in the
  /// report. Free-text fields are typed casually (often lowercase) but a
  /// RICS report must read as professionally authored regardless of how the
  /// surveyor entered it on site.
  static String _capitalizeFirst(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }

  static List<String> _checkedLabels(
    Map<String, String> answers,
    List<String> ids,
    Map<String, String> labels,
  ) {
    final result = <String>[];
    for (final id in ids) {
      if (_isChecked(answers[id])) {
        result.add(labels[id] ?? id);
      }
    }
    return result;
  }

  static String _toWords(List<String> items) {
    if (items.isEmpty) return '';
    if (items.length == 1) return items.first;
    return '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';
  }

  static void _addOther(
    List<String> items,
    Map<String, String> answers,
    String checkboxId,
    String textId,
  ) {
    if (_isChecked(answers[checkboxId])) {
      final text = _val(answers, textId);
      if (text.isNotEmpty) {
        items.add(text.toLowerCase());
      }
    }
  }

  static String _mixedDescription(List<String> items) {
    if (items.length <= 1) return items.join();
    return 'a mixed selection including ${_toWords(items)}';
  }

  static bool _isPluralComponent(String component) {
    final normalized = component.trim().toLowerCase();
    if (normalized.endsWith('ss')) return false;
    return normalized.endsWith('s') ||
        normalized.contains(' and ') ||
        normalized == 'site boundaries';
  }

  static String _formatMoney(String value) {
    final raw = value.trim();
    if (raw.isEmpty) return '';
    final numeric = raw.replaceAll(RegExp(r'[^0-9.]'), '');
    final amount = double.tryParse(numeric);
    if (amount == null || numeric.isEmpty) return raw;
    final whole = amount.truncate();
    final fraction = amount - whole;
    final digits = whole.toString();
    final grouped = <String>[];
    for (var i = digits.length; i > 0; i -= 3) {
      grouped.insert(0, digits.substring(i > 3 ? i - 3 : 0, i));
    }
    final decimal = fraction == 0
        ? ''
        : (fraction * 100).round().toString().padLeft(2, '0');
    return decimal.isEmpty
        ? '£${grouped.join(',')}'
        : '£${grouped.join(',')}.$decimal';
  }

  /// Rules (bank sentences) that make up the condition paragraph of a rating.
  static List<String> _conditionRuleIds(String lc, String condition) {
    switch (lc) {
      case 'good':
        return const ['cond_good_1', 'cond_good_2', 'cond_good_3'];
      case 'satisfactory':
        return const ['cond_satisfactory_1', 'cond_satisfactory_2', 'cond_satisfactory_3'];
      case 'reasonable':
        return const ['cond_reasonable_1', 'cond_reasonable_2', 'cond_reasonable_3'];
      case 'unsatisfactory':
      case 'poor':
      case 'unsatisfactory and poor':
        return const ['cond_poor_1', 'cond_poor_2'];
      case 'fair':
        return const ['cond_fair_1'];
      case 'very poor':
        return const ['cond_very_poor_1'];
      case '1':
        return const ['cond_rating1_1', 'cond_rating1_2', 'cond_rating1_3'];
      case '2':
        return const ['cond_rating2_1', 'cond_rating2_2', 'cond_rating2_3'];
      case '3':
        return const ['cond_rating3_1', 'cond_rating3_2', 'cond_rating3_3'];
      default:
        return condition.isNotEmpty ? const ['cond_other_1'] : const [];
    }
  }

  /// The condition paragraph for a rating: the bank sentences of that rating as one paragraph. A sentence the
  /// admin switched off is left out without a gap.
  String _conditionPhrase(String condition, {String component = ''}) {
    final ids = _conditionRuleIds(condition.toLowerCase().trim(), condition);
    if (ids.isEmpty) return '';
    final plural = _isPluralComponent(component);
    final values = {
      '{SUBJECT}': component.isNotEmpty ? 'The $component' : 'The overall condition',
      '{IS_ARE}': plural ? 'are' : 'is',
      '{HAS_HAVE}': plural ? 'have' : 'has',
      '{RATING}': condition,
    };
    return joinSentences([for (final id in ids) _rule(id, const {}, values: values)]);
  }

  /// Append a rich condition note + any user-entered detail notes.
  void _addConditionNotes(
    List<String> phrases,
    Map<String, String> answers,
    String conditionKey,
    String notesKey, {
    String component = '',
    bool fullStop = false,
  }) {
    final condition = _val(answers, conditionKey);
    if (condition.isNotEmpty) {
      final paragraph = _conditionPhrase(condition, component: component);
      if (paragraph.isNotEmpty) phrases.add(paragraph);
    }
    final lc = condition.toLowerCase();
    if (lc == 'unsatisfactory' ||
        lc == 'fair' ||
        lc == 'very poor' ||
        lc == 'poor' ||
        lc == 'unsatisfactory and poor' ||
        lc == '3') {
      final notes = _val(answers, notesKey);
      if (notes.isNotEmpty) {
        phrases.add(fullStop ? _endWithStop(_capitalizeFirst(notes)) : _capitalizeFirst(notes));
      }
    }
  }

  /// The surveyor's own words with a full stop at the end when they end with none (client 7 Dec 2026: "no punctuation in
  /// internal decoration sentence").
  static String _endWithStop(String text) {
    final t = text.trimRight();
    return RegExp(r'[.!?:;]$').hasMatch(t) ? t : '$t.';
  }

  /// Append user-typed remarks directly (already surveyor-written prose).
  static void _addRemarks(
    List<String> phrases,
    Map<String, String> answers,
    String remarksKey, {
    bool fullStop = false,
  }) {
    final remarks = _val(answers, remarksKey);
    if (remarks.isNotEmpty) {
      phrases.add(fullStop ? _endWithStop(_capitalizeFirst(remarks)) : _capitalizeFirst(remarks));
    }
  }

  /// Convert a number string to a word for counts up to 20.
  static String _numberWord(String n) {
    const words = {
      '1': 'one',
      '2': 'two',
      '3': 'three',
      '4': 'four',
      '5': 'five',
      '6': 'six',
      '7': 'seven',
      '8': 'eight',
      '9': 'nine',
      '10': 'ten',
      '11': 'eleven',
      '12': 'twelve',
      '13': 'thirteen',
      '14': 'fourteen',
      '15': 'fifteen',
      '16': 'sixteen',
      '17': 'seventeen',
      '18': 'eighteen',
      '19': 'nineteen',
      '20': 'twenty',
    };
    return words[n.trim()] ?? n.trim();
  }

  /// Pluralise a room label if count > 1.
  static String _pluralRoom(String count, String singular) {
    final n = int.tryParse(count.trim()) ?? 1;
    if (n <= 1) return singular;
    // Special plurals
    if (singular == 'WC') return 'WCs';
    if (singular == 'conservatory') return 'conservatories';
    if (singular == 'utility room') return 'utility rooms';
    return '${singular}s';
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  STANDARD PID SCREEN (generic material + condition + remarks)
  // ═══════════════════════════════════════════════════════════════════════

  List<String> _standardPid(
    Map<String, String> answers, {
    required String componentName,
    String componentArticle = 'The',
    String componentVerb = 'are',
    String? descriptionKey,
    required List<String> cbIds,
    required Map<String, String> cbLabels,
    String? otherCb,
    String? otherText,
    required String conditionKey,
    required String notesKey,
    required String remarksKey,
    bool fullStop = false,
  }) {
    final phrases = <String>[];
    final items = _checkedLabels(answers, cbIds, cbLabels);
    if (otherCb != null && otherText != null) {
      _addOther(items, answers, otherCb, otherText);
    }
    if (items.isNotEmpty) {
      final materials = {'{MATERIALS}': _mixedDescription(items)};
      final text = descriptionKey != null
          ? _k(descriptionKey, materials)
          : _k('VB.common.PID_DESCRIPTION',
              {'{ARTICLE}': componentArticle, '{COMPONENT}': componentName, '{VERB}': componentVerb, ...materials});
      if (text != null) phrases.add(text);
    }
    _addConditionNotes(phrases, answers, conditionKey, notesKey,
        component: componentName, fullStop: fullStop);
    _addRemarks(phrases, answers, remarksKey, fullStop: fullStop);
    return phrases;
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  VALUATION DETAILS
  // ═══════════════════════════════════════════════════════════════════════

  List<String> _generalDetails(Map<String, String> answers) {
    // The sentences are worked out block by block and printed in the order of the client's report (29 Nov 2026).
    final blocks = <String, List<String>>{};
    var phrases = <String>[];
    void block(String name) => phrases = blocks[name] = <String>[];
    // Adds one bank sentence, or nothing when it is switched off.
    void put(String? s) {
      if (s != null && s.isNotEmpty) phrases.add(s);
    }

    block('party');
    // Party Disclosure (client, 29 Nov 2026): the first sentence of the report.
    final party = _val(answers, 'actv_party_disclosure').toLowerCase();
    if (party == 'none') put(_k('VB.general_details.PARTY_NONE'));
    if (party == 'conflict') put(_k('VB.general_details.PARTY_CONFLICT'));

    block('status');
    // Status and Finishes (client, 29 Nov 2026): "Status: At the time of my inspection, the property was occupied." and
    // "At the time of the inspection, the property is partly furnished, and the floors are fully covered."
    final status = _say(answers, 'actv_status');
    if (status.isNotEmpty) put(_k('VB.general_details.STATUS', {'{STATUS}': status.toLowerCase()}));
    final finishes = _say(answers, 'actv_finishes').toLowerCase().replaceAll('partially furnished', 'partly furnished');
    final carpetedStored = _val(answers, 'actv_carpeted');
    final carpeted = const {'Fully': 'fully covered', 'Partially': 'partially covered', 'Uncovered': 'uncovered'}[carpetedStored] ??
        _say(answers, 'actv_carpeted').toLowerCase();
    if (finishes.isNotEmpty && carpeted.isNotEmpty) {
      put(_k('VB.general_details.FINISHES', {'{FINISHES}': finishes, '{CARPETED}': carpeted}));
    } else if (finishes.isNotEmpty) {
      put(_k('VB.general_details.FINISHES_ONLY', {'{FINISHES}': finishes}));
    } else if (carpeted.isNotEmpty) {
      put(_k('VB.general_details.FLOORS_ONLY', {'{CARPETED}': carpeted}));
    }

    block('purpose');
    // Purpose (client, 29 Nov 2026): "... for the purpose of calculating the market value / shared ownership / staircasing /
    // help to buy repayment / compulsory purchase / other value of the subject property."
    final reason = _val(answers, 'actv_vl_reason');
    if (reason.isNotEmpty && OptionLabels.named(answers, 'actv_vl_reason')) {
      final words = const {
            'Market Value': 'market',
            'Help to Buy': 'help to buy repayment',
          }[reason] ??
          _say(answers, 'actv_vl_reason').toLowerCase();
      put(_k('VB.general_details.PURPOSE', {'{REASON}': words}));
    }

    block('weather');
    final weather = _say(answers, 'actv_weather');
    if (weather.isNotEmpty && OptionLabels.named(answers, 'actv_weather')) {
      put(joinSentences([
        _k('VB.general_details.WEATHER', {'{WEATHER}': weather.toLowerCase() == 'snow' ? 'snowy' : weather.toLowerCase()}),
        _k('VB.general_details.WEATHER_NOTE'),
      ]));
    }

    block('tenure');
    final tenure = _say(answers, 'actv_tenure');
    if (tenure.isNotEmpty) {
      put(joinSentences([
        _k('VB.general_details.TENURE', {'{TENURE}': tenure.toLowerCase()}),
        _k('VB.general_details.TENURE_ADVICE'),
      ]));
    }

    block('type');
    // Property Type + bedrooms in one sentence (client, 13 Nov 2026):
    // "The property is a detached house providing three bedrooms."
    final type = _val(answers, 'actv_type');
    final legacyType = const {'flat', 'house'}.contains(type.toLowerCase()) ||
        (type.toLowerCase() == 'bungalow' &&
            _val(answers, 'actv_sub_type').isNotEmpty);
    if (type.isNotEmpty && !legacyType && OptionLabels.named(answers, 'actv_type')) {
      final typeWords = _say(answers, 'actv_type');
      final isOther = type.toLowerCase() == 'other';
      final words = isOther ? typeWords : typeWords.toLowerCase();
      final bedrooms = _say(answers, 'actv_bedrooms').toLowerCase();
      final typeValues = {'{ARTICLE}': _article(words), '{TYPE}': words};
      if (bedrooms.isEmpty) {
        put(_k('VB.general_details.PROPERTY_TYPE', typeValues));
      } else {
        put(_k(
          _val(answers, 'actv_bedrooms') == 'One'
              ? 'VB.general_details.PROPERTY_TYPE_BEDROOM'
              : 'VB.general_details.PROPERTY_TYPE_BEDROOMS',
          {...typeValues, '{BEDROOMS}': bedrooms},
        ));
      }
    }

    // Surveys saved before the single Property Type list keep their old wording.
    if (type.isNotEmpty && legacyType) {
      final safeSubType = type == 'Flat' ||
              !OptionLabels.named(answers, 'actv_sub_type')
          ? ''
          : _say(answers, 'actv_sub_type');
      final subTypeDescription = _propertySubTypeDescription(safeSubType);
      final typeWords = _say(answers, 'actv_type');
      final leadWord =
          subTypeDescription.isNotEmpty ? subTypeDescription : typeWords;
      final legacyValues = {'{ARTICLE}': _article(leadWord), '{TYPE}': typeWords.toLowerCase()};
      put(subTypeDescription.isNotEmpty
          ? _k('VB.general_details.LEGACY_PROPERTY_SUB_TYPE', {...legacyValues, '{SUBTYPE}': subTypeDescription})
          : _k('VB.general_details.LEGACY_PROPERTY_TYPE', legacyValues));
    }

    if (type == 'Flat') {
      final storedFlatType = _val(answers, 'actv_flat_type');
      final flatType = _say(answers, 'actv_flat_type');
      final buildType = _say(answers, 'actv_build_type');
      if (flatType.isNotEmpty || buildType.isNotEmpty) {
        final isMaisonette = storedFlatType.isNotEmpty && storedFlatType != 'Flat';
        if (isMaisonette && buildType.isNotEmpty) {
          put(_k('VB.general_details.FLAT_MAISONETTE_BUILDING',
              {'{FLAT_TYPE}': flatType.toLowerCase(), '{BUILD_TYPE}': buildType.toLowerCase()}));
        } else if (isMaisonette) {
          put(_k('VB.general_details.FLAT_MAISONETTE', {'{FLAT_TYPE}': flatType.toLowerCase()}));
        } else if (buildType.isNotEmpty) {
          put(_k('VB.general_details.FLAT_BUILDING', {'{BUILD_TYPE}': buildType.toLowerCase()}));
        }
      }
    }

    block('construction');
    // Construction (client, 13 Nov 2026): "The property is believed to be constructed using
    // traditional masonry, solid wall, ... other construction."
    final built = _checkedLabels(answers, [
      'cb_c_masonry',
      'cb_c_solid',
      'cb_c_cavity',
      'cb_c_timber',
      'cb_c_steel',
      'cb_c_concrete',
      'cb_c_precast',
      'cb_c_system',
    ], {
      'cb_c_masonry': 'traditional masonry',
      'cb_c_solid': 'solid wall',
      'cb_c_cavity': 'cavity wall',
      'cb_c_timber': 'timber frame',
      'cb_c_steel': 'steel frame',
      'cb_c_concrete': 'concrete wall',
      'cb_c_precast': 'precast concrete panels',
      'cb_c_system': 'system-built',
    });
    if (_isChecked(answers['cb_c_other'])) {
      final typed = _val(answers, 'et_c_other_text');
      if (typed.isNotEmpty) built.add(typed.toLowerCase());
    }
    if (built.isNotEmpty) {
      put(_k('VB.general_details.CONSTRUCTION', {'{LIST}': _toWords(built)}));
    }
    // Concrete or precast concrete (client, 29 Nov 2026): the lender advisory sentence.
    if (_isChecked(answers['cb_c_concrete']) || _isChecked(answers['cb_c_precast'])) {
      put(_k('VB.general_details.CONCRETE_ADVISORY'));
    }

    // Surveys saved with the earlier Construction ticks keep their old wording.
    final construction = _checkedLabels(answers, [
      'cb_non_traditional_construction',
      'cb_LPS',
      'cb_concrete',
      'cb_steel',
      'cb_timber',
      'cb_modular',
    ], {
      'cb_non_traditional_construction': 'pre-cast reinforced concrete (PRC)',
      'cb_LPS': 'large panel system',
      'cb_concrete': 'concrete',
      'cb_steel': 'steel frame',
      'cb_timber': 'timber frame',
      'cb_modular': 'modular',
    });
    final systemType = _val(answers, 'et_system_type');
    if (construction.isNotEmpty) {
      final list = {'{LIST}': _toWords(construction)};
      put(joinSentences([
        systemType.isEmpty
            ? _k('VB.general_details.LEGACY_NON_TRADITIONAL', list)
            : _k('VB.general_details.LEGACY_NON_TRADITIONAL_SYSTEM', {...list, '{SYSTEM}': systemType}),
        _k('VB.general_details.LEGACY_NON_TRADITIONAL_ADVICE'),
      ]));
    }

    block('year');
    // Year Built (client, 13 Nov 2026): the year, or the period, or "unknown".
    final age = _val(answers, 'et_age');
    final band = _say(answers, 'actv_year_band');
    final yearTail = _k('VB.general_details.YEAR_TAIL');
    if (age.isNotEmpty) {
      put(joinSentences([_k('VB.general_details.YEAR_BUILT', {'{YEAR}': age}), yearTail]));
    } else if (_val(answers, 'actv_year_band') == 'Exact construction date unknown') {
      put(joinSentences([_k('VB.general_details.YEAR_UNKNOWN'), yearTail]));
    } else if (band.isNotEmpty) {
      put(joinSentences([_k('VB.general_details.YEAR_BUILT', {'{YEAR}': band}), yearTail]));
    }

    block('extended');
    // Extension (client, 13 Nov 2026): "The property has been extended to provide side, rear, ... accommodation."
    final extended = _checkedLabels(answers, [
      'cb_ext_side',
      'cb_ext_rear',
      'cb_ext_front',
      'cb_ext_single',
      'cb_ext_two',
      'cb_ext_roof',
      'cb_ext_loft',
    ], {
      'cb_ext_side': 'side',
      'cb_ext_rear': 'rear',
      'cb_ext_front': 'front',
      'cb_ext_single': 'single-storey',
      'cb_ext_two': 'two-storey',
      'cb_ext_roof': 'roof',
      'cb_ext_loft': 'loft',
    });
    // Client 17 Nov: Age of Extension (Date of Extension) is printed inside the Extension sentence.
    final extYear = _val(answers, 'et_age_extension');
    if (extended.isNotEmpty) {
      final list = {'{LIST}': _toWords(extended)};
      put(extYear.isEmpty
          ? _k('VB.general_details.EXTENDED', list)
          : _k('VB.general_details.EXTENDED_WHEN', {...list, '{YEAR}': extYear}));
    } else if (extYear.isNotEmpty) {
      put(_k('VB.general_details.EXTENDED_YEAR', {'{YEAR}': extYear}));
    }

    block('listed');
    if (_isChecked(answers['cb_is_listed_building'])) {
      put(_k('VB.general_details.LISTED_BUILDING'));
    }

    // Client's order: Weather, Property Type, Property Built, Construction, Year Extended, Status, Finishes, Tenure, Purpose, Listed.
    return [
      for (final name in const ['party', 'weather', 'type', 'year', 'construction', 'extended', 'status', 'tenure', 'purpose', 'listed'])
        ...?blocks[name],
    ];
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  PROPERTY ASSESSMENT
  // ═══════════════════════════════════════════════════════════════════════

  List<String> _noOfRooms(Map<String, String> answers) {
    final phrases = <String>[];
    final rooms = <String>[];

    void addRoom(String key, String singular) {
      final v = _val(answers, key);
      if (v.isNotEmpty && v != '0') {
        rooms.add('${_numberWord(v)} ${_pluralRoom(v, singular)}');
      }
    }

    addRoom('et_liv', 'reception room');
    addRoom('et_kit', 'kitchen');
    addRoom('et_bed', 'bedroom');
    addRoom('et_bath', 'bathroom');
    addRoom('et_wc', 'WC');
    addRoom('et_ut', 'utility room');
    addRoom('et_con', 'conservatory');

    final otherName = _val(answers, 'et_other_name');
    final otherCount = _val(answers, 'et_other');
    if (otherCount.isNotEmpty && otherCount != '0' && otherName.isNotEmpty) {
      final name = otherName.toLowerCase();
      rooms.add('${_numberWord(otherCount)} ${_pluralRoom(otherCount, name)}');
    }

    if (rooms.isNotEmpty) {
      final s = _k('VB.no_of_rooms.ACCOMMODATION', {'{LIST}': _toWords(rooms)});
      if (s != null) phrases.add(s);
    }
    return phrases;
  }

  List<String> _accommodationSummary(Map<String, String> answers) {
    final phrases = <String>[];
    // Adds one bank sentence, or nothing when it is switched off.
    void put(String? s) {
      if (s != null && s.isNotEmpty) phrases.add(s);
    }

    // Ground / Other Structures (client, 29 Nov 2026): Parking, Garage, Outbuilding, Garden, each one sentence.
    final parking = _checkedLabels(answers, [
      'cb_parking_private',
      'cb_parking_space',
      'cb_car_port',
      'cb_parking_communal',
    ], {
      'cb_parking_private': 'private parking',
      'cb_parking_space': 'allocated parking',
      'cb_car_port': 'a carport',
      'cb_parking_communal': 'communal parking spaces',
    });
    _addOther(parking, answers, 'cb_other_720', 'et_other_792');
    if (_isChecked(answers['cb_none']) && parking.isEmpty) {
      put(_k('VB.accommodation_summary.NO_PARKING'));
    } else if (parking.isNotEmpty) {
      put(_k('VB.accommodation_summary.PARKING', {'{LIST}': _toWords(parking)}));
    }

    final garage = _checkedLabels(answers, [
      'cb_garage',
      'cb_single',
      'cb_double',
      'cb_detached',
      'cb_semi_detached',
      'cb_garage_block',
    ], {
      'cb_garage': 'a garage',
      'cb_single': 'a single garage',
      'cb_double': 'a double garage',
      'cb_detached': 'a detached garage',
      'cb_semi_detached': 'a semi-detached garage',
      'cb_garage_block': 'a garage in a block of garages',
    });
    _addOther(garage, answers, 'cb_garage_other', 'et_garage_other_text');
    if (garage.isNotEmpty) put(_k('VB.accommodation_summary.GARAGE', {'{LIST}': _toWords(garage)}));

    final outbuildings = _checkedLabels(answers, [
      'cb_ob_summer',
      'cb_ob_office',
      'cb_ob_workshop',
      'cb_ob_annex',
      'cb_ob_games',
      'cb_ob_gym',
    ], {
      'cb_ob_summer': 'summer house',
      'cb_ob_office': 'office',
      'cb_ob_workshop': 'workshop',
      'cb_ob_annex': 'annex',
      'cb_ob_games': 'games room',
      'cb_ob_gym': 'gym',
    });
    // The earlier "Outbuildings" tick with its description box prints as one more item.
    final described = _val(answers, 'et_describe');
    if (_isChecked(answers['cb_external_outbuildings']) && described.isNotEmpty) outbuildings.add(described);
    if (outbuildings.isNotEmpty) {
      put(_k('VB.accommodation_summary.OUTBUILDING', {'{LIST}': _toWords(outbuildings)}));
    }

    if (_isChecked(answers['cb_external_garden']) || _hasAny(answers, ['cb_gd_front', 'cb_gd_side', 'cb_gd_rear', 'cb_gd_communal', 'cb_gd_courtyard', 'cb_gd_other'])) {
      final areas = _checkedLabels(answers, [
        'cb_gd_front',
        'cb_gd_side',
        'cb_gd_rear',
        'cb_gd_communal',
        'cb_gd_courtyard',
      ], {
        'cb_gd_front': 'front',
        'cb_gd_side': 'side',
        'cb_gd_rear': 'rear',
        'cb_gd_communal': 'communal',
        'cb_gd_courtyard': 'courtyard',
      });
      _addOther(areas, answers, 'cb_gd_other', 'et_gd_other_text');
      put(areas.isEmpty
          ? _k('VB.accommodation_summary.GARDEN')
          : _k('VB.accommodation_summary.GARDEN_AREAS', {'{LIST}': _toWords(areas)}));
    }

    return phrases;
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  PROPERTY INSPECTION – OUTSIDE (custom screens)
  // ═══════════════════════════════════════════════════════════════════════

  /// Adds one bank paragraph, or nothing when every sentence in it is switched off.
  static void _put(List<String> phrases, String? s) {
    if (s != null && s.isNotEmpty) phrases.add(s);
  }

  List<String> _pitchedRoof(Map<String, String> answers) {
    final phrases = <String>[];
    final items = _checkedLabels(answers, [
      'cb_tile',
      'cb_natural_slate',
      'cb_artificial_slate',
      'cb_stone_pr',
      'cb_thatch',
      'cb_original_pr',
      'cb_replaced_pr',
    ], {
      'cb_tile': 'tile',
      'cb_natural_slate': 'natural slate',
      'cb_artificial_slate': 'artificial slate',
      'cb_stone_pr': 'stone',
      'cb_thatch': 'thatch',
      'cb_original_pr': 'original',
      'cb_replaced_pr': 'replacement',
    });
    _addOther(items, answers, 'cb_other_909', 'et_other_777');
    if (items.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_pitched_roof.LEGACY_COVERING', {'{MATERIALS}': _mixedDescription(items)}),
            _k('VB.val_pitched_roof.LEGACY_COVERING_INSPECTED'),
          ]));
    }
    _addConditionNotes(phrases, answers, 'actv_condition_pitched_roof',
        'et_notes_pitched_roof',
        component: 'pitched roof covering');

    if (_isChecked(answers['cb_partial_view_pr'])) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_pitched_roof.PARTIAL_VIEW'),
            _k('VB.val_pitched_roof.PARTIAL_VIEW_SCAFFOLD'),
            _k('VB.val_pitched_roof.PARTIAL_VIEW_SPECIALIST'),
          ]));
    }
    final vis = _val(answers, 'actv_visibility_pr');
    if (vis.isNotEmpty) {
      _put(phrases, _k('VB.val_pitched_roof.VISIBILITY', {'{VISIBILITY}': vis.toLowerCase()}));
    }
    final visCond = _val(answers, 'actv_visibility_condition_pr');
    if (visCond.isNotEmpty) {
      phrases.add(
          _conditionPhrase(visCond, component: 'visible portion of the roof'));
    }
    if (visCond.toLowerCase() == 'unsatisfactory') {
      final vn = _val(answers, 'et_visibility_notes_pr');
      if (vn.isNotEmpty) phrases.add(_capitalizeFirst(vn));
    }
    final vent = _val(answers, 'actv_roof_ventilation_pr');
    if (vent.isNotEmpty) {
      _put(phrases, _k('VB.val_pitched_roof.VENTILATION', {'{VENTILATION}': vent.toLowerCase()}));
    }

    _addRemarks(phrases, answers, 'et_general_remarks_pitched_roof');
    return phrases;
  }

  List<String> _flatRoof(Map<String, String> answers) {
    final phrases = <String>[];
    final items = _checkedLabels(answers, [
      'cb_felt_fr',
      'cb_asphalt_fr',
      'cb_lead_fr',
      'cb_zinc_fr',
    ], {
      'cb_felt_fr': 'mineral felt',
      'cb_asphalt_fr': 'asphalt',
      'cb_lead_fr': 'lead',
      'cb_zinc_fr': 'zinc',
    });
    _addOther(items, answers, 'cb_other_883', 'et_other_824');
    if (items.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_flat_roof.LEGACY_COVERING', {'{MATERIALS}': _mixedDescription(items)}),
            _k('VB.val_flat_roof.LEGACY_LIFESPAN'),
            _k('VB.val_flat_roof.LEGACY_REPAIRS'),
          ]));
    }
    _addConditionNotes(
        phrases, answers, 'actv_condition_flat_roof', 'et_notes_flat_roof',
        component: 'flat roof covering');

    _addRemarks(phrases, answers, 'et_general_remarks_flat_roof');
    return phrases;
  }

  List<String> _otherRoof(Map<String, String> answers) {
    final phrases = <String>[];
    final roofName = _val(answers, 'et_other_roof_name');

    final pitched = _checkedLabels(answers, [
      'cb_tile_or',
      'cb_natural_slate_or',
      'cb_artificial_slate_or',
      'cb_stone_or',
      'cb_thatch_or',
      'cb_original_or',
      'cb_replaced_or',
    ], {
      'cb_tile_or': 'tile',
      'cb_natural_slate_or': 'natural slate',
      'cb_artificial_slate_or': 'artificial slate',
      'cb_stone_or': 'stone',
      'cb_thatch_or': 'thatch',
      'cb_original_or': 'original',
      'cb_replaced_or': 'replacement',
    });
    _addOther(pitched, answers, 'cb_other_909_or', 'et_other_777_or');

    final flat = _checkedLabels(answers, [
      'cb_felt_or',
      'cb_asphalt_or',
      'cb_lead_or',
      'cb_zinc_or',
    ], {
      'cb_felt_or': 'mineral felt',
      'cb_asphalt_or': 'asphalt',
      'cb_lead_or': 'lead',
      'cb_zinc_or': 'zinc',
    });
    _addOther(flat, answers, 'cb_other_883_or', 'et_other_824_or');

    final allItems = [...pitched, ...flat];
    if (allItems.isNotEmpty) {
      final materials = _mixedDescription(allItems);
      _put(
          phrases,
          joinSentences([
            roofName.isNotEmpty
                ? _k('VB.val_other_roof.LEGACY_COVERING_NAMED',
                    {'{NAME}': _capitalizeFirst(roofName), '{MATERIALS}': materials})
                : _k('VB.val_other_roof.LEGACY_COVERING', {'{MATERIALS}': materials}),
            _k('VB.val_other_roof.LEGACY_COVERING_INSPECTED'),
          ]));
    }

    _addConditionNotes(
        phrases, answers, 'actv_condition_other_roof', 'et_notes_other_roof',
        component: 'secondary roof covering');

    if (_isChecked(answers['cb_partial_view_or'])) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_other_roof.PARTIAL_VIEW'),
            _k('VB.val_other_roof.PARTIAL_VIEW_ELEVATED'),
          ]));
    }
    final visCond = _val(answers, 'actv_visibility_condition_or');
    if (visCond.isNotEmpty) {
      phrases.add(_conditionPhrase(visCond,
          component: 'visible portion of the secondary roof'));
    }
    if (visCond.toLowerCase() == 'unsatisfactory') {
      final vn = _val(answers, 'et_visibility_notes_or');
      if (vn.isNotEmpty) phrases.add(_capitalizeFirst(vn));
    }
    final vent = _val(answers, 'actv_roof_ventilation_or');
    if (vent.isNotEmpty) {
      _put(phrases, _k('VB.val_other_roof.VENTILATION', {'{VENTILATION}': vent.toLowerCase()}));
    }

    _addRemarks(phrases, answers, 'et_general_remarks_other_roof');
    return phrases;
  }

  List<String> _wallsType(Map<String, String> answers) {
    final phrases = <String>[];
    final items = _checkedLabels(answers, [
      'cb_solid_wt',
      'cb_cavity_wt',
      'cb_timber_frame_wt',
      'cb_stone_wt',
      'cb_brick_wt',
      'cb_single_skin_wt',
      'cb_render_wt',
    ], {
      'cb_solid_wt': 'solid',
      'cb_cavity_wt': 'cavity',
      'cb_timber_frame_wt': 'timber frame',
      'cb_stone_wt': 'stone',
      'cb_brick_wt': 'brick',
      'cb_single_skin_wt': 'single skin',
      'cb_render_wt': 'rendered',
    });
    _addOther(items, answers, 'cb_other_1009', 'et_other_142');
    if (items.isNotEmpty) {
      _put(phrases, _k('VB.val_walls_type.LEGACY_WALLS', {'{MATERIALS}': _mixedDescription(items)}));
    }
    _addConditionNotes(
        phrases, answers, 'actv_condition_walls', 'et_notes_walls',
        component: 'external walls');

    final thickness = _val(answers, 'et_wall_thickness');
    if (thickness.isNotEmpty) {
      _put(phrases, _k('VB.val_walls_type.THICKNESS', {'{THICKNESS}': thickness}));
    }

    final movement = _say(answers, 'actv_building_movement');
    if (_val(answers, 'actv_building_movement').toLowerCase() == 'none') {
      // "Evidence of building movement was noted: none ... the movement
      // appears consistent" contradicted itself; keep the examination only.
      _put(phrases, _k('VB.val_walls_type.MOVEMENT_EXAMINED'));
    } else if (movement.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_walls_type.MOVEMENT_EXAMINED'),
            _k('VB.val_walls_type.MOVEMENT_NOTED', {'{MOVEMENT}': movement.toLowerCase()}),
            _k('VB.val_walls_type.MOVEMENT_CONSISTENT'),
          ]));
    }

    if (_isChecked(answers['cb_risk_of_further_movement'])) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_walls_type.FURTHER_MOVEMENT_RISK'),
            _k('VB.val_walls_type.FURTHER_MOVEMENT_ENGINEER'),
          ]));
    }

    _addRemarks(phrases, answers, 'et_general_remarks_walls');
    return phrases;
  }

  List<String> _wallTieCorrosion(Map<String, String> answers) {
    final phrases = <String>[];
    if (_isChecked(answers['cb_wall_tie_corrosion'])) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_wall_tie_corrosion.EVIDENCE'),
            _k('VB.val_wall_tie_corrosion.SERIOUS'),
            _k('VB.val_wall_tie_corrosion.SPECIALIST'),
          ]));
    }
    _addRemarks(phrases, answers, 'et_general_remarks_wall_tie');
    return phrases;
  }

  List<String> _floorExt(Map<String, String> answers) {
    final phrases = <String>[];

    // Ground floor
    final gf = _checkedLabels(answers, [
      'cb_solid_gf',
      'cb_timber_gf',
    ], {
      'cb_solid_gf': 'solid concrete',
      'cb_timber_gf': 'suspended timber',
    });
    _addOther(gf, answers, 'cb_other_327', 'et_other_469');
    if (gf.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_floor_ext.LEGACY_GROUND_FLOOR', {'{MATERIALS}': _toWords(gf)}),
            _k('VB.val_floor_ext.LEGACY_GROUND_FLOOR_COVERINGS'),
          ]));
    }
    _addConditionNotes(
        phrases, answers, 'actv_condition_floor_ext', 'et_notes_floor_ext',
        component: 'ground floor');
    _addRemarks(phrases, answers, 'et_general_remarks_floor_ext');

    // Upper floor
    final uf = _checkedLabels(answers, [
      'cb_solid_uf',
      'cb_timber_uf',
    ], {
      'cb_solid_uf': 'solid concrete',
      'cb_timber_uf': 'suspended timber',
    });
    _addOther(uf, answers, 'cb_other_327_u', 'et_other_469_u');
    if (uf.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_floor_ext.LEGACY_UPPER_FLOORS', {'{MATERIALS}': _toWords(uf)}),
            _k('VB.val_floor_ext.LEGACY_UPPER_FLOORS_DEFLECTION'),
          ]));
    }
    _addConditionNotes(
        phrases, answers, 'actv_condition_upper_floor', 'et_notes_upper_floor',
        component: 'upper floors');
    _addRemarks(phrases, answers, 'et_general_remarks_upper_floor');

    return phrases;
  }

  List<String> _subFloorVents(Map<String, String> answers) {
    final phrases = <String>[];
    final vents = _val(answers, 'actv_sub_floor_vents');
    if (vents.isNotEmpty) {
      if (vents.toLowerCase() == 'adequate') {
        _put(
            phrases,
            joinSentences([
              _k('VB.val_sub_floor_vents.ADEQUATE'),
              _k('VB.val_sub_floor_vents.ADEQUATE_ESSENTIAL'),
            ]));
      } else if (vents.toLowerCase() == 'inadequate') {
        _put(
            phrases,
            joinSentences([
              _k('VB.val_sub_floor_vents.INADEQUATE'),
              _k('VB.val_sub_floor_vents.INADEQUATE_ADVICE'),
            ]));
      } else {
        _put(phrases,
            _k('VB.val_sub_floor_vents.ASSESSED', {'{ASSESSED}': _say(answers, 'actv_sub_floor_vents').toLowerCase()}));
      }
    }
    _addConditionNotes(
        phrases, answers, 'actv_condition_sub_floor', 'et_notes_sub_floor',
        component: 'sub-floor ventilation');
    _addRemarks(phrases, answers, 'et_general_remarks_sub_floor');
    return phrases;
  }

  List<String> _garage(Map<String, String> answers) {
    final phrases = <String>[];
    final type = _val(answers, 'actv_garage_type');
    final number = _val(answers, 'actv_number_of_garage');
    final typeLower = type.toLowerCase();
    final numberLower = number.toLowerCase();
    if (typeLower == 'block of garage') {
      _put(phrases, _k('VB.val_garage.LEGACY_BLOCK'));
    } else if (type.isNotEmpty) {
      final typeWords = _say(answers, 'actv_garage_type');
      final numberWords = _say(answers, 'actv_number_of_garage');
      final countDescription = numberWords != number
          ? '${_article(numberWords)} ${numberWords.toLowerCase()}'
          : switch (numberLower) {
              'single' => 'a single',
              'double' => 'a double',
              _ => _article(typeWords),
            };
      _put(
          phrases,
          _k('VB.val_garage.LEGACY_GARAGE',
              {'{COUNT}': countDescription, '{TYPE}': typeWords.toLowerCase()}));
    }
    _addConditionNotes(
        phrases, answers, 'actv_condition_garage', 'et_notes_garage',
        component: 'garage');
    _addRemarks(phrases, answers, 'et_general_remarks_garage');
    return phrases;
  }

  List<String> _outbuildings(Map<String, String> answers) {
    final phrases = <String>[];
    final desc = _val(answers, 'et_outbuilding_describe');
    if (desc.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_outbuildings.LEGACY_OUTBUILDINGS', {'{DESC}': desc}),
            _k('VB.val_outbuildings.LEGACY_OUTBUILDINGS_INSPECTED'),
          ]));
    }
    _addConditionNotes(phrases, answers, 'actv_condition_outbuildings',
        'et_notes_outbuildings',
        component: 'outbuildings');
    _addRemarks(phrases, answers, 'et_general_remarks_outbuildings');
    return phrases;
  }

  List<String> _site(Map<String, String> answers) {
    final phrases = <String>[];
    final fencing = _checkedLabels(answers, [
      'cb_fences',
      'cb_retaining_walls',
      'cb_hedges',
      'cb_walls_site',
      'cb_railings',
      'cb_none_site',
      'cb_wire_mesh',
    ], {
      'cb_fences': 'fences',
      'cb_retaining_walls': 'retaining walls',
      'cb_hedges': 'hedges',
      'cb_walls_site': 'walls',
      'cb_railings': 'railings',
      'cb_none_site': 'no defined boundaries',
      'cb_wire_mesh': 'wire mesh fencing',
    });
    _addOther(fencing, answers, 'cb_other_720_site', 'et_other_792_site');
    if (fencing.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_site.BOUNDARIES', {'{LIST}': _toWords(fencing)}),
            _k('VB.val_site.BOUNDARIES_INSPECTED'),
          ]));
    }
    if (_isChecked(answers['cb_boundaries_well_defined'])) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_site.WELL_DEFINED'),
            _k('VB.val_site.WELL_DEFINED_LEGAL'),
          ]));
    }
    if (_isChecked(answers['cb_trees_within_root'])) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_site.TREES'),
            _k('VB.val_site.TREES_TPO'),
            _k('VB.val_site.TREES_ADVICE'),
          ]));
    }
    _addConditionNotes(phrases, answers, 'actv_condition_site', 'et_notes_site',
        component: 'site boundaries');
    _addRemarks(phrases, answers, 'et_general_remarks_site');
    return phrases;
  }

  List<String> _drainage(Map<String, String> answers) {
    final phrases = <String>[];
    final items = _checkedLabels(answers, [
      'cb_mains_dr',
      'cb_septic_tank',
      'cb_cess_pit',
      'cb_private_dr',
      'cb_shared_dr',
    ], {
      'cb_mains_dr': 'mains drainage',
      'cb_septic_tank': 'a septic tank',
      'cb_cess_pit': 'a cess pit',
      'cb_private_dr': 'a private system',
      'cb_shared_dr': 'a shared system',
    });
    _addOther(items, answers, 'cb_other_299', 'et_other_120');
    if (items.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_drainage.SERVED', {'{LIST}': _toWords(items)}),
            _k('VB.val_drainage.SERVED_NOT_TESTED'),
          ]));
    }
    if (_isChecked(answers['cb_test_required'])) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_drainage.TEST_REQUIRED'),
            _k('VB.val_drainage.TEST_REQUIRED_LEGAL'),
          ]));
    }
    _addConditionNotes(
        phrases, answers, 'actv_condition_drainage', 'et_notes_drainage',
        component: 'drainage');
    _addRemarks(phrases, answers, 'et_general_remarks_drainage');
    return phrases;
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  PROPERTY INSPECTION – INSIDE (custom screens)
  // ═══════════════════════════════════════════════════════════════════════

  List<String> _roofSpace(Map<String, String> answers) {
    final phrases = <String>[];
    final material = _checkedLabels(answers, [
      'cb_trussed',
      'cb_rafters',
      'cb_purlins',
      'cb_braced_lined',
      'cb_unlined',
      'cb_no_access_statereason',
    ], {
      'cb_trussed': 'trussed rafter',
      'cb_rafters': 'traditional rafter and purlin',
      'cb_purlins': 'purlin',
      'cb_braced_lined': 'braced and lined',
      'cb_unlined': 'unlined',
      'cb_no_access_statereason': 'no access',
    });
    if (material.contains('no access')) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_roof_space.NO_ACCESS'),
            _k('VB.val_roof_space.NO_ACCESS_ASSESS'),
            _k('VB.val_roof_space.NO_ACCESS_LIMITATION'),
          ]));
    } else if (material.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_roof_space.LEGACY_ENTERED'),
            _k('VB.val_roof_space.LEGACY_STRUCTURE', {'{LIST}': _toWords(material)}),
          ]));
    }

    final limitations = _checkedLabels(answers, [
      'cb_stored_items',
      'cb_boarded',
      'cb_insulation',
    ], {
      'cb_stored_items': 'stored items restricting access',
      'cb_boarded': 'boarding over the joists',
      'cb_insulation': 'insulation between the joists',
    });
    _addOther(limitations, answers, 'cb_other_766', 'et_other_580');
    if (limitations.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_roof_space.LIMITED', {'{LIST}': _toWords(limitations)}),
            _k('VB.val_roof_space.LIMITED_CONCEALED'),
          ]));
    }

    _addConditionNotes(
        phrases, answers, 'actv_condition_roof_space', 'et_notes_roof_space',
        component: 'roof space');
    _addRemarks(phrases, answers, 'et_general_remarks_roof_space');
    return phrases;
  }

  List<String> _chimneyBreasts(Map<String, String> answers) {
    final phrases = <String>[];
    final items = _checkedLabels(answers, [
      'cb_used',
      'cb_sealed',
      'cb_vents',
      'cb_no_vents',
      'cb_removed_cb',
    ], {
      'cb_used': 'in use',
      'cb_sealed': 'sealed',
      'cb_vents': 'fitted with ventilation',
      'cb_no_vents': 'without ventilation',
      'cb_removed_cb': 'removed',
    });
    _addOther(items, answers, 'cb_other_1033', 'et_other_829');
    if (items.isNotEmpty) {
      _put(phrases, _k('VB.val_chimney_breasts.ARE', {'{LIST}': _toWords(items)}));
      if (items.contains('without ventilation')) {
        _put(
            phrases,
            joinSentences([
              _k('VB.val_chimney_breasts.NO_VENTS_RISK'),
              _k('VB.val_chimney_breasts.NO_VENTS_GRILLES'),
            ]));
      }
      if (items.contains('removed')) {
        _put(phrases, _k('VB.val_chimney_breasts.REMOVED'));
      }
    }
    _addConditionNotes(
        phrases, answers, 'actv_condition_chimney_br', 'et_notes_chimney_br',
        component: 'chimney breasts');
    _addRemarks(phrases, answers, 'et_general_remarks_chimney_br');
    return phrases;
  }

  List<String> _externalJoinery(Map<String, String> answers) {
    final phrases = <String>[];
    final frameMaterials = <String>[];
    final glazingTypes = <String>[];

    // Separate frame materials from glazing types
    for (final entry in {
      'cb_timber_ej': 'timber',
      'cb_galvanised': 'galvanised steel',
      'cb_aluminium': 'aluminium',
      'cb_upvc_ej': 'UPVC',
    }.entries) {
      if (_isChecked(answers[entry.key])) frameMaterials.add(entry.value);
    }
    for (final entry in {
      'cb_single_glazed': 'single glazed',
      'cb_double_glazed': 'double glazed',
      'cb_triple_glazed': 'triple glazed',
    }.entries) {
      if (_isChecked(answers[entry.key])) glazingTypes.add(entry.value);
    }
    _addOther(frameMaterials, answers, 'cb_other_948', 'et_other_438');

    if (frameMaterials.isNotEmpty || glazingTypes.isNotEmpty) {
      final frames = {'{FRAMES}': _toWords(frameMaterials)};
      final glazing = {'{GLAZING}': _toWords(glazingTypes)};
      final lead = frameMaterials.isNotEmpty && glazingTypes.isNotEmpty
          ? _k('VB.val_external_joinery.LEGACY_FRAME_GLAZING', {...frames, ...glazing})
          : frameMaterials.isNotEmpty
              ? _k('VB.val_external_joinery.LEGACY_FRAME', frames)
              : _k('VB.val_external_joinery.LEGACY_GLAZING', glazing);
      _put(
          phrases,
          joinSentences([
            lead,
            _k('VB.val_external_joinery.LEGACY_INSPECTED'),
          ]));
    }
    _addConditionNotes(
        phrases, answers, 'actv_condition_ext_joinery', 'et_notes_ext_joinery',
        component: 'windows and external joinery');
    _addRemarks(phrases, answers, 'et_general_remarks_ext_joinery');
    return phrases;
  }

  List<String> _dampMeter(Map<String, String> answers) {
    final phrases = <String>[];
    final meter = _val(answers, 'actv_damp_meter');
    if (meter.isNotEmpty) {
      if (meter == 'Damp Found') {
        _put(
            phrases,
            joinSentences([
              _k('VB.val_damp_meter.LEGACY_FOUND_METER'),
              _k('VB.val_damp_meter.LEGACY_FOUND_ELEVATED'),
            ]));
        final loc = _val(answers, 'et_damp_found');
        if (loc.isNotEmpty) {
          _put(
              phrases,
              joinSentences([
                _k('VB.val_damp_meter.LEGACY_FOUND_LOCATION', {'{LOCATION}': loc}),
                _k('VB.val_damp_meter.LEGACY_FOUND_SPECIALIST'),
              ]));
        }
      } else if (meter.toLowerCase() == 'no damp') {
        _put(
            phrases,
            joinSentences([
              _k('VB.val_damp_meter.LEGACY_NO_DAMP_METER'),
              _k('VB.val_damp_meter.LEGACY_NO_DAMP_RESULT'),
            ]));
      } else {
        _put(phrases,
            _k('VB.val_damp_meter.LEGACY_OTHER', {'{READING}': _say(answers, 'actv_damp_meter').toLowerCase()}));
      }
    }
    _addConditionNotes(phrases, answers, 'actv_condition_damp', 'et_notes_damp',
        component: 'dampness');
    _addRemarks(phrases, answers, 'et_general_remarks_damp');
    return phrases;
  }

  List<String> _timberDefects(Map<String, String> answers) {
    final phrases = <String>[];
    final items = _checkedLabels(answers, [
      'cb_dry_rot',
      'cb_wet_rot',
      'cb_beetle_infestation',
    ], {
      'cb_dry_rot': 'dry rot',
      'cb_wet_rot': 'wet rot',
      'cb_beetle_infestation': 'beetle infestation',
    });
    _addOther(items, answers, 'cb_other_375', 'et_other_835');
    if (items.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_timber_defects.EVIDENCE', {'{LIST}': _toWords(items)}),
            _k('VB.val_timber_defects.SERIOUS'),
            _k('VB.val_timber_defects.SPECIALIST'),
          ]));
    }
    _addConditionNotes(
        phrases, answers, 'actv_condition_timber', 'et_notes_timber',
        component: 'timber');
    _addRemarks(phrases, answers, 'et_general_remarks_timber');
    return phrases;
  }

  List<String> _electricMaterial(Map<String, String> answers) {
    final phrases = <String>[];

    // Material section
    final material = _checkedLabels(answers, [
      'cb_rubber_cable',
      'cb_upvc_el',
      'cb_mixed_el',
    ], {
      'cb_rubber_cable': 'rubber sheathed cable',
      'cb_upvc_el': 'modern PVC sheathed cable',
      'cb_mixed_el': 'a mixture of old and new wiring',
    });
    _addOther(material, answers, 'cb_other_194', 'et_other_423');
    if (material.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_electric_material.WIRING', {'{LIST}': _toWords(material)}),
            _k('VB.val_electric_material.WIRING_LIMITED'),
          ]));
    }
    _addConditionNotes(
        phrases, answers, 'actv_condition_electric', 'et_notes_electric',
        component: 'electrical installation');
    _addRemarks(phrases, answers, 'et_general_remarks_electric');

    // Age section
    final age = _checkedLabels(answers, [
      'cb_modern',
      'cb_old',
      'cb_later_alterations',
      'cb_diy',
    ], {
      'cb_modern': 'modern',
      'cb_old': 'dated',
      'cb_later_alterations': 'with later alterations',
      'cb_diy': 'with evidence of DIY work',
    });
    _addOther(age, answers, 'cb_other_550', 'et_other_199');
    if (age.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_electric_material.AGE', {'{LIST}': _toWords(age)}),
            _k('VB.val_electric_material.AGE_EICR'),
          ]));
    }
    _addConditionNotes(phrases, answers, 'actv_age_condition', 'et_age_notes',
        component: 'electrical system age');
    _addRemarks(phrases, answers, 'et_generals_remarks_electric_age');

    return phrases;
  }

  List<String> _gasSupply(Map<String, String> answers) {
    final phrases = <String>[];
    final supply = _val(answers, 'actv_gas_supply');
    if (supply.isNotEmpty) {
      if (supply.toLowerCase() == 'mains') {
        _put(
            phrases,
            joinSentences([
              _k('VB.val_gas.MAINS'),
              _k('VB.val_gas.MAINS_NOT_TESTED'),
              _k('VB.val_gas.MAINS_CERTIFICATE'),
            ]));
      } else if (supply.toLowerCase() == 'none') {
        _put(phrases, _k('VB.val_gas.NONE'));
      } else {
        _put(
            phrases,
            joinSentences([
              _k('VB.val_gas.OTHER', {'{SUPPLY}': _say(answers, 'actv_gas_supply').toLowerCase()}),
              _k('VB.val_gas.OTHER_CERTIFICATE'),
            ]));
      }
    }
    _addConditionNotes(phrases, answers, 'actv_condition_gas', 'et_notes_gas',
        component: 'gas installation');
    _addRemarks(phrases, answers, 'et_general_remarks_gas');
    return phrases;
  }

  List<String> _waterSupply(Map<String, String> answers) {
    final phrases = <String>[];
    final supply = _val(answers, 'actv_water_supply');
    if (supply.isNotEmpty) {
      if (supply.toLowerCase() == 'mains') {
        _put(
            phrases,
            joinSentences([
              _k('VB.val_water.MAINS'),
              _k('VB.val_water.MAINS_NOT_TESTED'),
            ]));
      } else if (supply.toLowerCase() == 'private') {
        _put(
            phrases,
            joinSentences([
              _k('VB.val_water.PRIVATE'),
              _k('VB.val_water.PRIVATE_LEGAL'),
            ]));
      } else {
        _put(
            phrases,
            joinSentences([
              _k('VB.val_water.OTHER', {'{SUPPLY}': _say(answers, 'actv_water_supply').toLowerCase()}),
              _k('VB.val_water.OTHER_LEGAL'),
            ]));
      }
    }
    _addConditionNotes(
        phrases, answers, 'actv_condition_water', 'et_notes_water',
        component: 'water supply');
    _addRemarks(phrases, answers, 'et_general_remarks_water');
    return phrases;
  }

  List<String> _hotWaterCH(Map<String, String> answers) {
    final phrases = <String>[];
    final fuelSources = <String>[];
    final heatingTypes = <String>[];
    final coverageTypes = <String>[];

    for (final e in {
      'cb_lpg': 'LPG',
      'cb_gas_hw': 'gas',
      'cb_electric_hw': 'electric',
      'cb_solid_hw': 'solid fuel',
      'cb_oil': 'oil',
    }.entries) {
      if (_isChecked(answers[e.key])) fuelSources.add(e.value);
    }
    for (final e in {
      'cb_radiators': 'radiators',
      'cb_warm_air': 'warm air',
      'cb_storage': 'storage heaters',
    }.entries) {
      if (_isChecked(answers[e.key])) heatingTypes.add(e.value);
    }
    for (final e in {
      'cb_full': 'full',
      'cb_part': 'partial',
      'cb_none_hw': 'none',
    }.entries) {
      if (_isChecked(answers[e.key])) coverageTypes.add(e.value);
    }
    _addOther(fuelSources, answers, 'cb_other_657', 'et_other_301');

    if (fuelSources.isNotEmpty) {
      _put(phrases, _k('VB.val_hot_water_central_heating.FUEL', {'{LIST}': _toWords(fuelSources)}));
    }
    if (heatingTypes.isNotEmpty) {
      _put(phrases, _k('VB.val_hot_water_central_heating.HEAT', {'{LIST}': _toWords(heatingTypes)}));
    }
    if (coverageTypes.isNotEmpty) {
      final coverage = coverageTypes.first;
      if (coverage == 'none') {
        _put(phrases, _k('VB.val_hot_water_central_heating.NO_HEATING'));
      } else {
        _put(phrases, _k('VB.val_hot_water_central_heating.COVERAGE', {'{COVERAGE}': coverage}));
      }
    }
    if (phrases.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_hot_water_central_heating.NOT_TESTED'),
            _k('VB.val_hot_water_central_heating.SERVICE_RECORD'),
            _k('VB.val_hot_water_central_heating.SERVICED_ANNUALLY'),
          ]));
    }
    _addConditionNotes(
        phrases, answers, 'actv_condition_hw_ch', 'et_notes_hw_ch',
        component: 'heating system');
    _addRemarks(phrases, answers, 'et_general_remarks_hw_ch');
    return phrases;
  }

  List<String> _smokeDetectors(Map<String, String> answers) {
    final phrases = <String>[];
    if (_isChecked(answers['cb_mains_powered'])) {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_smoke_detectors.MAINS_NOTED'),
            _k('VB.val_smoke_detectors.MAINS_TESTING'),
            _k('VB.val_smoke_detectors.MAINS_CO'),
          ]));
    } else {
      _put(
          phrases,
          joinSentences([
            _k('VB.val_smoke_detectors.NOT_CONFIRMED'),
            _k('VB.val_smoke_detectors.NOT_CONFIRMED_RECOMMEND'),
          ]));
    }
    _addRemarks(phrases, answers, 'et_general_remarks_smoke');
    return phrases;
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  CONDITION & RESTRICTIONS
  // ═══════════════════════════════════════════════════════════════════════

  List<String> _overallCondition(Map<String, String> answers) {
    final phrases = <String>[];
    final condition = _val(answers, 'actv_overall_condition');
    if (condition.isNotEmpty) {
      _put(
          phrases,
          _k('VB.overall_condition.OVERALL_CONDITION', {
            '{CONDITION}': _conditionPhrase(condition, component: 'overall condition of the property'),
          }, const {'{CONDITION}'}));
    }
    final restrictions = _val(answers, 'et_restrictions');
    if (restrictions.isNotEmpty) {
      _put(phrases, _k('VB.overall_condition.RESTRICTIONS', {'{RESTRICTIONS}': restrictions}));
    }
    return phrases;
  }

  // ═══════════════════════════════════════════════════════════════════════
  //  VALUATION & COMPLETION
  // ═══════════════════════════════════════════════════════════════════════

  /// "£517,000 (Five Hundred and Seventeen Thousand Pounds)": figures and words, no pence.
  String _wholePounds(String amount) =>
      formatPriceBracketed(amount).replaceFirst('.00 [', ' [').replaceAll('[', '(').replaceAll(']', ')');

  static final _tensAndUnits = RegExp(r'\b(Twenty|Thirty|Forty|Fifty|Sixty|Seventy|Eighty|Ninety) (One|Two|Three|Four|Five|Six|Seven|Eight|Nine)\b');

  /// "Thirty Five" becomes "Thirty-Five": the client writes the words of the valuation with hyphens (answer 6, 5 Dec 2026).
  String _hyphenated(String words) => words.replaceAllMapped(_tensAndUnits, (m) => '${m[1]}-${m[2]}');

  List<String> _valuation(Map<String, String> answers) {
    final phrases = <String>[];

    final purchasePrice = _val(answers, 'et_purchase_price');
    if (purchasePrice.isNotEmpty) {
      // Client sentence (13 Nov 2026, replaced 5 Dec 2026): amount in figures and words, whole pounds only (client, 3 Dec 2026).
      _put(phrases, _k('VB.valuation.PURCHASE_PRICE', {'{AMOUNT}': _hyphenated(_wholePounds(purchasePrice))}));
    }
    final estimatedValue = _val(answers, 'et_estimated_value');
    if (estimatedValue.isNotEmpty) {
      _put(phrases, _k('VB.valuation.ESTIMATED_VALUE', {'{AMOUNT}': _formatMoney(estimatedValue)}));
    }

    if (_isChecked(answers['cb_open_market_value'])) {
      _put(
          phrases,
          joinSentences([
            _k('VB.valuation.OPEN_MARKET_VALUE'),
            _k('VB.valuation.OPEN_MARKET_VALUE_PURPOSE'),
          ]));
    }

    final share = _val(answers, 'et_value_of_share');
    if (share.isNotEmpty) {
      _put(phrases, _k('VB.valuation.SHARE_VALUE', {'{AMOUNT}': _formatMoney(share)}));
    }

    final pct = _val(answers, 'et_share');
    if (pct.isNotEmpty) {
      _put(phrases, _k('VB.valuation.SHARE_PERCENT', {'{PERCENT}': pct}));
    }

    final afterWorks = _val(answers, 'et_after_works_value');
    if (afterWorks.isNotEmpty) {
      _put(phrases, _k('VB.valuation.AFTER_WORKS', {'{AMOUNT}': _formatMoney(afterWorks)}));
    }

    final retention = _val(answers, 'et_retention');
    if (retention.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.valuation.RETENTION', {'{AMOUNT}': _formatMoney(retention)}),
            _k('VB.valuation.RETENTION_RELEASE'),
          ]));
    }

    if (_isChecked(answers['cb_suitable_security'])) {
      _put(phrases, _k('VB.valuation.SUITABLE_SECURITY'));
    }

    final reinstatement = _val(answers, 'et_reinstatement_value');
    if (reinstatement.isNotEmpty) {
      _put(
          phrases,
          joinSentences([
            _k('VB.valuation.REINSTATEMENT_COST', {'{AMOUNT}': _wholePounds(reinstatement)}),
            _k('VB.valuation.REINSTATEMENT_DEFINITION'),
            _k('VB.valuation.REINSTATEMENT_DIFFERS'),
          ]));
    }
    if (_isChecked(answers['cb_higher_reinstatement'])) {
      _put(phrases, _k('VB.valuation.HIGHER_REINSTATEMENT'));
    }

    return phrases;
  }

  List<String> _generalRemarks(Map<String, String> answers) {
    final phrases = <String>[];

    // One text box, "Inspection notes" (client, 29 Nov 2026); the earlier client, agent and special-instruction boxes are gone.
    final remarks = _val(answers, 'et_general_remarks');
    if (remarks.isNotEmpty) phrases.add(_capitalizeFirst(remarks));

    return phrases;
  }
}
