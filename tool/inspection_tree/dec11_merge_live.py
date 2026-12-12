"""Merge the 11 Dec 2026 changes of the built-in Inspection bank into the LIVE bank without touching the client's own edits.

  python tool/inspection_tree/dec11_merge_live.py live_bank.json merged_bank.json [base_commit]

live_bank.json   the "bank" of GET /api/v1/config/phrase-bank/inspection_phrases (a flat {key: text} map), fetched right before the publish
base_commit      the repo commit whose bank was the last one published (default 63fdf47, 8 Dec 2026)

A key the batch changed or added is handled like this:
  absent on live                         added
  live text == the new text              nothing to do
  live text == the base text             updated (nobody edited it in the portal)
  live text differs from the base text   the client edited it: kept, unless the key carries her own wording of 11 Dec
                                         (tool/inspection_tree/dec11_risks_bank.json "set" and the Water Heating general comment),
                                         which is her newest word and replaces the older edit
Then the substring patches of tool/inspection_tree/dec11_live_patches.json are applied to the live text (typos of her own edits).
Prints a report; writes the merged bank.
"""
import json
import subprocess
import sys

BANK = 'assets/property_inspection/phrase_texts.json'
PATCHES = 'tool/inspection_tree/dec11_live_patches.json'
RISKS = 'tool/inspection_tree/dec11_risks_bank.json'
HER_WORDING = {'{G_WATER_HEATING}::{STANDARD_TEXT}'}

# Sentences the client edited under a key no screen of the app uses, while the key the app does use still has the older text
# (the same sentence is kept twice in the bank). Her edit is carried to the key that reaches the report, only when that key is
# still as it was built and the two have the same blanks. {used key: unused key she edited}
CARRY_OVER = {
    '{F_CEILINGS}::{F2_LATH_PLASTER}': '{F_CEILINGS}::{IF_LATH_AND_PLASTER_IS_SELECTED}',
    '{F_WALLS_AND_PARTITIONS}::{F3_LATH_PLASTER}': '{F_WALLS_AND_PARTITIONS}::{IF_LATH_AND_PLASTER_IS_SELECTED}',
    '{F_WOODWORK}::{F7_CREAKING_STAIRS}': '{F_WOOD_WORK}::{CREAKING_STAIRS}',
}


def main():
    live_path, out_path = sys.argv[1], sys.argv[2]
    base_commit = sys.argv[3] if len(sys.argv) > 3 else '63fdf47'
    live = json.load(open(live_path, encoding='utf8'))
    new = json.load(open(BANK, encoding='utf8'))
    old = json.loads(subprocess.check_output(['git', 'show', f'{base_commit}:{BANK}']).decode('utf8'))
    her = set(json.load(open(RISKS, encoding='utf8'))['set']) | HER_WORDING

    added, updated, same, kept, overridden = [], [], 0, [], []
    for key, text in new.items():
        if key in old and old[key] == text:
            continue  # not part of this batch
        if key not in live:
            live[key] = text
            added.append(key)
        elif live[key] == text:
            same += 1
        elif live[key] == old.get(key):
            live[key] = text
            updated.append(key)
        elif key in her:
            live[key] = text
            overridden.append(key)
        else:
            kept.append(key)

    patched, missed = [], []
    for p in json.load(open(PATCHES, encoding='utf8')):
        text = live.get(p['key'])
        if text is not None and p['old'] in text:
            live[p['key']] = text.replace(p['old'], p['new'], 1)
            patched.append(p['key'])
        else:
            missed.append(p['key'])

    carried, carry_skipped = [], []
    import re
    blanks = lambda t: sorted(set(re.findall(r'\{[A-Z0-9_]+\}', t)))
    for used, unused in CARRY_OVER.items():
        if used in live and unused in live and live[used] == old.get(used) and live[unused] != old.get(unused) and blanks(live[used]) == blanks(live[unused]):
            live[used] = live[unused]
            carried.append(used)
        else:
            carry_skipped.append(used)

    json.dump(live, open(out_path, 'w', encoding='utf8'), ensure_ascii=False)
    print(f'added {len(added)}, updated {len(updated)}, already equal {same}, replaced her older edit with her 11 Dec wording {len(overridden)}, kept her edit {len(kept)}')
    print(f'patched {len(patched)}, patch not needed {len(missed)}, edits carried to the key the app uses {len(carried)} (skipped {len(carry_skipped)})')
    for label, keys in (('ADDED', added), ('UPDATED', updated), ('OVERRIDDEN', overridden), ('KEPT (her edit)', kept), ('PATCHED', patched), ('PATCH NOT NEEDED', missed), ('CARRIED', carried), ('CARRY SKIPPED', carry_skipped)):
        for k in keys:
            print(f'  {label}: {k}')


if __name__ == '__main__':
    main()
