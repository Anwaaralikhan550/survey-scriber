"""Edit helper for assets/property_valuation/phrase_texts.json (the Valuation phrase bank).

    from bankkeys import add
    add([('VB.condition.GOOD_1', 'condition', '{SUBJECT} {IS_ARE} considered good.')])

Keys of the bank-driven sentences are VB.<screenId>.<SUB>. A key already present is left alone unless replace=True.
The file keeps its layout (2-space JSON, LF)."""
import json
import re
import sys

BANK = 'E:/survey-scriber/assets/property_valuation/phrase_texts.json'
TOKEN = re.compile(r'\{[A-Za-z0-9_]+\}')


def load():
    with open(BANK, encoding='utf8', newline='') as f:
        return json.load(f)


def save(bank):
    with open(BANK, 'w', encoding='utf8', newline='') as f:
        f.write(json.dumps(bank, indent=2, ensure_ascii=False) + '\n')


def add(entries, replace=False):
    bank = load()
    templates = bank['templates']
    changed = 0
    for key, screen, text in entries:
        if key in templates and not replace:
            if templates[key]['text'] != text:
                print('KEPT (different text already there):', key)
            continue
        templates[key] = {'screenId': screen, 'text': text, 'allowedTokens': sorted(set(TOKEN.findall(text)))}
        changed += 1
    save(bank)
    print('added/replaced', changed, 'of', len(entries), '- templates now', len(templates))


def retire(keys):
    bank = load()
    for k in keys:
        bank['templates'][k]['retired'] = True
    save(bank)


if __name__ == '__main__':
    b = load()
    before = open(BANK, encoding='utf8', newline='').read()
    save(b)
    after = open(BANK, encoding='utf8', newline='').read()
    print('round trip identical:', before == after)
