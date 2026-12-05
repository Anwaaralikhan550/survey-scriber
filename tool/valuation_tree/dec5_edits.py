"""Client answers of 5 Dec 2026 ("Valuation Edit Dec3 (2).docx"): tree edits of the Valuation form.
Idempotent, can be run again. From the repo root:  python tool/valuation_tree/dec5_edits.py
  S1  Wall Tie Corrosion (answer 3, "No Remove") and Flashings (answer 4, "Remove the flashing") leave the form.
      Tree only: the engine, the bank and the answers of surveys that already hold them are not touched, so those surveys
      still print their sentences (the same way as the Heating boilers and the crossed-out screens of 4 Dec).
"""
import json
import re
import sys

sys.path.insert(0, 'tool/inspection_tree')
sys.path.insert(0, 'tool/valuation_tree')
from treeedit import Tree  # noqa: E402
from dec4_edits import VAL, drop_inline, ids  # noqa: E402

WALL_TIE = ['label_wall_tie', 'cb_wall_tie_corrosion', 'et_general_remarks_wall_tie']
FLASHINGS = ['label_flashings', 'cb_lead_fl', 'cb_zinc_fl', 'cb_mortar_fl', 'cb_capped_fl', 'cb_vented_fl', 'cb_other_429',
             'et_other_222', 'actv_condition_flashings', 'et_notes_flashings', 'et_general_remarks_flashings']


def s1(t):
    have = ids(t)
    for oid in WALL_TIE + FLASHINGS:
        if oid in have:
            drop_inline(t, oid)
    # the sub was the last in its screen: the field before it keeps a comma that no longer belongs there
    t.raw = re.sub(r',(\r?\n[ \t]*\])', r'\1', t.raw)
    json.loads(t.raw)  # still a valid tree
    left = ids(t) & set(WALL_TIE + FLASHINGS)
    if left:
        raise ValueError(f'still in the tree: {sorted(left)}')


def main():
    t = Tree(VAL)
    s1(t)
    t.save()
    print('ok')


if __name__ == '__main__':
    main()
