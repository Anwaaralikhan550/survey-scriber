"""Client file "Surveyscriber Edit 11 Dec (1).docx" (12 Dec 2026): two more points on About Property. Idempotent; from the repo root:
  python tool/inspection_tree/dec12_edits.py

1. Facilities and Local Environment go to the bottom of About Property (after Road and Noisy Area).
2. Local Environment loses the ticks that Noisy Area already has: Railway line, Busy road, Commercial premises, Industrial premises,
   Public house, School. Only the form changes: the sentence rules keep the ids, so a survey saved with one of them still prints it.
"""
import json
import re
import sys

sys.path.insert(0, 'tool/inspection_tree')
from treeedit import Tree  # noqa: E402

TREE = 'assets/property_inspection/inspection_tree.json'
REMOVE = [
    'a4_lenv_0_railway_line',
    'a4_lenv_0_busy_road',
    'a4_lenv_0_commercial_premises',
    'a4_lenv_0_industrial_premises',
    'a4_lenv_0_public_house',
    'a4_lenv_0_school',
]
# new order: id -> order value (the tree lists the screens in this order too)
ORDER = [
    ('activity_property_private_road', 24),
    ('activity_property_is_noisy_area', 26),
    ('activity_property_facelities', 28),
    ('activity_property_local_environment', 30),
]


def main():
    t = Tree(TREE)
    # 1. put the four objects in the new order (the text between two neighbours is the same, so only the objects move)
    spans = {oid: t.span(oid) for oid, _ in ORDER}
    first = min(a for a, _ in spans.values())
    last = max(b for _, b in spans.values())
    old = sorted(spans, key=lambda k: spans[k][0])
    want = [oid for oid, _ in ORDER]
    if old != want:
        if [spans[o][0] for o in old] != sorted(spans[o][0] for o in old) or last - first > 20000 * 4:
            raise SystemExit('unexpected layout')
        gap = t.raw[spans[old[0]][1]:spans[old[1]][0]]
        for a, b in zip(old, old[1:]):
            if t.raw[spans[a][1]:spans[b][0]] != gap:
                raise SystemExit('the screens are not in one run')
        text = {o: t.raw[spans[o][0]:spans[o][1]] for o in old}
        t.raw = t.raw[:first] + gap.join(text[o] for o in want) + t.raw[last:]
    for oid, order in ORDER:
        t.set(oid, 'order', order)
    # her own live edit of 12 Dec (form v51): the typo "Property Location density" is now the title "Property Location"
    t.set('activity_property_location', 'title', 'Property Location')
    # 2. the six ticks
    for fid in REMOVE:
        if re.search(r'^[ \t]*"id": "' + re.escape(fid) + r'",?\r?$', t.raw, flags=re.M):
            t.remove(fid)
    t.save()
    tree = json.loads(t.raw)
    about = [s for s in tree['sections'] if s['title'] == 'About Property'][0]['nodes']
    print([(n['id'], n['order']) for n in about][-6:])
    env = [n for n in about if n['id'] == 'activity_property_local_environment'][0]
    print([f['label'] for f in env['fields']])


if __name__ == '__main__':
    main()
