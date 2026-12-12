"""Client file "Surveyscriber Edit 11 Dec.docx" (11 Dec 2026): sentences of the built-in Inspection bank (assets/property_inspection/phrase_texts.json).
Idempotent; from the repo root:  python tool/inspection_tree/dec11_bank.py

ADD   keys that are new (the new ticks of the form), her wording.
SET   whole new text of keys that exist (her revised wording).
The file keeps its own line endings; a key is replaced or added by text, so every other byte stays.
The live bank is merged with the same lists by tool/inspection_tree/dec11_merge_live.py (her portal edits are never overwritten).
"""
import json
import sys

P = 'assets/property_inspection/phrase_texts.json'
BACKSLASH = chr(92)

ADD = {
    '{D_LOCATION}::{A4_LENV_NONE}':
        'There are no known or apparent adverse features of the location, and I am not aware of any adverse features that will materially affect the subject property.',
    '{D_CONSTRUCTION}::{A3_NO_OTHER_SERVICES}':
        'There are no other services or energy sources connected to the property at the time of my inspection.',
    '{F_WALLS_AND_PARTITIONS}::{F3_ALTERATION_LOCATION}':
        'The altered wall is in the {IA_ALT_LOCATIONS}.',
    '{F_WALLS_AND_PARTITIONS}::{F3_DEFECT_LOCATION}':
        'The defect location is in the {IA_DEF_LOCATIONS}.',
    '{G_WATER_HEATING}::{G5_HOT_WATER_AVAILABLE}':
        'Hot water availability: Hot water was running and available during my inspection.',
    '{G_WATER_HEATING}::{G5_HOT_WATER_NOT_AVAILABLE}':
        'Hot water availability: Hot water was not running or available during my inspection because {G5_UNAVAILABLE_REASON}.',
    '{G_WATER_HEATING}::{G5_SERVICE_REPORTS}':
        'Service reports not inspected: No current service history was available for review. Accessible hot-water pipework was visually inspected where exposed. '
        'The distribution pipework appeared to comprise copper/plastic components. Concealed pipework, insulation and the full distribution arrangement could not be inspected. '
        'It is recommended that a competent services engineer be instructed to test the system and carry out any repairs as found necessary.',
    '{F_OTHER}::{FLAT_MANAGEMENT}':
        'You should ask the management company whether any repairs to the communal or shared areas have been carried out previously or are currently proposed. '
        'Your legal adviser should confirm responsibility for repairs to the communal areas with the management company and ensure that an adequate sinking or reserve fund is in place '
        'to meet the cost of future repairs or replacement, should the need arise. This may help reduce the risk of unexpected repair costs or increases in the service charge.',
}

SET = {
    # Parking: the label of the kinds sentence (her Grounds sample says "Parking:")
    '{D_GROUND}::{A4_PARKING_TYPE}': 'Parking: The property comes with {A4_PARKING_KINDS} parking.',
    # her wording of the General comment of Water Heating (two paragraphs, as the bank keeps them)
    '{G_WATER_HEATING}::{STANDARD_TEXT}':
        'The water heating installations were not tested, and I recommend a test prior to purchase commitment by an appropriately qualified person to be certain of the condition. '
        'All recommendations should be carried out.<br />\r\n<br />\r\n'
        'The Gas Safe, OFTEC or other registered engineer should leave appropriate documentation with the homeowner that identifies the type and extent of the work done. '
        'This should include all heating systems and appliances, for example, boilers, individual room heaters, all open fires, etc.',
}


def key_span(text, key):
    start = text.find('"' + key + '": "')
    if start < 0:
        return None
    i = start + len(key) + 5
    j = i
    while True:
        if text[j] == BACKSLASH:
            j += 2
            continue
        if text[j] == '"':
            return i, j
        j += 1


def encoded(value):
    """The value as it sits between the quotes of the bank file."""
    return json.dumps(value, ensure_ascii=False)[1:-1]


def main():
    raw = open(P, encoding='utf-8', newline='').read()
    nl = '\r\n' if '\r\n' in raw else '\n'
    added = set_ = 0
    for key, value in SET.items():
        span = key_span(raw, key)
        if span is None:
            sys.exit(f'ABORT key not found: {key}')
        new = encoded(value)
        if raw[span[0]:span[1]] != new:
            raw = raw[:span[0]] + new + raw[span[1]:]
            set_ += 1
    for key, value in ADD.items():
        if key_span(raw, key) is not None:
            continue
        end = raw.rstrip().rfind('}')
        body = raw[:end].rstrip()
        raw = f'{body},{nl}  "{key}": "{encoded(value)}"{nl}' + raw[end:]
        added += 1
    json.loads(raw)
    open(P, 'w', encoding='utf-8', newline='').write(raw)
    print(f'added {added}, replaced {set_}')


if __name__ == '__main__':
    main()
