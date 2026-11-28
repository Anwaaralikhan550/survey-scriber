import re
F = 'E:/survey-scriber/lib/features/property_valuation/domain/valuation_phrase_engine.dart'
s = open(F, encoding='utf8', newline='').read()
crlf = '\r\n' in s
if crlf:
    s = s.replace('\r\n', '\n')


def replace_between(s, start_marker, end_marker, new):
    a = s.index(start_marker)
    b = s.index(end_marker, a)
    return s[:a] + new + s[b:]


def sub(s, old, new):
    assert s.count(old) == 1, old[:60]
    return s.replace(old, new)


s = sub(s, "        return const ['Floor plan scanned during the valuation inspection.'];",
        "        return [?_k('VB.scan_floor_plan.SCANNED')];")

new_services = r'''  List<String> _dampMeter(Map<String, String> answers) {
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

'''
s = replace_between(s, '  List<String> _dampMeter(', '  // ═══════════════════════════════════════════════════════════════════════\n  //  CONDITION & RESTRICTIONS', new_services)

new_oc = r'''  List<String> _overallCondition(Map<String, String> answers) {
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

'''
s = replace_between(s, '  List<String> _overallCondition(', '  // ═══════════════════════════════════════════════════════════════════════\n  //  VALUATION & COMPLETION', new_oc)

new_val = r'''  List<String> _valuation(Map<String, String> answers) {
    final phrases = <String>[];

    final purchasePrice = _val(answers, 'et_purchase_price');
    if (purchasePrice.isNotEmpty) {
      // Client sentence (13 Nov 2026): amount in figures and words.
      final amount = formatPriceBracketed(purchasePrice).replaceAll('[', '(').replaceAll(']', ')');
      _put(phrases, _k('VB.valuation.PURCHASE_PRICE', {'{AMOUNT}': amount}));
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
      // "£517,000 (Five Hundred and Seventeen Thousand Pounds)": figures and words, no pence.
      final amount = formatPriceBracketed(reinstatement)
          .replaceFirst('.00 [', ' [')
          .replaceAll('[', '(')
          .replaceAll(']', ')');
      _put(
          phrases,
          joinSentences([
            _k('VB.valuation.REINSTATEMENT_DEFINITION'),
            _k('VB.valuation.REINSTATEMENT_DIFFERS'),
            _k('VB.valuation.REINSTATEMENT_ESTIMATE', {'{AMOUNT}': amount}),
          ]));
    }
    if (_isChecked(answers['cb_higher_reinstatement'])) {
      _put(phrases, _k('VB.valuation.HIGHER_REINSTATEMENT'));
    }

    return phrases;
  }

'''
s = replace_between(s, '  List<String> _valuation(', '  List<String> _generalRemarks(', new_val)
if crlf:
    s = s.replace('\n', '\r\n')
open(F, 'w', encoding='utf8', newline='').write(s)
print('ok crlf', crlf)
