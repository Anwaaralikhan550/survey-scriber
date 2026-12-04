"""Client answers of 3 Dec 2026 and the marked file "Valuation Edit Dec3.docx": tree edits of the Valuation form.
Each step is idempotent and can be run again. From the repo root:  python tool/valuation_tree/dec4_edits.py
  D1  Valuation screen fields, Valuation Analysis title, outside Limitations, Heating boilers, Gas "Meter"
  D3  Chimney Stacks Condition becomes part of Chimney Stacks
  D4  Floor, Roof Structure and Walls and Partitions hold their subs (DPC, Sub Floor Vents / Wood Boring, Timber Decay /
      Internal Decorations, Damp)
  D5  Main Walls: one screen with the wall type list and the subs Cladding, EWS1, Damp, Movements, Nearby Tree, Wall Tie
  D6  Roof Covering: one screen with the roof type list (Pitched, Mansard, Other) and the subs Flat Roof, Flashings
  (fix_headings: no sub heading in front of another heading, the form hides those)
"""
import json
import re
import sys

sys.path.insert(0, 'tool/inspection_tree')
from treeedit import Tree  # noqa: E402

VAL = 'assets/property_valuation/valuation_tree.json'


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


def drop_inline(t, oid):
    """Remove a one-line field object ({ "id": "x", ... },) the way the Valuation screen writes them."""
    pat = re.compile(r'^[ \t]*\{ "id": "' + re.escape(oid) + r'",[^\r\n]*\},?\r?\n', re.M)
    t.raw, n = pat.subn('', t.raw, count=1)
    if n != 1:
        raise KeyError(f'inline field {oid} not found')


def replace_once(t, old, new):
    if old not in t.raw:
        raise KeyError(f'text not found: {old[:60]}')
    if t.raw.count(old) != 1:
        raise ValueError(f'text not unique: {old[:60]}')
    t.raw = t.raw.replace(old, new)


def d1(t):
    have = ids(t)
    # Valuation screen: only the valuation amount and the reinstatement stay (client, Q1 and marked pictures)
    for oid in ['et_estimated_value', 'label_valuation_figures', 'cb_open_market_value', 'et_value_of_share', 'et_share',
                'et_after_works_value', 'et_retention', 'cb_suitable_security']:
        if oid in have:
            drop_inline(t, oid)
    if '"label": "Purchase Information"' in t.raw:
        replace_once(t, '{ "id": "label_purchase_info", "label": "Purchase Information", "type": "label" }',
                     '{ "id": "label_purchase_info", "label": "Valuation", "type": "label" }')
    if '"label": "Purchase Price"' in t.raw:
        replace_once(t, '{ "id": "et_purchase_price", "label": "Purchase Price", "type": "text" }',
                     '{ "id": "et_purchase_price", "label": "Valuation amount", "type": "text" }')
    # "Inspection notes" -> "Valuation Analysis and Comments (300 words)"
    if '"label": "Inspection notes"' in t.raw:
        t.set('general_remarks', 'title', 'Valuation Analysis and Comments')
        replace_once(t, '{ "id": "et_general_remarks", "label": "Inspection notes", "type": "text" }',
                     '{ "id": "et_general_remarks", "label": "Valuation Analysis and Comments (300 words)", "type": "text" }')
    # Outside Limitations: two options cancelled
    for oid in ['e0l_health_and_safety_considerations', 'cb_e0_binoculars']:
        if oid in have:
            t.remove(oid)
    # Heating: sealed boiler system and electrical boiler are not in the client's list
    for oid in ['g4b_sealed_boiler_system', 'g4b_electrical_boiler']:
        if oid in have:
            t.remove(oid)
    # Gas: the form says "Meter"; the stored value stays "Metre" so saved surveys and the rules keep working
    a, b = t.span('activity_services_main_gas')
    body = t.raw[a:b]
    if '"optionLabels"' not in body.split('"id": "label_gas_meter_location"')[0]:
        pat = re.compile(r'("options": \[\r?\n(\s*)"Metre",\r?\n\s*"Metre not found"\r?\n(\s*)\])')
        m = pat.search(body)
        if not m:
            raise KeyError('gas options not found')
        ind = m.group(3)
        nl = t.nl
        add = (',' + nl + ind + '"optionLabels": {' + nl + ind + '  "Metre": "Meter",' + nl + ind +
               '  "Metre not found": "Meter not found"' + nl + ind + '}')
        body = body[:m.end()] + add + body[m.end():]
        t.raw = t.raw[:a] + body + t.raw[b:]


