"""Client answers of 5 Dec 2026 ("Valuation Edit Dec3 (2).docx", answer 11): "Repair Timescales then Priority", one after the other.
On the repair screens that have a Repair Timescales dropdown, the Recommended Action / Priority dropdown moves to sit right
after it. Idempotent; from the repo root:  python tool/inspection_tree/dec5_priority_order.py
"""
import json
import sys

sys.path.insert(0, 'tool/inspection_tree')
from treeedit import Tree  # noqa: E402
from dec4b_priority import FIELD, FIELD_ID, matching_bracket  # noqa: E402

TREE = 'assets/property_inspection/inspection_tree.json'
TIMESCALES = 'Repair Timescales'


def field_spans(raw, open_i, close_i):
    """[(start, end)] of the top-level objects between the brackets of a "fields" array; end is just after the '}'."""
    spans = []
    depth = 0
    in_str = False
    i = open_i + 1
    start = None
    while i < close_i:
        c = raw[i]
        if in_str:
            if c == '\\':
                i += 1
            elif c == '"':
                in_str = False
        elif c == '"':
            in_str = True
        elif c == '{':
            if depth == 0:
                start = i
            depth += 1
        elif c == '}':
            depth -= 1
            if depth == 0:
                spans.append((start, i + 1))
        i += 1
    return spans


def fields_array(t, screen_id):
    a, b = t.span(screen_id)
    open_i = t.raw.index('"fields": [', a, b) + len('"fields": ')
    return open_i, matching_bracket(t.raw, open_i)


def move_after_timescales(t, screen_id):
    open_i, close_i = fields_array(t, screen_id)
    spans = field_spans(t.raw, open_i, close_i)
    objs = [json.loads(t.raw[a:b]) for a, b in spans]
    ts = [k for k, o in enumerate(objs) if o.get('label') == TIMESCALES]
    pr = [k for k, o in enumerate(objs) if o.get('id') == FIELD_ID]
    if len(ts) != 1 or len(pr) != 1:
        raise ValueError(f'{screen_id}: {len(ts)} Repair Timescales, {len(pr)} priority fields')
    ts, pr = ts[0], pr[0]
    if pr == ts + 1:
        return False
    # take the priority field out together with the comma that led to it, then put it right after the timescales field
    a, b = spans[pr]
    ind = t._indent_of(spans[0][0])
    text = ',' + t.nl + ind + t.render(FIELD, ind)
    chunk_start = t.raw.rfind(',', open_i, a)
    chunk = t.raw[chunk_start:b]
    if chunk != text:
        raise ValueError(f'{screen_id}: the priority field is not the one this script wrote (hand-edited?)')
    if pr != len(spans) - 1:
        raise ValueError(f'{screen_id}: the priority field is not the last field')
    raw = t.raw[:chunk_start] + t.raw[b:]
    end_ts = spans[ts][1]
    t.raw = raw[:end_ts] + text + raw[end_ts:]
    return True


def main():
    t = Tree(TREE)
    tree = json.loads(t.raw)
    screens = [n['id'] for s in tree['sections'] for n in s['nodes']
               if any(f.get('label') == TIMESCALES for f in n.get('fields', []))
               and any(f.get('id') == FIELD_ID for f in n.get('fields', []))]
    moved = 0
    for sid in screens:
        if move_after_timescales(t, sid):
            moved += 1
    json.loads(t.raw)
    t.save()
    after = json.loads(t.raw)
    for s in after['sections']:
        for n in s['nodes']:
            fs = n.get('fields', [])
            labels = [f.get('label') for f in fs]
            if TIMESCALES in labels and any(f.get('id') == FIELD_ID for f in fs):
                i = labels.index(TIMESCALES)
                assert fs[i + 1]['id'] == FIELD_ID, n['id']
    print(f'screens with Repair Timescales and Priority {len(screens)}, moved {moved}')


if __name__ == '__main__':
    main()
