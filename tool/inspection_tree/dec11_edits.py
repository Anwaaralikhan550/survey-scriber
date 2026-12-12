"""Client file "Surveyscriber Edit 11 Dec.docx" (11 Dec 2026): new ticks and dropdowns of the Inspection form. Idempotent; from the repo root:
  python tool/inspection_tree/dec11_edits.py

Environment: No adverse features found. Other services: No connected services. Removed Wall: Alteration location and Defect location
(lounge, dining room, bedroom, kitchen, other). About Water Heating: Hot water availability (and why it is not available) and Service
reports not inspected. Inside Property / Other: Property is a flat. The Risks ticks are added by dec11_risks.py.
"""
import re
import sys

sys.path.insert(0, 'tool/inspection_tree')
from treeedit import Tree  # noqa: E402

TREE = 'assets/property_inspection/inspection_tree.json'
DEFECTS = {'conditionalOn': 'actv_ia_outcome=Defects noted', 'conditionalMode': 'show'}

ROOMS = [('lounge', 'lounge'), ('dining_room', 'dining room'), ('bedroom', 'bedroom'), ('kitchen', 'kitchen')]

UNAVAILABLE_REASONS = [
    'the boiler was not on',
    'the boiler was switched off',
    'the electric immersion was switched off',
    'the system was switched off',
    'the system or boiler was faulty',
    'Other',
]

# (screen, add after this field id, field)
FIELDS = [
    ('activity_property_local_environment', 'label_a4_features',
     {'id': 'a4_lenv_0_none', 'label': 'No adverse features found', 'type': 'checkbox'}),
    ('activity_other_service', 'cb_a3_services',
     {'id': 'a3_os_none', 'label': 'No connected services', 'type': 'checkbox'}),
    ('activity_inside_property_other_main_screen', 'cb_general_maintenance',
     {'id': 'cb_property_is_flat', 'label': 'Property is a flat', 'type': 'checkbox'}),
]

# the Removed Wall locations: one group after the "Internal wall has been" ticks, one after the typed opening location
ALTERATION = [{'id': 'label_ia_alteration_location', 'label': 'Alteration location', 'type': 'label'}] + [
    {'id': f'f3ia_loc_{k}', 'label': label, 'type': 'checkbox'} for k, label in ROOMS
] + [
    {'id': 'f3ia_loc_other', 'label': 'Other', 'type': 'checkbox'},
    {'id': 'f3ia_loc_other_text', 'label': 'Other', 'type': 'text', 'conditionalOn': 'f3ia_loc_other', 'conditionalMode': 'show'},
]
DEFECT = [{'id': 'label_iad_location', 'label': 'Defect location', 'type': 'label', **DEFECTS}] + [
    {'id': f'f3iad_loc_{k}', 'label': label, 'type': 'checkbox', **DEFECTS} for k, label in ROOMS
] + [
    {'id': 'f3iad_loc_other', 'label': 'Other', 'type': 'checkbox', **DEFECTS},
    {'id': 'f3iad_loc_other_text', 'label': 'Other', 'type': 'text', 'conditionalOn': 'actv_ia_outcome=Defects noted&f3iad_loc_other', 'conditionalMode': 'show'},
]

WATER_HEATING = [
    {'id': 'label_g5_availability', 'label': 'Hot water availability', 'type': 'label'},
    {'id': 'actv_g5_availability', 'label': 'Hot water', 'type': 'dropdown', 'options': ['Available', 'Not available']},
    {'id': 'actv_g5_unavailable_reason', 'label': 'Not available because', 'type': 'dropdown', 'options': UNAVAILABLE_REASONS,
     'conditionalOn': 'actv_g5_availability=Not available', 'conditionalMode': 'show'},
    {'id': 'actv_g5_unavailable_reason_other_text', 'label': 'Other reason', 'type': 'text',
     'conditionalOn': 'actv_g5_unavailable_reason=Other', 'conditionalMode': 'show'},
    {'id': 'cb_wh_service_reports', 'label': 'Service reports not inspected', 'type': 'checkbox'},
]


def _nth_in(t, screen, field_id):
    """Index (for Tree.add_after's nth) of the field `field_id` that sits inside `screen`; None when the screen has none."""
    start, end = t.span(screen)
    pattern = r'^([ \t]*)"id": "' + re.escape(field_id) + r'",?\r?$'
    for n, m in enumerate(re.finditer(pattern, t.raw, flags=re.M)):
        if start <= m.start() < end:
            return n
    return None


def add_chain(t, screen, after, fields):
    """Add the fields one after the other behind `after` (a field of `screen`); a field the screen already has is left alone."""
    prev = after
    for f in fields:
        if _nth_in(t, screen, f['id']) is not None:
            prev = f['id']
            continue
        t.add_after(prev, f, nth=_nth_in(t, screen, prev))
        prev = f['id']


def main():
    t = Tree(TREE)
    for screen, after, field in FIELDS:
        add_chain(t, screen, after, [field])
    add_chain(t, 'activity_in_side_property_wap_removed_wall', 'f3ia_new_opening_created', ALTERATION)
    add_chain(t, 'activity_in_side_property_wap_removed_wall', 'et_ia_location', DEFECT)
    add_chain(t, 'activity_services_water_heating_gas_heating', 'cb_wh_point_of_use', WATER_HEATING)
    t.save()
    print('saved')


if __name__ == '__main__':
    main()