def fields_range(t, node_id):
    """(start, end) of the text between the brackets of the node's "fields" array."""
    a, b = t.span(node_id)
    key = '"fields": ['
    i = t.raw.index(key, a)
    start = i + len(key)
    depth = 1
    in_str = False
    j = start
    while j < b:
        c = t.raw[j]
        if in_str:
            if c == '\\':
                j += 1
            elif c == '"':
                in_str = False
        elif c == '"':
            in_str = True
        elif c == '[':
            depth += 1
        elif c == ']':
            depth -= 1
            if depth == 0:
                return start, j
        j += 1
    raise ValueError(f'{node_id}: fields array not closed')


def absorb(t, primary, held, have):
    """The fields of the screen `held` follow the fields of `primary` (the text is copied as it is), the screen goes."""
    if held not in have:
        return
    hs, he = fields_range(t, held)
    moved = t.raw[hs:he].rstrip()
    ps, pe = fields_range(t, primary)
    inner = t.raw[ps:pe]
    trail = inner[len(inner.rstrip()):]
    t.raw = t.raw[:ps] + inner.rstrip() + ',' + moved + trail + t.raw[pe:]
    t.remove(held)
    have.discard(held)


def d4(t):
    have = ids(t)
    # Roof Structure: Wood Boring and Timber Decay are its subs; each gets a heading of its own
    if 'label_wood_boring' not in have and 'activity_inside_property_repair_insect_infestation' in have:
        t.add_before('actv_insect_infestation', {'id': 'label_wood_boring', 'label': 'Wood Boring', 'type': 'label'})
        have.add('label_wood_boring')
    # Timber Decay's own heading ("Evidence of") is the sub heading: the form hides a label that is followed by another label
    if 'label_timber_decay' in have:
        t.set('label_timber_decay', 'label', 'Timber Decay')
    absorb(t, 'activity_inside_property_about_roof_structure', 'activity_inside_property_repair_insect_infestation', have)
    absorb(t, 'activity_inside_property_about_roof_structure', 'activity_inside_property_repair_timber_rot', have)
    # Floor: DPC and Sub Floor Vents (their own headings are the first field of each)
    absorb(t, 'val_floor_ext', 'val_dpc', have)
    absorb(t, 'val_floor_ext', 'val_sub_floor_vents', have)
    # Walls and Partitions: Internal Decorations and Damp
    absorb(t, 'activity_inside_property_wap_walls', 'val_decorations_int', have)
    absorb(t, 'activity_inside_property_wap_walls', 'val_damp_meter', have)


def prepend_field(t, node_id, obj):
    """A field object as the first field of the node."""
    hs, he = fields_range(t, node_id)
    inner = t.raw[hs:he]
    lead = inner[:len(inner) - len(inner.lstrip())]
    ind = lead.lstrip(chr(13) + chr(10))
    t.raw = t.raw[:hs] + lead + t.render(obj, ind) + ',' + inner + t.raw[he:]


WALLS = 'activity_outside_property_main_walls'
WALLS_SOLID = 'activity_outside_property_main_walls_about_wall'
WALL_TYPES = ['Solid brick', 'Solid masonry', 'Cavity brick', 'Cavity', 'Timber frame', 'Steel frame', 'Concrete',
              'Precast concrete panels', 'Other', 'Cavity blockwork']


def d5(t):
    have = ids(t)
    if WALLS in have or WALLS_SOLID not in have:
        return
    # the four other construction screens go (their fields are the same ids as the Solid brick screen's)
    for old in ['activity_outside_property_main_walls_about_wall__cavity_brick_wall',
                'activity_outside_property_main_walls_about_wall__cavity_block_wall',
                'activity_outside_property_main_walls_about_wall__cavity_stud_wall',
                'activity_outside_property_main_walls_about_wall__other']:
        t.remove(old)
        have.discard(old)
    # the wall type list comes first (client list; "Cavity blockwork" is not offered, a survey that chose it keeps it)
    t.add_before('label_wall_location', {
        'id': 'actv_wall_type', 'label': 'Construction type', 'type': 'dropdown', 'options': WALL_TYPES,
        'hiddenOptions': ['Cavity blockwork']})
    t.add_after('actv_wall_type', {
        'id': 'actv_wall_type_other_text', 'label': 'Other', 'type': 'text', 'conditionalOn': 'actv_wall_type=Other',
        'conditionalValue': '', 'conditionalMode': 'show'})
    # the subs: a heading of its own where a screen starts with a field
    subs = [
        ('activity_outside_property_main_walls_cladding', None),
        ('activity_outside_property_main_walls_ews1', {'id': 'label_walls_ews1', 'label': 'EWS1', 'type': 'label'}),
        ('activity_outside_property_main_walls_damp', {'id': 'label_walls_damp', 'label': 'Damp', 'type': 'label'}),
        ('activity_outside_property_main_walls_movements', None),
        ('activity_outside_property_main_wall_repairs_near_by_tress', {'id': 'label_walls_trees', 'label': 'Nearby Tree', 'type': 'label'}),
        ('val_wall_tie_corrosion', None),
    ]
    for node, heading in subs:
        if heading:
            prepend_field(t, node, heading)
        absorb(t, WALLS_SOLID, node, have)
    t.set(WALLS_SOLID, 'id', WALLS)
    t.set(WALLS, 'title', 'Main Walls')
    t.set('label_movement_status', 'label', 'Movements')  # the screen's own heading is the sub heading


