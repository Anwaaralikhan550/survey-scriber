"""Client message of 7 Dec 2026 (the long Valuation list): tree edits of the Valuation form.
Idempotent, can be run again. From the repo root:  python tool/valuation_tree/dec7_edits.py
Tree only: the engine, the bank and the answers of surveys that already hold the removed fields are not touched, so those
surveys still print their sentences (the same way as 4 and 5 Dec).
  Windows        "one condition for Window, remove condition for glazing": the Glazing seals condition goes.
  Floor (outside) "remove condition for dpc and sub floor vent": both Condition dropdowns and their Notes go.
  Walls and Partitions  "remove condition for dampness", "remove inspection Limitations": the Condition of the damp part and its Notes go;
                  the Damp Meter option "Inspection Limitations" is no longer offered (a survey that chose it still shows it).
  Floors         renamed "Floor Covering"; "remove Floor formed in": the construction group goes, the finishes stay.
  Built In Fittings  "remove everything from sink to the end".
  Electricity    "remove consumer unit incorporates subs".
  Heating        "remove all location": the boiler locations go.
  Drainage       "remove the rest of the sections": everything after the chamber finding.
  Roof Covering  "original and replacement are separate options that complete the sentence": a choice Original / Replacement
                  before the cover types; "clay tiles" replaces "original clay tiles" and "replacement clay tiles".
"""
import json
import re
import sys

sys.path.insert(0, 'tool/inspection_tree')
sys.path.insert(0, 'tool/valuation_tree')
from treeedit import Tree  # noqa: E402
from dec4_edits import VAL  # noqa: E402

WINDOWS = 'activity_outside_property_windows_aboutwindow'
FLOOR_EXT = 'val_floor_ext'
WALLS_PART = 'activity_inside_property_wap_walls'
FLOORS = 'activity_in_side_property_floors_about_floor'
FITTINGS = 'activity_in_side_property_built_in_fittings'
ELECTRICITY = 'activity_service_about_electricity'
HEATING = 'activity_services_heating_about_heating'
DRAINAGE = 'activity_services_drainage'
ROOF = 'outside_property_roof_covering'


def screen_fields(t, screen):
    """The field objects of a screen, in order."""
    a, b = t.span(screen)
    return json.loads(t.raw[a:b])['fields']


def field_ids(t, screen):
    return [f['id'] for f in screen_fields(t, screen)]


def remove_field(t, screen, fid):
    """Remove the field `fid` of `screen` (the same id can sit on several screens). Inline or multi-line object."""
    a, b = t.span(screen)
    seg = t.raw[a:b]
    inline = re.compile(r'^[ \t]*\{ "id": "' + re.escape(fid) + r'",[^\r\n]*\},?\r?\n', re.M)
    m = inline.search(seg)
    if m:
        t.raw = t.raw[:a + m.start()] + t.raw[a + m.end():]
        return
    line = re.compile(r'^[ \t]*"id": "' + re.escape(fid) + r'",?\r?$', re.M)
    m = line.search(seg)
    if not m:
        raise KeyError(f'{screen}: field {fid} not found')
    # which hit of that id in the whole file is this one (Tree.span counts them in order)
    nth = len([x for x in line.finditer(t.raw[:a + m.start()])])
    t.remove(fid, nth)


def fix_commas(t):
    """A removed last element leaves a comma before the closing bracket: JSON does not allow it."""
    t.raw = re.sub(r',(\r?\n[ \t]*[\]}])', r'\1', t.raw)
    json.loads(t.raw)


def drop(t, screen, fids):
    have = set(field_ids(t, screen))
    for fid in fids:
        if fid in have:
            remove_field(t, screen, fid)
    fix_commas(t)
    left = set(field_ids(t, screen)) & set(fids)
    if left:
        raise ValueError(f'{screen}: still there {sorted(left)}')


def drop_from(t, screen, first_id):
    """Everything from `first_id` to the end of the screen."""
    ids = field_ids(t, screen)
    if first_id not in ids:
        return
    drop(t, screen, ids[ids.index(first_id):])


def e1_windows(t):
    drop(t, WINDOWS, ['actv_seals'])


def e2_floor_ext(t):
    drop(t, FLOOR_EXT, ['actv_condition_dpc', 'et_notes_dpc', 'actv_condition_sub_floor', 'et_notes_sub_floor'])


def e3_walls_partitions(t):
    drop(t, WALLS_PART, ['actv_condition_damp', 'et_notes_damp'])
    # "Inspection Limitations" is not offered any more; a survey that chose it keeps showing and printing it.
    old = '{ "id": "actv_damp_meter", "label": "Damp Meter", "type": "dropdown", "options": ["Damp Found", "Damp Not Found", "Inspection Limitations"] }'
    new = ('{ "id": "actv_damp_meter", "label": "Damp Meter", "type": "dropdown", "options": ["Damp Found", "Damp Not Found", '
           '"Inspection Limitations"], "hiddenOptions": ["Inspection Limitations"] }')
    if old in t.raw:
        t.raw = t.raw.replace(old, new, 1)
    elif new not in t.raw:
        raise ValueError('Damp Meter field not as expected')


def e4_floors(t):
    a, b = t.span(FLOORS)
    seg = t.raw[a:b]
    if '"title": "Floors"' in seg:
        t.raw = t.raw[:a] + seg.replace('"title": "Floors"', '"title": "Floor Covering"', 1) + t.raw[b:]
    drop(t, FLOORS, ['label_floor_construction', 'f4c_solid_concrete', 'f4c_suspended_timber', 'f4c_beam_and_block', 'cb_other_989', 'et_other_424'])


def e5_fittings(t):
    drop_from(t, FITTINGS, 'label_sink_rooms')


def e6_electricity(t):
    drop(t, ELECTRICITY, ['label_ele_rcd', 'g1r_rcd_protection', 'g1r_rcbo_protection', 'g1r_surge_protection', 'g1r_no_visible_rcd_protection'])


def e7_heating(t):
    drop(t, HEATING, ['label_heat_boiler_location', 'g4l_kitchen', 'g4l_utility_room', 'g4l_bedroom', 'g4l_under_the_stairs', 'g4l_garage',
                      'g4l_garden', 'g4l_airing_cupboard', 'g4l_other', 'g4l_other_text'])


def e8_drainage(t):
    drop_from(t, DRAINAGE, 'cb_dr_not_inspected')


def e9_roof(t):
    ids = field_ids(t, ROOF)
    if 'actv_roof_age' not in ids:
        t.add_after('label_rc_material', {
            'id': 'actv_roof_age',
            'label': 'Original or replacement',
            'type': 'dropdown',
            'options': ['Original', 'Replacement'],
        })
    if 'rc_mat_clay' not in field_ids(t, ROOF):
        t.add_before('rc_mat_original_clay', {'id': 'rc_mat_clay', 'label': 'clay tiles', 'type': 'checkbox'})
    drop(t, ROOF, ['rc_mat_original_clay', 'rc_mat_replacement_clay'])


def main():
    t = Tree(VAL)
    for step in (e1_windows, e2_floor_ext, e3_walls_partitions, e4_floors, e5_fittings, e6_electricity, e7_heating, e8_drainage, e9_roof):
        step(t)
    t.save()
    print('ok')


if __name__ == '__main__':
    main()
