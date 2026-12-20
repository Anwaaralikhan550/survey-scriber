"""Client file of 15 Dec 2026 ("Surveyscriber Edit 15 Dec.docx", items under "Valuation"): tree edits of the Valuation form.
Idempotent, can be run again. From the repo root:  python tool/valuation_tree/dec15_edits.py
  Notes          "Add 'Notes' to all sections in Property Inspection that do not currently have one": a Notes box
                 (id et_screen_notes) at the end of every Property Inspection screen that has no Notes box.
  Main Walls     "Remove wall thickness": the Thickness (mm) box goes (the sentence drops the thickness when none is typed; a survey
                 that has one typed still prints it).
  Chimney Stacks "Add removed chimney or pots": the Removed chimney or pots tick, its locations and the work carried out,
                 the same fields as the Inspection screen (ids unchanged, so the same rule words them).
Tree only: the engine prints the Notes (ValuationPhraseEngine.screenNotesField) and the removed-pots sentence (bank key
VB.activity_outside_property_chimney_removed_pots.E1L_REMOVED).
"""
import json
import re
import sys

sys.path.insert(0, 'tool/inspection_tree')
sys.path.insert(0, 'tool/valuation_tree')
from treeedit import Tree  # noqa: E402
from dec7_edits import drop  # noqa: E402

INSP = 'assets/property_inspection/inspection_tree.json'
VAL = 'assets/property_valuation/valuation_tree.json'
SECTION = 'property_inspection'
STACKS = 'activity_outside_property_stacks'
REMOVED_POTS_SCREEN = 'activity_outside_property_chimney_removed_pots'
NOTES_ID = 'et_screen_notes'
MAIN_WALLS = 'activity_outside_property_main_walls'


def screen_fields(t, screen):
    a, b = t.span(screen)
    return json.loads(t.raw[a:b])['fields']


def _fields_end(seg):
    """Index in [seg] of the ']' that closes the "fields" array of the screen object (a screen can have other keys after it)."""
    start = seg.index('"fields": [') + len('"fields": ')
    depth = 0
    in_str = False
    i = start
    while i < len(seg):
        c = seg[i]
        if in_str:
            if c == '\\':
                i += 1
            elif c == '"':
                in_str = False
        elif c == '"':
            in_str = True
        elif c == '[':
            depth += 1
        elif c == ']':
            depth -= 1
            if depth == 0:
                return i
        i += 1
    raise ValueError('fields array not closed')


def append_field(t, screen, obj):
    """Add [obj] as the last field of [screen], in the layout of the file."""
    a, b = t.span(screen)
    seg = t.raw[a:b]
    close = _fields_end(seg)
    before = seg[:close].rstrip()
    ls = seg.rfind(chr(10), 0, close) + 1
    bracket_indent = re.match(r'[ \t]*', seg[ls:]).group(0) if seg[ls:close].strip() == '' else None
    if bracket_indent is not None:
        ind = bracket_indent + '  '
        t.raw = t.raw[:a + len(before)] + ',' + t.nl + ind + t.render(obj, ind) + t.raw[a + len(before):]
    else:
        t.raw = t.raw[:a + len(before)] + ', ' + json.dumps(obj, ensure_ascii=False) + t.raw[a + len(before):]


def property_inspection_screens(t):
    tree = json.loads(t.raw)
    section = next(s for s in tree['sections'] if s['key'] == SECTION)
    return [n for n in section['nodes'] if n.get('type') == 'screen']


def e1_notes(t):
    for screen in property_inspection_screens(t):
        fields = screen['fields']
        if any((f.get('label') or '').strip().lower() == 'notes' for f in fields):
            continue
        if any(f['id'] == NOTES_ID for f in fields):
            continue
        append_field(t, screen['id'], {'id': NOTES_ID, 'label': 'Notes', 'type': 'text'})


def e2_removed_pots(t):
    if any(f['id'] == 'cb_Removed_pots' for f in screen_fields(t, STACKS)):
        return
    insp = Tree(INSP)
    src = insp.get(REMOVED_POTS_SCREEN)['fields']
    for f in src:
        if f['id'] in {x['id'] for x in screen_fields(t, STACKS)}:
            raise ValueError(f'{f["id"]} already on {STACKS}')
    after = 'actv_stack_number'
    for f in src:
        t.add_after(after, f)
        after = f['id']


def e3_wall_thickness(t):
    drop(t, MAIN_WALLS, ['et_thickness'])


def main():
    t = Tree(VAL)
    e3_wall_thickness(t)
    e2_removed_pots(t)
    e1_notes(t)
    t.save()
    tree = json.loads(t.raw)
    section = next(s for s in tree['sections'] if s['key'] == SECTION)
    shown = [n for n in section['nodes'] if n.get('type') == 'screen']
    with_notes = [n['id'] for n in shown if any((f.get('label') or '').strip().lower() == 'notes' for f in n['fields'])]
    print(f'{len(with_notes)} of {len(shown)} Property Inspection screens have a Notes box')


if __name__ == '__main__':
    main()
