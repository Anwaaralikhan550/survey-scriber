"""Merge the repo's valuation bank into the live one without touching client edits (client file of 3 Dec 2026).
live_val_now.json = the live bank (fresh dump); the old repo bank = the repo bank the live bank was published from
(63ae0a2, v22); the new one is the repo bank now. A key is updated only when the live entry still equals the old
repo entry (nobody edited it in the portal). Run from the repo root."""
import json
import subprocess

D = 'tmp/client-edits-2026-12-04/'
live = json.load(open(D + 'live_val_now.json', encoding='utf8'))
old_raw = subprocess.check_output(['git', 'show', '63ae0a2:assets/property_valuation/phrase_texts.json'])
old = json.loads(old_raw.decode('utf8'))['templates']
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
live_only = [k for k in lt if k not in new]
print('added', len(added))
for k in added:
    print('  ADD', k)
print('updated', len(updated))
for k in updated:
    print('  UPD', k, '| retired', new[k].get('retired'), '|', (new[k].get('text') or '')[:50].replace('\n', ' '))
print('kept (edited on live)', len(kept), kept)
print('same', same, '| live-only keys', len(live_only))
json.dump(live, open(D + 'merged_val_bank.json', 'w', encoding='utf8'), ensure_ascii=False)
