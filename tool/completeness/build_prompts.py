"""Builds the Inspection considerations bank (assets/property_inspection/completeness_prompts.json) from the client's guide
"FBS_Level_2_3_Inspection_Completeness_Guide.docx" (client file, 15 Dec 2026). From the repo root:
  python -I tool/completeness/build_prompts.py "C:/Users/DELL/Downloads/FBS_Level_2_3_Inspection_Completeness_Guide.docx"
Her words are only split, never rewritten: one reminder per item of "Level 2 prompts" (items are separated by ";"), per item of
"Level 3 prompts / additional depth" and per sentence of "Completeness / limitation check"; the first letter is capitalised.
A Level 3 entry replaces the Level 2 one for that key (see CompletenessPrompts), so it holds the Level 2 reminders too: the guide
says Level 3 adds to Level 2.
The guide says to map its sections to the live template: MAPPING below is that map (our choice, listed in
docs/completeness-prompts-mapping.md for the client to correct).
"""
import json
import re
import sys

from docx import Document

OUT = 'assets/property_inspection/completeness_prompts.json'
DOC = 'docs/completeness-prompts-mapping.md'

# guide section -> ids of tree groups or screens that carry its reminders (a group stands for every screen under it)
MAPPING = {
    'A': ['group_construction_2'],
    'B': ['group_ground_3'],
    'C': ['activity_outside_property_limitation', 'activity_inside_property_limitation', 'activity_grounds_limitations'],
    'D1': ['group_e1_chimney_5'],
    'D2': ['group_e2_roof_covering_9'],
    'D3': ['group_e3_rain_water_goods_13'],
    'D4': ['group_e4_main_walls_15'],
    'D5': ['group_e5_windows_20'],
    'D6': ['group_e6_outside_doors_23'],
    'D7': ['group_e7_conservatory_and_porches_26'],
    'D8': ['group_e8_other_joinery_and_finishes_31'],
    'E1': ['group_f1_roof_structure_57'],
    'E2': ['group_f2_ceilings_60'],
    'E3': ['group_f3_walls_and_partitions_63'],
    'E4': ['group_f4_floors_66'],
    'E5': ['group_f5_fireplaces_and_chimneys_69'],
    'E6': ['group_f6_built_in_fittings_72'],
    'E7': ['group_f7_woodwork_74'],
    'E8': ['group_f8_bathroom_fittings_77'],
    'F': ['activity_risks_risk_to_building_'],
    'G1': ['group_g1_electricity_85'],
    'G2': ['group_g2_gas_and_oil_88'],
    'G3': ['group_g3_water_91'],
    'G4': ['group_g4_heating_92'],
    'G5': ['group_g5_water_heating_93'],
    'G6': ['group_g6_drainage_96'],
    'H': ['group_h2_other_52'],
    'I': ['group_h1_garage_50', 'group_large_outbuilding_54'],
    'J': ['activity_in_side_property_other_communal_area', 'activity_outside_property_other_communal_area', 'group_g7_common_services_98'],
}


def cap(s):
    s = s.strip().rstrip('.').strip()
    return s[:1].upper() + s[1:] if s else s


def sentences(text):
    return [p.strip() for p in re.split(r'(?<=[.!?])\s+(?=[A-Z])', text.strip()) if p.strip()]


def items(text):
    # items are separated by ";"; an item that holds two sentences is two reminders
    return [cap(sent) for part in re.split(r';\s*', text.strip()) for sent in sentences(part) if cap(sent)]


def read_guide(path):
    sections = {}
    cur = None
    for p in Document(path).paragraphs:
        t = p.text.strip()
        if not t:
            continue
        m = re.match(r'^([A-J]\d?)\.\s+(.*)$', t)
        if m and p.style.name.startswith('Heading'):
            cur = m.group(1)
            sections[cur] = {'title': m.group(2), 'l2': '', 'l3': '', 'limit': ''}
            continue
        if cur is None:
            continue
        for prefix, key in (('Level 2 prompts:', 'l2'), ('Level 3 prompts / additional depth:', 'l3'), ('Completeness / limitation check:', 'limit')):
            if t.startswith(prefix):
                sections[cur][key] = t[len(prefix):].strip()
    return sections


def main(path):
    sections = read_guide(path)
    missing = [k for k in MAPPING if k not in sections or not sections[k]['l2'] or not sections[k]['l3'] or not sections[k]['limit']]
    if missing:
        raise SystemExit(f'guide sections not found or incomplete: {missing}')
    extra = [k for k in sections if k not in MAPPING]
    bank = {}
    for key, ids in MAPPING.items():
        s = sections[key]
        l2 = items(s['l2']) + sentences(s['limit'])
        l3 = items(s['l2']) + items(s['l3']) + sentences(s['limit'])
        for i in ids:
            bank[f'{i}@LEVEL_2'] = '\n'.join(l2)
            bank[f'{i}@LEVEL_3'] = '\n'.join(l3)
    with open(OUT, 'w', encoding='utf8', newline='\n') as f:
        json.dump(bank, f, ensure_ascii=False, indent=2)
        f.write('\n')
    lines = ['# Inspection considerations: guide section to screens', '',
             'Built by `tool/completeness/build_prompts.py` from the client guide (15 Dec 2026). The guide asks to map its sections to the live template; this is that map. '
             'A group id stands for every screen under it. Please correct any row.', '',
             '| Guide section | Shown on (tree id) | Level 2 reminders | Level 3 reminders |', '|---|---|---|---|']
    for key, ids in MAPPING.items():
        a = len(items(sections[key]['l2']) + sentences(sections[key]['limit']))
        b = len(items(sections[key]['l2']) + items(sections[key]['l3']) + sentences(sections[key]['limit']))
        lines.append(f"| {key}. {sections[key]['title']} | {', '.join(ids)} | {a} | {b} |")
    lines += ['', f'Guide sections not shown on any screen: {extra or "none"}. Section 4 (cross-element prompts), 5 (limitation record) and 6 (Level 3 reporting depth) of the guide are not per-element and are not in the bank.', '']
    with open(DOC, 'w', encoding='utf8', newline='\n') as f:
        f.write('\n'.join(lines))
    print(len(bank), 'keys;', 'not mapped:', extra)


if __name__ == '__main__':
    main(sys.argv[1])
