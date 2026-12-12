"""Client file "Surveyscriber Edit 11 Dec.docx" (11 Dec 2026): the Risks section in her revised wording (tool/inspection_tree/client_risks_2026-12-11.json,
the second Risks block of her file, paragraph by paragraph).

What this does (idempotent; from the repo root:  python tool/inspection_tree/dec11_risks.py):
  tree   J1: her statements that the form had no tick for (No movement ... Trees close to the building); a native J2 screen (Contamination,
         Flooding); J3: Confirm external wall cladding; J4: Noisy location other.
  bank   the new sentences (ADD) and her wording for the existing ones (SET), written to the built-in bank and to
         tool/inspection_tree/dec11_risks_bank.json (the release merge of the live bank reads it).
  rules  the verbatim rules of the new ticks, inserted into inspection_verbatim_spec.dart.
"""
import json
import re
import sys

sys.path.insert(0, 'tool/inspection_tree')
from treeedit import Tree  # noqa: E402
import dec11_bank  # noqa: E402
from dec11_edits import _nth_in, add_chain  # noqa: E402

TREE = 'assets/property_inspection/inspection_tree.json'
SPEC = 'lib/features/property_inspection/domain/inspection_verbatim_spec.dart'
WORDING = json.load(open('tool/inspection_tree/client_risks_2026-12-11.json', encoding='utf8'))
BR = '<br />\r\n<br />\r\n'


def para(i, starts):
    assert WORDING[i].startswith(starts), (i, WORDING[i][:50])
    return WORDING[i]


J1, J2, J3 = 'activity_risks_risk_to_building_', 'activity_risks_risk_to_grounds_', 'activity_risks_risk_to_people_'
J4 = 'activity_risks_other_'
RB, RG, RP, RO = '{RISK_TO_BUILDING}', '{RISK_TO_GROUNDS}', '{RISK_TO_PEOPLE}', '{RISK_TO_OTHER}'

# plain statements: (rule id, screen, tick id, tick label, master, sub, wording index, starts with)
STATEMENTS = [
    ('j1_no_movement', J1, 'cb_j1_no_movement', 'No movement', RB, '{J1_NO_MOVEMENT}', 1, 'No Movement: '),
    ('j1_acceptable_movement', J1, 'cb_j1_acceptable_movement', 'Acceptable movement', RB, '{J1_ACCEPTABLE_MOVEMENT}', 2, 'Acceptable Movement: '),
    ('j1_significant_movement', J1, 'cb_j1_significant_movement', 'Significant movement (investigate)', RB, '{J1_SIGNIFICANT_MOVEMENT}', 3, 'Significant/Investigate: '),
    ('j1_no_subsidence', J1, 'cb_j1_no_subsidence', 'No subsidence noted', RB, '{J1_NO_SUBSIDENCE}', 4, 'Subsidence: '),
    ('j1_subsidence_repair', J1, 'cb_j1_subsidence_repair', 'Subsidence (repair and monitor)', RB, '{J1_SUBSIDENCE_REPAIR}', 5, 'Repair and monitor: '),
    ('j1_subsidence_investigate', J1, 'cb_j1_subsidence_investigate', 'Subsidence (investigate)', RB, '{J1_SUBSIDENCE_INVESTIGATE}', 6, 'Investigate: '),
    ('j1_no_dampness', J1, 'cb_j1_no_dampness', 'No dampness found', RB, '{J1_NO_DAMPNESS}', 7, 'Dampness: '),
    ('j1_damp_repair', J1, 'cb_j1_damp_repair', 'Dampness (repair and monitor)', RB, '{J1_DAMP_REPAIR}', 8, 'Repair and monitor: '),
    ('j1_damp_investigate', J1, 'cb_j1_damp_investigate', 'Dampness (investigate)', RB, '{J1_DAMP_INVESTIGATE}', 9, 'Investigate: '),
    ('j1_no_timber_decay', J1, 'cb_j1_no_timber_decay', 'No timber decay observed', RB, '{J1_NO_TIMBER_DECAY}', 10, 'Timber decay: '),
    ('j1_trees_close', J1, 'cb_j1_trees_close', 'Trees close to the building', RB, '{J1_TREES_CLOSE}', 13, 'Trees: '),
    ('j2_radon', J2, 'cb_j2_contamination_radon', 'Contamination (radon)', RG, '{J2_CONTAMINATION_RADON}', 16, 'Contamination: '),
    ('j2_landfill', J2, 'cb_j2_contamination_landfill', 'Contamination (landfill)', RG, '{J2_CONTAMINATION_LANDFILL}', 17, 'Your legal adviser'),
    ('j2_flooding', J2, 'cb_j2_flooding', 'Flooding', RG, '{J2_FLOODING}', 18, 'Flooding: '),
    ('j3_cladding', J3, 'cb_j3_cladding', 'Confirm external wall cladding', RP, '{J3_CLADDING}', 27, 'Confirm External Wall Cladding: '),
]

