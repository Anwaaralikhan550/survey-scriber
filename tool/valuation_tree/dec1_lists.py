"""Client answers of 1 Dec 2026 (Survey Scriber Edit Dec 1 2026.docx): the form lists the client typed.
Weather: dry / wet / overcast / cloudy / windy / snowing / other. Main Walls: solid masonry, cavity, steel frame, concrete,
precast concrete panels join the wall types (on the Other screen). Heating: one boiler sentence whose list holds the heat
pumps and forced air, location list gains "garden"; the separate heat pump / forced air location groups are taken out.
Idempotent. From the repo root:  python tool/valuation_tree/dec1_lists.py
"""
import json
import sys

sys.path.insert(0, 'tool/inspection_tree')
from treeedit import Tree  # noqa: E402

VAL = 'assets/property_valuation/valuation_tree.json'
WALLS_OTHER = 'activity_outside_property_main_walls_about_wall__other'
HEATING = 'activity_services_heating_about_heating'
REMOVE_HEATING = (
    ['label_heat_forced_air_location', 'g4f_utility_room', 'g4f_loft', 'g4f_garage', 'g4f_cupboard', 'g4f_basement',
     'g4f_other', 'g4f_other_text',
     'label_heat_ashp_internal_loc', 'g4ai_kitchen', 'g4ai_utility_room', 'g4ai_garage', 'g4ai_other', 'g4ai_other_text',
     'label_heat_ashp_external_loc', 'g4ae_front', 'g4ae_side', 'g4ae_rear',
     'label_heat_gshp_internal_loc', 'g4gi_kitchen', 'g4gi_utility_room', 'g4gi_garage', 'g4gi_other', 'g4gi_other_text']
)


def ids(t):
    out = set()

    def walk(o):
        if isinstance(o, dict):
            if 'id' in o:
                out.add(o['id'])
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)
    walk(json.loads(t.raw))
    return out


def main():
    t = Tree(VAL)
    have = ids(t)
    # Weather (the General Details fields are one-line objects: plain text replace)
    old = '"options": ["Dry", "Wet", "Overcast", "Sunny", "Cold", "Windy", "Rainy", "Snowing"] },'
    if old in t.raw:
        t.raw = t.raw.replace(
            old,
            '"options": ["Dry", "Wet", "Overcast", "Cloudy", "Windy", "Snowing", "Other"] },' + t.nl +
            '            { "id": "actv_weather_other_text", "label": "Other", "type": "text", "conditionalOn": "actv_weather=Other", '
            '"conditionalValue": "", "conditionalMode": "show" },')
    # Main Walls: the wall types of the client list that have no screen of their own
    if 'actv_wall_type' not in have:
        t.add_before('other', {'id': 'actv_wall_type', 'label': 'Construction type', 'type': 'dropdown',
                               'options': ['Solid masonry', 'Cavity', 'Steel frame', 'Concrete', 'Precast concrete panels', 'Other']})
        t.set(WALLS_OTHER, 'title', 'Main Walls - Other construction')
    if 'actv_wall_type_other_text' not in have:
        t.add_after('actv_wall_type', {'id': 'actv_wall_type_other_text', 'label': 'Other', 'type': 'text',
                                       'conditionalOn': 'actv_wall_type=Other', 'conditionalValue': '', 'conditionalMode': 'show'})
    if 'other' in have:
        t.remove('other')  # its words now come from the Other box above; old answers still print
    # Heating
    if 'g4l_garden' not in have:
        t.add_after('g4l_garage', {'id': 'g4l_garden', 'label': 'the garden', 'type': 'checkbox'})
    for rid in REMOVE_HEATING:
        if rid in have:
            t.remove(rid)
    t.save()
    print('ok')


if __name__ == '__main__':
    main()