ROOF = 'outside_property_roof_covering'
ROOF_PITCHED = 'outside_property_about_roof_layout'
ROOF_MANSARD = 'outside_property_about_roof_layout__mansard'
ROOF_FLAT = 'outside_property_about_roof_layout__flat'
# the Flat Roof fields that share an id with the Pitched ones get their own id on the merged screen
FLAT_IDS = ['label_rc_material', 'cb_other_78', 'etRoofMaterialOther', 'actv_condition', 'cb_old_roof_covering']


def d6(t):
    have = ids(t)
    if ROOF in have or ROOF_PITCHED not in have:
        return
    t.remove(ROOF_MANSARD)  # the Mansard screen had the Pitched screen's fields
    have.discard(ROOF_MANSARD)
    # Flat Roof: its shared ids change, the heading of the sub goes in front of its fields
    a, b = t.span(ROOF_FLAT)
    flat = t.raw[a:b]
    for fid in FLAT_IDS:
        old = '"id": "%s"' % fid
        assert flat.count(old) == 1, fid
        flat = flat.replace(old, '"id": "%s_flat"' % fid)
    assert flat.count('"conditionalOn": "cb_other_78"') == 1
    flat = flat.replace('"conditionalOn": "cb_other_78"', '"conditionalOn": "cb_other_78_flat"')
    t.raw = t.raw[:a] + flat + t.raw[b:]
    t.set('label_rc_material_flat', 'label', 'Flat Roof')  # its own heading is the sub heading
    absorb(t, ROOF_PITCHED, ROOF_FLAT, have)
    absorb(t, ROOF_PITCHED, 'val_flashings', have)
    # the roof type list comes first
    prepend_field(t, ROOF_PITCHED, {
        'id': 'actv_roof_type_other_text', 'label': 'Other', 'type': 'text', 'conditionalOn': 'actv_roof_type=Other',
        'conditionalValue': '', 'conditionalMode': 'show'})
    prepend_field(t, ROOF_PITCHED, {'id': 'actv_roof_type', 'label': 'Roof type', 'type': 'dropdown',
                                    'options': ['Pitched', 'Mansard', 'Other']})
    t.set(ROOF_PITCHED, 'id', ROOF)
    t.set(ROOF, 'title', 'Roof Covering')


def d3(t):
    have = ids(t)
    # Chimney Stacks Condition: its two fields (Condition, No repair needed) follow the stack fields; the screen goes
    if 'activity_outside_property_condition' in have:
        condition = t.get('android_material_design_spinner3')
        norepair = t.get('cb_e1l_norepair')
        t.add_after('actv_stack_number', condition)
        t.add_after('android_material_design_spinner3', norepair)
        t.remove('activity_outside_property_condition')


def fix_headings(t):
    """The form hides a label that is followed by another label, so the sub headings are the screens' own headings."""
    have = ids(t)
    for gone in ['label_roof_flat', 'label_timber_decay_sub', 'label_walls_movements']:
        if gone in have:
            t.remove(gone)
            have.discard(gone)
    for oid, text in [('label_rc_material_flat', 'Flat Roof'), ('label_timber_decay', 'Timber Decay'), ('label_movement_status', 'Movements')]:
        if oid in have:
            t.set(oid, 'label', text)


def main():
    t = Tree(VAL)
    d1(t)
    d3(t)
    d4(t)
    d5(t)
    d6(t)
    fix_headings(t)
    t.save()
    print('ok')


if __name__ == '__main__':
    main()
