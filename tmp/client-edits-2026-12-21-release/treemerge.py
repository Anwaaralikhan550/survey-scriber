"""Applies our change of a form tree (OLD -> NEW, the two built-in versions) to the live tree, keeping the client's own edits.
Usage: treemerge.py OLD.json NEW.json LIVE.json OUT.json BASE_VERSION
Checks: the result differs from LIVE by exactly our change, and from NEW by exactly the client's change (OLD -> LIVE)."""
import copy
import json
import sys

sys.path.insert(0, __file__.rsplit('\\', 1)[0].rsplit('/', 1)[0])
from treediff import diff, flat, load  # noqa: E402


def merge(old, new, live, base):
    out = copy.deepcopy(live)
    d = diff(old, new)
    conflicts = []
    sec = {s['key']: s for s in out['sections']}
    nodes = {n['id']: n for s in out['sections'] for n in s['nodes']}
    _, old_nodes, old_fields = flat(old)
    new_secs, new_nodes, new_fields = flat(new)
    if d['nodes+'] or d['nodes-']:
        raise SystemExit('node additions/removals are not handled: %s %s' % (d['nodes+'], d['nodes-']))
    for key, ch in d['sections'].items():
        for prop, (a, b) in ch.items():
            if sec[key].get(prop) != a:
                conflicts.append(('section', key, prop, sec[key].get(prop), a))
            sec[key][prop] = b
    for nid, ch in d['nodes~'].items():
        for prop, (a, b) in ch.items():
            if prop == '_section':
                continue
            if nodes[nid].get(prop) != a:
                conflicts.append(('node', nid, prop, nodes[nid].get(prop), a))
            if b is None:
                nodes[nid].pop(prop, None)
            else:
                nodes[nid][prop] = b
    for (nid, fid), ch in d['fields~'].items():
        f = next(x for x in nodes[nid]['fields'] if x['id'] == fid)
        for prop, (a, b) in ch.items():
            if f.get(prop) != a:
                conflicts.append(('field', nid, fid, prop, f.get(prop), a))
            if b is None:
                f.pop(prop, None)
            else:
                f[prop] = b
    for nid, fid in d['fields-']:
        nodes[nid]['fields'] = [x for x in nodes[nid]['fields'] if x['id'] != fid]
    # added fields: after the same predecessor as in the new tree (the nearest one that still exists in the live node)
    new_order = {n['id']: [f['id'] for f in n.get('fields', [])] for s in new['sections'] for n in s['nodes']}
    for nid, fid in d['fields+']:
        order = new_order[nid]
        live_ids = [x['id'] for x in nodes[nid]['fields']]
        at = 0
        for prev in reversed(order[:order.index(fid)]):
            if prev in live_ids:
                at = live_ids.index(prev) + 1
                break
        nodes[nid]['fields'].insert(at, copy.deepcopy(new_fields[(nid, fid)]))
    out['baseBundledVersion'] = base
    return out, conflicts


def _plain(x):
    if isinstance(x, dict):
        return {str(k): _plain(v) for k, v in x.items()}
    if isinstance(x, (list, tuple)):
        items = [_plain(v) for v in x]
        return sorted(items, key=lambda i: json.dumps(i, sort_keys=True, default=str)) if x and isinstance(x[0], tuple) else items
    return x


def norm(res):
    return json.dumps(_plain(res), sort_keys=True, ensure_ascii=False, default=str)


if __name__ == '__main__':
    old, new, live = load(sys.argv[1]), load(sys.argv[2]), load(sys.argv[3])
    merged, conflicts = merge(old, new, live, int(sys.argv[5]))
    print('conflicts:', conflicts)
    ours = diff(old, new)
    check1 = diff(live, merged)
    check2 = diff(new, merged)
    hers = diff(old, live)
    ok1 = norm({k: v for k, v in check1.items()}) == norm({k: v for k, v in ours.items()})
    ok2 = norm(check2) == norm(hers)
    print('live -> merged equals our change (old -> new):', ok1)
    print('new -> merged equals the client edits (old -> live):', ok2)
    if not ok1:
        print(' ours', norm(ours)[:600]); print(' got ', norm(check1)[:600])
    if not ok2:
        print(' hers', norm(hers)[:600]); print(' got ', norm(check2)[:600])
    if ok1 and ok2 and not conflicts:
        json.dump(merged, open(sys.argv[4], 'w', encoding='utf8'), ensure_ascii=False, separators=(',', ':'))
        print('written', sys.argv[4], len(json.dumps(merged)))
    else:
        raise SystemExit('NOT written')
