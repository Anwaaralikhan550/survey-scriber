"""Semantic diff of two form trees: nodes by id, fields by (node id, field id). Usage: treediff.py A.json B.json
Prints what B changed against A: sections (title), nodes added / removed / changed properties, fields added / removed / changed."""
import json
import sys


def load(p):
    return json.load(open(p, encoding='utf8'))


def flat(tree):
    sections, nodes, fields = {}, {}, {}
    for si, s in enumerate(tree['sections']):
        sections[s['key']] = {k: v for k, v in s.items() if k != 'nodes'}
        for n in s['nodes']:
            nodes[n['id']] = {k: v for k, v in n.items() if k != 'fields'} | {'_section': s['key']}
            for f in n.get('fields', []):
                fields[(n['id'], f['id'])] = f
    return sections, nodes, fields


def changed(a, b):
    out = {}
    for k in set(a) | set(b):
        if a.get(k) != b.get(k):
            out[k] = (a.get(k), b.get(k))
    return out


def diff(a, b):
    sa, na, fa = flat(a)
    sb, nb, fb = flat(b)
    res = {'sections': {}, 'nodes+': [], 'nodes-': [], 'nodes~': {}, 'fields+': [], 'fields-': [], 'fields~': {}}
    for k in sb:
        if k in sa and changed(sa[k], sb[k]):
            res['sections'][k] = changed(sa[k], sb[k])
    for k in nb:
        if k not in na:
            res['nodes+'].append(k)
        elif changed(na[k], nb[k]):
            res['nodes~'][k] = changed(na[k], nb[k])
    res['nodes-'] = [k for k in na if k not in nb]
    for k in fb:
        if k not in fa:
            res['fields+'].append(k)
        elif fa[k] != fb[k]:
            res['fields~'][k] = changed(fa[k], fb[k])
    res['fields-'] = [k for k in fa if k not in fb]
    return res


def show(res, label, limit=400):
    print('=====', label)
    print('sections changed:', json.dumps(res['sections'], ensure_ascii=False)[:limit])
    print('nodes added', len(res['nodes+']), res['nodes+'][:10])
    print('nodes removed', len(res['nodes-']), res['nodes-'][:10])
    print('nodes changed', len(res['nodes~']))
    for k, v in list(res['nodes~'].items())[:12]:
        print('   ', k, json.dumps(v, ensure_ascii=False)[:200])
    print('fields added', len(res['fields+']), res['fields+'][:12])
    print('fields removed', len(res['fields-']), res['fields-'][:8])
    print('fields changed', len(res['fields~']))
    for k, v in list(res['fields~'].items())[:14]:
        print('   ', k, json.dumps(v, ensure_ascii=False)[:180])


if __name__ == '__main__':
    show(diff(load(sys.argv[1]), load(sys.argv[2])), f'{sys.argv[1]} -> {sys.argv[2]}')
