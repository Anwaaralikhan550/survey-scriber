"""Client file "Valuation Edit Dec3 (1).docx" (4 Dec 2026): "Recommended Action / Priority (to be added to all repair elements sections)".
Adds one dropdown, last on the screen, to every Inspection repair screen. Idempotent; from the repo root:
  python tool/inspection_tree/dec4b_priority.py

Repair screens = the leaf screens whose id has "repair" plus the leaf screens under a "Repairs" group without it in the id.
The Risks screen "Repair or improve the property" is not a repair element and is left alone.
"""
import json
import re
import sys

sys.path.insert(0, 'tool/inspection_tree')
from treeedit import Tree  # noqa: E402

TREE = 'assets/property_inspection/inspection_tree.json'
FIELD_ID = 'actv_recommended_priority'
FIELD = {
    'id': FIELD_ID,
    'label': 'Recommended Action / Priority',
    'type': 'dropdown',
    'options': ['Immediate', 'Urgent', 'Short-term', 'Planned', 'Monitor', 'Investigate'],
}
NOT_A_REPAIR_ELEMENT = {'activity_risks_repair_or_improve'}


def repair_screens(tree):
    nodes = [n for s in tree['sections'] for n in s['nodes']]
    by_id = {n['id']: n for n in nodes}
    out = []
    for n in nodes:
        if n['type'] != 'screen' or n['id'] in NOT_A_REPAIR_ELEMENT:
            continue
        parent = by_id.get(n.get('parentId'))
        under_repairs = parent is not None and parent['type'] == 'group' and parent['title'] == 'Repairs'
        if 'repair' in n['id'].lower() or under_repairs:
            out.append(n['id'])
    return out


def matching_bracket(raw, start):
    """Index of the ']' that closes the '[' at raw[start] (string aware)."""
    depth = 0
    in_str = False
    i = start
    while i < len(raw):
        c = raw[i]
        if in_str:
            if c == '\\':
                i += 1
            elif c == '"':
                in_str = False
        elif c == '"':
            in_str = True
        elif c == '[':
            depth += 1
        elif c == ']':
            depth -= 1
            if depth == 0:
                return i
        i += 1
    raise ValueError('unbalanced')


def add_last_field(t, screen_id):
    a, b = t.span(screen_id)
    body = t.raw[a:b]
    m = re.search(r'"fields": \[', body)
    if not m:
        raise KeyError(f'{screen_id}: no fields array')
    open_i = a + m.end() - 1
    close_i = matching_bracket(t.raw, open_i)
    last = t.raw.rfind('}', open_i, close_i)
    if last < 0:
        raise ValueError(f'{screen_id}: empty fields array')
    ind = t._indent_of(_first_field_start(t.raw, open_i, close_i))
    text = ',' + t.nl + ind + t.render(FIELD, ind)
    t.raw = t.raw[:last + 1] + text + t.raw[last + 1:]


def _first_field_start(raw, open_i, close_i):
    return raw.index('{', open_i, close_i)


def main():
    t = Tree(TREE)
    tree = json.loads(t.raw)
    targets = repair_screens(tree)
    have = {n['id'] for s in tree['sections'] for n in s['nodes'] if any(f['id'] == FIELD_ID for f in n.get('fields', []))}
    added = 0
    for sid in targets:
        if sid in have:
            continue
        add_last_field(t, sid)
        added += 1
    t.save()
    after = json.loads(t.raw)
    n_after = sum(1 for s in after['sections'] for n in s['nodes'] if any(f['id'] == FIELD_ID for f in n.get('fields', [])))
    assert n_after == len(targets), (n_after, len(targets))
    print(f'repair screens {len(targets)}, field added to {added}, screens with the field now {n_after}')


if __name__ == '__main__':
    main()
