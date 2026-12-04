"""Client file 'Inspection for Valuation' (29 Nov 2026): the Valuation form uses the Inspection screens for the parts the client
picked. Copies those screens (same ids, same fields) into valuation_tree.json and takes out the Valuation screens they replace.
Idempotent: run it again and nothing changes. Run from the repo root:  python tool/valuation_tree/import_inspection.py
"""
import json
import sys

sys.path.insert(0, 'tool/inspection_tree')
from treeedit import Tree  # noqa: E402

INSP = 'assets/property_inspection/inspection_tree.json'
VAL = 'assets/property_valuation/valuation_tree.json'

# Screens the Valuation form no longer has because another screen holds them (client, 3 Dec 2026; see
# lib/features/property_valuation/domain/valuation_merged_screens.dart). Their fields moved into the holding screen, so this
# script must not add them again.
MERGED_AWAY = {
    'activity_outside_property_condition',
    'outside_property_about_roof_layout', 'outside_property_about_roof_layout__mansard', 'outside_property_about_roof_layout__flat',
    'activity_outside_property_main_walls_about_wall', 'activity_outside_property_main_walls_about_wall__cavity_brick_wall',
    'activity_outside_property_main_walls_about_wall__cavity_block_wall', 'activity_outside_property_main_walls_about_wall__cavity_stud_wall',
    'activity_outside_property_main_walls_about_wall__other', 'activity_outside_property_main_walls_cladding',
    'activity_outside_property_main_walls_ews1', 'activity_outside_property_main_walls_damp',
    'activity_outside_property_main_walls_movements', 'activity_outside_property_main_wall_repairs_near_by_tress',
    'activity_inside_property_repair_insect_infestation', 'activity_inside_property_repair_timber_rot',
}

# (inspection screen id, title shown in the valuation form and report or None to keep)
# Not imported any more: the Valuation General Details screen already carries the client's own lists (13/17/23 Nov);
# these Inspection screens are taken out again when found in the tree.
GENERAL_NOT_IMPORTED = [
    ('activity_property_weather', None),
    ('activity_property_type', None),
    ('activity_property_built_year', None),
    ('activity_property_construction', 'Construction'),
    ('activity_property_extended', None),
    ('activity_property_status', None),
    ('activity_listed_building__listed_building', None),
]
OUTSIDE = [
    ('activity_outside_property_limitation', 'Limitations'),
    ('activity_outside_property_stacks', 'Chimney Stacks'),
    ('activity_outside_property_condition', 'Chimney Stacks Condition'),
    ('outside_property_about_roof_layout', 'Roof Covering - Pitched'),
    ('outside_property_about_roof_layout__mansard', 'Roof Covering - Mansard'),
    ('outside_property_about_roof_layout__flat', 'Roof Covering - Flat'),
    ('activity_outside_property_rwg_about', 'Rainwater Goods'),
    ('activity_outside_property_main_walls_about_wall', 'Main Walls - Solid brick wall'),
    ('activity_outside_property_main_walls_about_wall__cavity_brick_wall', 'Main Walls - Cavity brick wall'),
    ('activity_outside_property_main_walls_about_wall__cavity_block_wall', 'Main Walls - Cavity block wall'),
    ('activity_outside_property_main_walls_about_wall__cavity_stud_wall', 'Main Walls - Cavity stud wall'),
    ('activity_outside_property_main_walls_about_wall__other', 'Main Walls - Other'),
    ('activity_outside_property_main_walls_cladding', 'Main Walls - Cladding'),
    ('activity_outside_property_main_walls_ews1', 'Main Walls - EWS1'),
    ('activity_outside_property_main_walls_damp', 'Main Walls - Damp'),
    ('activity_outside_property_main_walls_movements', 'Main Walls - Movements'),
    ('activity_outside_property_main_wall_repairs_near_by_tress', 'Main Walls - Nearby Tree'),
    ('activity_outside_property_windows_aboutwindow', 'Windows'),
]
INSIDE = [
    ('activity_inside_property_limitation', 'Limitations'),
    ('activity_inside_property_loft_converted', 'Roof Structure - Loft Converted'),
    ('activity_inside_property_about_roof_structure', 'Roof Structure'),
    ('activity_inside_property_repair_insect_infestation', 'Roof Structure - Wood Boring'),
    ('activity_inside_property_repair_timber_rot', 'Roof Structure - Timber Decay'),
    ('inside_property_ceilings_about_ceilings', 'Ceilings'),
    ('activity_inside_property_wap_walls', 'Walls and Partitions'),
    ('activity_in_side_property_floors_about_floor', 'Floors'),
    ('activity_in_side_property_built_in_fittings', 'Built In Fittings'),
]
SERVICES = [
    ('activity_service_about_electricity', 'Electricity'),
    ('activity_services_main_gas', 'Gas'),
    ('activity_services_oil', 'Oil'),
    ('activity_services_water_main_water', 'Water'),
    ('activity_services_heating_about_heating', 'Heating'),
    ('activity_services_water_heating_gas_heating', 'Water Heating'),
    ('activity_services_drainage', 'Drainage'),
]
# Accommodation per floor (client file: table with Lower ground / Ground / First / Roof space rows): the Inspection group
ACCOMMODATION_GROUP = 'activity_no_of_room_on_each_floor'
ACCOMMODATION = [
    'activity_no_of_rooms', 'activity_no_of_rooms__ground', 'activity_no_of_rooms__first', 'activity_no_of_rooms__second',
    'activity_no_of_rooms__third', 'activity_no_of_rooms__other', 'activity_no_of_rooms__roof_space',
]
# Valuation screens the imported ones replace (the client's file has these headings with the Inspection wording)
REPLACED = [
    'val_pitched_roof', 'val_flat_roof', 'val_other_roof', 'val_roof',
    'val_rainwater_goods', 'val_chimney_stacks', 'val_walls_type', 'val_external_joinery',
    'val_drainage', 'no_of_rooms',
    'val_roof_space', 'val_ceilings', 'val_walls_internal', 'val_kitchen',
    'val_electric_material', 'val_gas', 'val_oil_lpg', 'val_water', 'val_hot_water_central_heating',
    # Cancelled by the client (marked file "Valuation Edit Dec3.docx", 3 Dec 2026). Garage, Outbuildings and Site / Boundaries
    # are already in Accommodation (Ground/Other Structures). The screens leave the form only: the engine and the retired bank
    # keys stay, so surveys that already hold answers keep their data and older phones their words.
    'val_garage', 'val_outbuildings', 'val_site', 'val_chimney_breasts', 'val_bathroom', 'val_timber_defects',
    'val_smoke_detectors',
]


