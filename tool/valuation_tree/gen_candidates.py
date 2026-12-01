"""Candidate Valuation sentences for the client's file: each line matched to an Inspection rule; slash lists matched to its tokens."""
import json, re, sys
from rapidfuzz import fuzz, process

rules = json.load(open('tmp/client-edits-2026-11-30/inspection_rules.json', encoding='utf8'))
lines = [l.rstrip() for l in open('tmp/client-edits-2026-11-30/valuation_client.txt', encoding='utf8', errors='replace')]
start = next(i for i, l in enumerate(lines) if l == 'Party Disclosure')
end = next(i for i, l in enumerate(lines) if l.startswith('Condition and Restrictions'))
doc = [l.strip() for l in lines[start:end] if len(l.strip()) > 25 and not l.strip().startswith('.')]
IMPORTED = set(re.findall(r"\('([a-z0-9_]+)', (?:None|'[^']*')\)", open('tool/valuation_tree/import_inspection.py', encoding='utf8').read()))
cands = [r for r in rules if r['screen'] in IMPORTED]
def norm(s): return re.sub(r'[^a-z0-9 ]', '', s.lower().replace('-', ' '))
def groups(l):
    return [m for m in re.finditer(r"[\w\-()]+(?: [\w\-()]+){0,4}(?:/ ?[\w\-()]+(?: [\w\-()]+){0,4})+", l)]
out = []
for l in doc:
    stem = re.sub(r"/[^ ,.]+(?:/[^ ,.]+)*", '', l)
    best = None; bs = 0
    for r in cands:
        ref = r['pdf'] or ''
        s = fuzz.token_set_ratio(stem, ref) if ref else 0
        if s > bs: bs, best = s, r
    print(f"\n{bs:3.0f} | {l[:110]}")
    if not best: continue
    print(f"      rule {best['id']} on {best['screen']}  tokens: {[t['token'] for t in best['tokens']]}")