# statements with a list of places: (rule id, tick, label, sub, wording index, starts, the places as the client wrote them, token, group id prefix, places)
DECAY_PLACES = [('staircase', 'staircase timber'), ('roof', 'roof timber'), ('garage', 'garage'), ('basement', 'floor joists in the basement')]
WOODWORM_PLACES = [('staircase', 'staircase timber'), ('roof', 'roof timber'), ('flooring', 'flooring'), ('garage', 'garage'), ('basement', 'floor joists in the basement')]
PLACED = [
    ('j1_decay_investigate', 'cb_j1_decay_investigate', 'Timber decay (investigate)', '{J1_DECAY_INVESTIGATE}', 11, 'Investigate: ',
     'staircase timber/roof timber/garage/floor joists in the basement/other', '{J1_DECAY_PLACES}', 'j1_decay', 'Decay to', DECAY_PLACES),
    ('j1_infestation', 'cb_j1_infestation', 'Infestation (woodworm)', '{J1_INFESTATION}', 12, 'Infestation: ',
     'staircase timber/roof timber/flooring/garage/floor joists in the basement/other', '{J1_INFESTATION_PLACES}', 'j1_woodworm', 'Woodworm to', WOODWORM_PLACES),
]

# her wording for sentences the bank already has: (key, wording index or text)
SET_TEXT = {
    f'{RP}::{{J3_DAMAGED_STAIRS}}': para(23, 'Damaged Stairs: '),
    f'{RP}::{{J3_ELECTRICAL_SAFETY}}': para(24, 'Electrical Safety: '),
    f'{RP}::{{PEOPLE_ELECTRICAL_SAFETY}}': para(24, 'Electrical Safety: '),
    f'{RP}::{{J3_GAS_SAFETY}}': para(25, 'Gas Safety: '),
    f'{RP}::{{PEOPLE_GAS_SAFETY}}': para(25, 'Gas Safety: '),
    f'{RP}::{{J3_MOULD_GROWTH}}': para(26, 'Mould Growth: '),
    f'{RP}::{{J3_ASBESTOS}}': BR.join(WORDING[28:33]),
    f'{RP}::{{J3_GENERAL_ADVICE}}': BR.join(WORDING[33:35]),
    f'{RP}::{{PEOPLE_TRIP_HAZARDS}}': para(22, 'Trip Hazards: '),
    f'{RP}::{{J3_TRIP_HAZARDS}}': para(22, 'Trip Hazards: ').replace(
        'including uneven paving, damaged steps, raised thresholds, uneven floor surfaces, loose floor coverings, damaged decking, other.',
        'including {J3_TRIP_LIST}.'),
    f'{RO}::{{X_NO_OTHER_RISKS}}': para(36, 'No further comments: '),
    f'{RO}::{{J4_AIRPORT}}': para(37, 'Airport/Flight Path: '),
    f'{RO}::{{J4_FURTHER_INVESTIGATIONS}}': BR.join(WORDING[39:41]),
    f'{RG}::{{GROUNDS_RETAINING_WALLS}}': para(19, 'Retaining Walls: '),
    f'{RG}::{{GROUNDS_SLOPING_GROUND}}': para(20, 'Sloping Ground: ').replace('gently, moderately, steeply sloping', '{J2_SLOPE} sloping'),
    f'{RG}::{{GROUNDS_INFLUENCING_TREES}}': para(14, 'Influencing trees: ').replace('small, medium or large trees', '{J2_TREE_SIZE} trees'),
}
NOISY = para(38, 'Noisy Location: ')  # "...close to a train station/train line/motorway/other, and associated operations may affect ..."
for sub, place in (('{J4_TRAIN_STATION}', 'a train station'), ('{J4_RAILWAY_LINE}', 'a train line'), ('{J4_MOTORWAY}', 'a motorway')):
    SET_TEXT[f'{RO}::{sub}'] = NOISY.replace('a train station/train line/motorway/other', place)
NOISY_OTHER = NOISY.replace('a train station/train line/motorway/other', '{J4_NOISY_OTHER}')


def bank_changes():
    add, set_ = {}, dict(SET_TEXT)
    for _, _, _, _, master, sub, i, starts in STATEMENTS:
        add[f'{master}::{sub}'] = para(i, starts)
    for _, _, _, sub, i, starts, listed, token, _, _, _ in PLACED:
        text = para(i, starts)
        assert listed in text, (i, listed)
        add[f'{RB}::{sub}'] = text.replace(listed, token)
    add[f'{RO}::{{J4_NOISY_LOCATION_OTHER}}'] = NOISY_OTHER
    return add, set_


def field(fid, label, type_='checkbox', **extra):
    return {'id': fid, 'label': label, 'type': type_, **extra}