def main():
    insp = {n['id']: n for s in json.load(open(INSP, encoding='utf8'))['sections'] for n in s['nodes']}
    t = Tree(VAL)
    existing = {n['id'] for s in json.loads(t.raw)['sections'] for n in s['nodes']}
    for rid in REPLACED:
        if rid in existing:
            t.remove(rid)
            existing.discard(rid)

    def put(items, parent, anchor, first_order):
        last = anchor
        for i, (sid, title) in enumerate(items):
            if sid in MERGED_AWAY:
                continue
            if sid in existing:
                last = sid
                continue
            n = json.loads(json.dumps(insp[sid]))
            n['parentId'] = parent
            n['order'] = first_order + i
            if title:
                n['title'] = title
            if parent is None:
                n.pop('parentId')
            t.add_after(last, n)
            existing.add(sid)
            last = sid

    for sid, _ in GENERAL_NOT_IMPORTED:
        if sid in existing:
            t.remove(sid)
            existing.discard(sid)
    # imported screens come first in their group (doc order); the Valuation screens nobody asked about follow
    if ACCOMMODATION_GROUP not in existing:
        group = json.loads(json.dumps(insp[ACCOMMODATION_GROUP]))
        group['title'] = 'Accommodation'
        group['order'] = 1
        group.pop('parentId', None)
        t.add_before('accommodation_summary', group)
        existing.add(ACCOMMODATION_GROUP)
    last = ACCOMMODATION_GROUP
    for sid in ACCOMMODATION:
        if sid in existing:
            last = sid
            continue
        n = json.loads(json.dumps(insp[sid]))
        t.add_after(last, n)
        existing.add(sid)
        last = sid
    put(OUTSIDE, 'outside_property', 'outside_property', 1)
    put(INSIDE, 'inside_property', 'inside_property', 1)
    put(SERVICES, 'inside_property', INSIDE[-1][0], 30)
    t.save()
    # re-number the Valuation screens that stay so they follow the imported ones
    t = Tree(VAL)
    d = json.loads(t.raw)
    base = {'outside_property': 100, 'inside_property': 100}
    for s in d['sections']:
        for n in s['nodes']:
            if n.get('parentId') in base and n['id'] not in insp:
                base[n['parentId']] += 1
                t.set(n['id'], 'order', base[n['parentId']])
    t.save()
    print('done')


if __name__ == '__main__':
    main()
