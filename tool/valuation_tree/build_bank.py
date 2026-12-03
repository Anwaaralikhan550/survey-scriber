"""Writes the Valuation bank keys of the imported Inspection screens (client file 'Inspection for Valuation', 29 Nov 2026).

One key per Inspection rule on an imported screen: VB.<screen>.<RULE_ID>. The text is the client's sentence from
client_sentences.py; rules the client file does not mention get an empty text (switched off, the portal can switch them
on). The old keys of the Valuation screens the imported ones replace are marked retired. Idempotent. From the repo root:
    python tool/valuation_tree/build_bank.py
Needs tmp/client-edits-2026-11-30/inspection_rules.json (the dump of kVerbatimRules; see tool/valuation_tree/README).
"""
import json
import re
import sys

sys.path.insert(0, 'tool/valuation_tree')
from client_sentences import COPY_INSPECTION, GENERAL_DETAILS, RETIRED_RULES, S  # noqa: E402
from import_inspection import GENERAL_NOT_IMPORTED, REPLACED  # noqa: E402

NOT_IMPORTED = {sid for sid, _ in GENERAL_NOT_IMPORTED}

BANK = 'assets/property_valuation/phrase_texts.json'
INSP_BANK = 'assets/property_inspection/phrase_texts.json'
RULES = 'tmp/client-edits-2026-11-30/inspection_rules.json'
SCREENS = 'lib/features/property_valuation/domain/valuation_inspection_screens.dart'


def main():
    imported = set(re.findall(r"^  '([a-z0-9_]+)',$", open(SCREENS, encoding='utf8').read(), flags=re.M))
    rules = [r for r in json.load(open(RULES, encoding='utf8')) if r['screen'] in imported]
    insp = json.load(open(INSP_BANK, encoding='utf8'))
    with open(BANK, encoding='utf8', newline='') as f:
        raw = f.read()
    nl = '\r\n' if '\r\n' in raw else '\n'
    bank = json.loads(raw)
    t = bank['templates']
    missing = [k for k in S if k not in {r['id'] for r in rules}]
    assert not missing, f'client sentences for unknown rules: {missing}'
    for k, v in list(t.items()):
        if k.startswith('VB.') and v.get('screenId') in REPLACED:
            v['retired'] = True
    for k in [k for k, v in t.items() if k.startswith('VB.') and v.get('screenId') in NOT_IMPORTED]:
        del t[k]
    for k, text in GENERAL_DETAILS.items():
        used = set(re.findall(r'\{[A-Za-z0-9_]+\}', text))
        if k in t:
            allowed = set(t[k].get('allowedTokens', []))
            assert used <= allowed or not allowed and not used, f'{k}: {used - allowed}'
            t[k]['text'] = text
        else:
            t[k] = {'screenId': k.split('.')[1], 'text': text, 'allowedTokens': sorted(used)}
    # Keys the engine no longer asks for (the live bank keeps them for the phones that still do)
    for k in ('VB.general_details.AT_INSPECTION', 'VB.general_details.AT_INSPECTION_STATUS',
              'VB.general_details.AT_INSPECTION_FINISHES', 'VB.general_details.AT_INSPECTION_CARPETED',
              'VB.accommodation_summary.OUTBUILDINGS', 'VB.accommodation_summary.OUTBUILDINGS_DESC',
              'VB.accommodation_summary.OUTBUILDINGS_INSPECTED', 'VB.accommodation_summary.GARDEN_INSPECTED'):
        t.pop(k, None)
    n_text = 0
    for r in rules:
        key = f"VB.{r['screen']}.{r['id'].upper()}"
        if r['id'] in RETIRED_RULES:
            t[key]['retired'] = True  # text kept for the phones that still ask for it
            continue
        if r['id'] in S:
            text = S[r['id']]
        elif r['id'] in COPY_INSPECTION:
            text = insp[f"{r['master']}::{r['sub']}"]
        else:
            text = ''
        allowed = sorted({tok['token'] for tok in r['tokens']})
        used = set(re.findall(r'\{[A-Za-z0-9_]+\}', text))
        assert used <= set(allowed), f'{r["id"]}: text uses {used - set(allowed)}'
        t[key] = {'screenId': r['screen'], 'text': text, 'allowedTokens': allowed}
        n_text += bool(text)
    out = json.dumps(bank, indent=2, ensure_ascii=False)
    with open(BANK, 'w', encoding='utf8', newline='') as f:
        f.write(out.replace('\n', nl) + (nl if raw.endswith('\n') else ''))
    print(f'{len(rules)} rule keys written, {n_text} with the client wording, {len(rules) - n_text} switched off')


if __name__ == '__main__':
    main()
