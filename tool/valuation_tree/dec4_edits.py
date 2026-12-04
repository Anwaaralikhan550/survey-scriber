"""Client answers of 3 Dec 2026 and the marked file "Valuation Edit Dec3.docx": tree edits of the Valuation form.
Each step is idempotent and can be run again. From the repo root:  python tool/valuation_tree/dec4_edits.py
  D1  Valuation screen fields, Valuation Analysis title, outside Limitations, Heating boilers, Gas "Meter"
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


def main():
    t = Tree(VAL)
    d1(t)
    t.save()
    print('ok')


if __name__ == '__main__':
    main()
