"""Merge the repo's Valuation bank into the live one without touching client edits (client file of 11-12 Dec 2026).
Run from the repo root after saving the live bank as tmp/client-edits-2026-12-12-release/live_val_bank_v34.json (the "bank" of the served bank).
A key is updated only when the live entry still equals the entry of the repo bank it was published from (nobody edited it in the
portal); new keys are added. Writes tmp/client-edits-2026-12-12-release/merged_val_bank.json."""
import json
import subprocess

D = 'tmp/client-edits-2026-12-12-release/'
OLD_REF = '63fdf47'  # the repo commit whose Valuation bank was published as v34 (8 Dec 2026)

# ---- Valuation
live = json.load(open(D + 'live_val_bank_v34.json', encoding='utf8'))
old = json.loads(subprocess.check_output(['git', 'show', OLD_REF + ':assets/property_valuation/phrase_texts.json']).decode('utf8'))['templates']
new = json.load(open('assets/property_valuation/phrase_texts.json', encoding='utf8'))['templates']
lt = live['templates']


def norm(e):
    return (e.get('text'), sorted(e.get('allowedTokens', [])), bool(e.get('retired')), e.get('screenId'))


added, updated, kept, same = [], [], [], 0
for k, v in new.items():
    if k not in lt:
        lt[k] = v
        added.append(k)
    elif norm(lt[k]) == norm(v):
        same += 1
    elif k in old and lt[k].get('text') == old[k].get('text'):
        lt[k] = v
        updated.append(k)
    else:
        kept.append(k)
print('VALUATION added', len(added), added)
print('  updated', len(updated))
for k in updated:
    print('  UPD', k, '|', (new[k].get('text') or '')[:90])
print('  kept (edited on live)', len(kept), kept)
print('  same', same, '| live-only keys', len([k for k in lt if k not in new]))
json.dump(live, open(D + 'merged_val_bank.json', 'w', encoding='utf8'), ensure_ascii=False)
