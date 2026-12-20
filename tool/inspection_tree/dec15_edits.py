"""Client file "Surveyscriber Edit 15 Dec.docx" (Level 2 list, under "App"): tree edits of the Inspection form. Idempotent;
from the repo root:  python tool/inspection_tree/dec15_edits.py
  Extractor fan   Bathroom: the dropdown gets "No Fan Installed" and a Condensation dropdown (No condensation noted /
                  Condensation noted); Kitchen: the same on Built In Fittings (the Kitchen extractor dropdown is actv_extractor).
  Drainage        "Inspection chamber not found" before Not inspected; "S/V not inspected" before the Soil and vent pipe details.
  Walls and Partitions  Condensation: "No condensation found".
  Fireplaces      Blocked Fireplace, Removed CB and Boiler Flue go back under the Fireplaces group (they sat under Repairs).
The sentences are rules in inspection_verbatim_spec.dart with bank keys in phrase_texts.json (the client's own wording).
"""
import json
import sys

sys.path.insert(0, 'tool/inspection_tree')
from treeedit import Tree  # noqa: E402

TREE = 'assets/property_inspection/inspection_tree.json'
BATH_FAN = 'activity_in_side_property_bathroom_fittings_extractor_fan'
FITTINGS = 'activity_in_side_property_built_in_fittings'
DRAINAGE = 'activity_services_drainage'
WAP_CONDENSATION = 'activity_in_side_property_wap_repair_condensation'
FIREPLACES_GROUP = 'group_fire_places_70'
FIREPLACE_SCREENS = [
    'activity_in_side_property_fire_places_repair_blocked_fireplace',
    'activity_in_side_property_fire_places_repair_removed_cb',
    'activity_in_side_property_fire_places_repair_boiler_flue',
]
NO_FAN = 'No Fan Installed'
CONDENSATION = ['No condensation noted', 'Condensation noted']


def edit_screen(t, screen, change):
    obj = t.get(screen)
    change(obj['fields'])
    t.replace(screen, obj)


def ids(fields):
    return [f['id'] for f in fields]


def add_option(fields, fid, option):
    f = next(x for x in fields if x['id'] == fid)
    if option not in f['options']:
        f['options'].append(option)


def insert(fields, new, before=None, after=None):
    if new['id'] in ids(fields):
        return
    at = ids(fields).index(before) if before else ids(fields).index(after) + 1
    fields.insert(at, new)


def condensation_dropdown(fid):
    return {'id': fid, 'label': 'Condensation', 'type': 'dropdown', 'options': list(CONDENSATION)}


def bathroom(fields):
    add_option(fields, 'actv_status', NO_FAN)
    if 'actv_fan_condensation' not in ids(fields):
        fields.append(condensation_dropdown('actv_fan_condensation'))


def kitchen(fields):
    add_option(fields, 'actv_extractor', NO_FAN)
    insert(fields, condensation_dropdown('actv_kitchen_condensation'), after='actv_extractor')


def drainage(fields):
    insert(fields, {'id': 'cb_dr_chamber_not_found', 'label': 'Inspection chamber not found', 'type': 'checkbox'}, before='cb_dr_not_inspected')
    insert(fields, {'id': 'cb_dr_svp_not_inspected', 'label': 'S/V not inspected', 'type': 'checkbox'}, before='cb_dr_svp')


def condensation(fields):
    insert(fields, {'id': 'cb_f3c_no_condensation', 'label': 'No condensation found', 'type': 'checkbox'}, before=fields[0]['id'])


def main():
    t = Tree(TREE)
    edit_screen(t, BATH_FAN, bathroom)
    edit_screen(t, FITTINGS, kitchen)
    edit_screen(t, DRAINAGE, drainage)
    edit_screen(t, WAP_CONDENSATION, condensation)
    for screen in FIREPLACE_SCREENS:
        if t.get(screen)['parentId'] != FIREPLACES_GROUP:
            t.set(screen, 'parentId', FIREPLACES_GROUP)
    t.save()
    tree = json.loads(t.raw)
    print('saved;', sum(1 for _ in json.dumps(tree)), 'chars')


if __name__ == '__main__':
    main()
