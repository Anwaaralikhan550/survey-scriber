"""The client's own edits of the live Inspection tree become part of the app's built-in tree (5 Dec 2026).

The client edits the Inspection form in the admin (labels such as "radiator(s)" become "radiator"); the edits are published as a
tree that says which built-in tree it was made from (`baseBundledVersion`). Phones use it only when that is their own built-in
tree, and the portal starts from the built-in tree when it is not (tool/phrase_portal/public/pages/tree-data.js). A new
built-in version (16, "Repair Timescales then Priority") would therefore drop her edits: they are written into the built-in tree
here, from the list of her edits in client_label_edits_2026-12-04.json (live tree v22, base 15, compared with the built-in
tree 15). Idempotent; from the repo root:  python tool/inspection_tree/dec5_client_labels.py [edits.json]
"""
import json
import re
import sys

sys.path.insert(0, 'tool/inspection_tree')
from treeedit import Tree  # noqa: E402

TREE = 'assets/property_inspection/inspection_tree.json'
EDITS = 'tool/inspection_tree/client_label_edits_2026-12-04.json'


def apply(t, edit):
    a, b = t.span(edit['screen'])
    body = t.raw[a:b]
    # a field's "label" follows its "id" in the tree's own layout
    pat = re.compile(r'("id": ' + re.escape(json.dumps(edit['field'])) + r',\r?\n\s*"label": )' + re.escape(json.dumps(edit['was'], ensure_ascii=False)))
    new = re.compile(r'("id": ' + re.escape(json.dumps(edit['field'])) + r',\r?\n\s*"label": )' + re.escape(json.dumps(edit['label'], ensure_ascii=False)))
    if new.search(body):
        return False
    hits = pat.findall(body)
    if len(hits) != 1:
        raise ValueError(f"{edit['screen']} / {edit['field']}: {len(hits)} places with the label {edit['was']!r}")
    body = pat.sub(lambda m: m.group(1) + json.dumps(edit['label'], ensure_ascii=False), body)
    t.raw = t.raw[:a] + body + t.raw[b:]
    return True


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else EDITS
    edits = json.load(open(path, encoding='utf8'))
    t = Tree(TREE)
    changed = sum(1 for e in edits if apply(t, e))
    tree = json.loads(t.raw)
    labels = {(n['id'], f['id']): f['label'] for s in tree['sections'] for n in s['nodes'] for f in n.get('fields', [])}
    for e in edits:
        assert labels[(e['screen'], e['field'])] == e['label'], e
    t.save()
    print(f'edits {len(edits)}, changed now {changed}')


if __name__ == '__main__':
    main()