def tree_edit():
    t = Tree(TREE)
    # J1: the statements, then the two with places
    j1 = [field(tick, label) for _, screen, tick, label, *_ in STATEMENTS if screen == J1]
    after = 'cb_j1_trees'
    chain = []
    for f in j1:
        chain.append(f)
    for _, tick, label, _, _, _, _, token, prefix, group, places in PLACED:
        chain.append(field(tick, label))
        chain.append(field(f'label_{prefix}_places', group, 'label'))
        for key, words in places:
            chain.append(field(f'{prefix}_{key}', words))
        chain.append(field(f'{prefix}_other', 'Other'))
        chain.append(field(f'{prefix}_other_text', 'Other', 'text', conditionalOn=f'{prefix}_other', conditionalMode='show'))
    add_chain(t, J1, after, chain)

    # J2: a native screen between J1 and J3 (the derived lines of the other screens follow its own ticks)
    try:
        t.span(J2)
    except KeyError:
        a, b = t.span(J3)
        ind = t._indent_of(a)
        node = {'id': J2, 'type': 'screen', 'order': 3, 'title': 'J2 Risk To Grounds', 'fields': [
            field(tick, label) for _, screen, tick, label, *_ in STATEMENTS if screen == J2
        ]}
        t.raw = t.raw[:a] + t.render(node, ind) + ',' + t.nl + ind + t.raw[a:]
        t.set(J3, 'order', 4)
        t.set(J4, 'order', 5)
    add_chain(t, J3, 'cb_j3_general', [field(tick, label) for _, screen, tick, label, *_ in STATEMENTS if screen == J3])
    add_chain(t, J4, 'cb_motorway', [field('cb_j4_noisy_other', 'Noisy location: other'),
                                     field('cb_j4_noisy_other_text', 'Other noisy location', 'text', conditionalOn='cb_j4_noisy_other', conditionalMode='show')])
    t.save()


def rule_text(rule_id, screen, master, sub, tokens, when_field, pdf=None):
    toks = ''.join(tokens)
    token_block = f'    [\n{toks}    ],\n' if tokens else '    [\n    ],\n'
    pdf_line = f"    pdf:\n        '{pdf}',\n" if pdf else ''
    return (f"  VerbatimRule(\n    '{rule_id}',\n    '{screen}',\n    '{master}',\n    '{sub}',\n{token_block}{pdf_line}"
            f"    whenField: '{when_field}',\n    whenValue: 'true',\n  ),\n")


def place_token(token, prefix, places, pdf_options):
    opts = ''.join(f"          '{prefix}_{k}': '{words}',\n" for k, words in places)
    return (f"      VerbatimToken(\n        '{token}',\n        options: {{\n{opts}        }},\n"
            f"        otherCheckbox: '{prefix}_other',\n        otherText: '{prefix}_other_text',\n"
            f"        pdfOptions: [{', '.join(repr(w) for _, w in places)}],\n      ),\n")


def spec_edit():
    s = open(SPEC, encoding='utf8', newline='').read()
    nl = '\r\n' if '\r\n' in s else '\n'
    s = s.replace('\r\n', '\n')
    out = ''
    for rid, screen, tick, _, master, sub, _, _ in STATEMENTS:
        if f"\n    '{rid}',\n" not in s:
            out += rule_text(rid, screen, master, sub, [], tick)
    for rid, tick, _, sub, _, _, _, token, prefix, _, places in PLACED:
        if f"\n    '{rid}',\n" not in s:
            out += rule_text(rid, J1, RB, sub, [place_token(token, prefix, places, None)], tick)
    if "\n    'j4_noisy_other',\n" not in s:
        text_token = "      VerbatimToken(\n        '{J4_NOISY_OTHER}',\n        text: 'cb_j4_noisy_other_text',\n      ),\n"
        out += rule_text('j4_noisy_other', J4, RO, '{J4_NOISY_LOCATION_OTHER}', [text_token], 'cb_j4_noisy_other')
    if out:
        marker = "\n];\n"
        # the rules of the list end at the first "];" after kVerbatimRules starts
        start = s.index('const List<VerbatimRule> kVerbatimRules')
        end = s.index(marker, start)
        s = s[:end + 1] + out + s[end + 1:]
    open(SPEC, 'w', encoding='utf8', newline='').write(s.replace('\n', nl))


def bank_edit():
    add, set_ = bank_changes()
    json.dump({'add': add, 'set': set_}, open('tool/inspection_tree/dec11_risks_bank.json', 'w', encoding='utf8'), ensure_ascii=False, indent=1)
    dec11_bank.ADD.update(add)
    dec11_bank.SET.update(set_)
    dec11_bank.main()


if __name__ == '__main__':
    tree_edit()
    bank_edit()
    spec_edit()
    print('risks done')
