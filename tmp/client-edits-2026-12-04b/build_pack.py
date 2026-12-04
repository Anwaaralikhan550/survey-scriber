"""Proof pack for "Valuation Edit Dec3 (1).docx": one page per point, the client's marked picture(s) beside what the app shows now.
  python tmp/client-edits-2026-12-04b/build_pack.py
Output: tmp/client-edits-2026-12-04b/Proof-Pack-Valuation-Edit-Dec3.pdf
"""
import os
import sys

import fitz
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PROOF = os.path.join(HERE, 'proof')
REPORT = os.path.join(HERE, 'report')
CLIENT = 'C:/Users/DELL/AppData/Local/Temp/claude/C--Users-DELL--claude/cbb88d3d-2ca7-4db8-b434-9a4f047ceffa/scratchpad/docx_media/word/media'
OUT = os.path.join(HERE, 'Proof-Pack-Valuation-Edit-Dec3.pdf')

PW, PH = 1700, 1000
MARGIN = 36
NAVY = (0.14, 0.34, 0.42)
GREY = (0.35, 0.35, 0.35)

c = lambda n: os.path.join(CLIENT, n)
p = lambda n: os.path.join(PROOF, n)
r = lambda n: os.path.join(REPORT, n)

# (title, what the client asked, [client pictures], [(our picture, caption)])
PAGES = [
    ('1. Where is the computer icon for the remote edit link?',
     'Client: "Where is the computer icon for remote edit link?" (the export-finished dialog and the export sheet).',
     [c('image1.jpeg'), c('image2.jpeg')],
     [(p('D01_export_dialog_edit_on_computer_inspection.png'), 'Inspection: the finished-export dialog now has "Edit on a computer"'),
      (p('D02_export_dialog_edit_on_computer_valuation.png'), 'Valuation: the same button')]),
    ('2. Purchase Information is now Valuation; Purchase Price is now Valuation amount',
     'Client: "Replace Purchase Information with Valuation & Purchase Price with Valuation amount." The amount prints without pence.',
     [c('image3.png')],
     [(p('V01_valuation_screen.png'), 'Valuation screen: "Valuation" and "Valuation amount"'),
      (p('V01b_valuation_preview_no_pence.png'), 'The sentence: £635,000 (Six Hundred and Thirty Five Thousand Pounds)')]),
    ('3. Leave only Reinstatement',
     'Client: "Leave only Reinstatement" (Value of Share, Share %, After Works Value, Retention, Suitable Security and the rest are gone).',
     [c('image4.png')],
     [(p('V01c_valuation_reinstatement.png'), 'Valuation screen: Reinstatement, Reinstatement Value, Higher Reinstatement Value')]),
    ('4. Inspection notes is now Valuation Analysis and Comments (300 words)',
     'Client: "Valuation Analysis and Comments (300 words)". The 300 words is in the name only, no limit.',
     [c('image5.png')],
     [(p('V02_analysis_and_comments.png'), 'The screen and its field')]),
    ('5. Outside Limitations: two options cancelled',
     'Client: struck "health and safety considerations" and "Binoculars / nothing opened up".',
     [c('image6.png')],
     [(p('V03_outside_limitations.png'), 'Outside Limitations: both options are gone')]),
    ('6. The Condition is part of Chimney Stacks (not a separate screen)',
     'Client: "The condition should be added to chimney and not separated" and "Move the two highlighted into Chimney stack".',
     [c('image7.png'), c('image8.png')],
     [(p('V04_chimney_stacks_top.png'), 'Chimney Stacks'),
      (p('V04b_chimney_stacks_condition.png'), 'Condition and No repair needed are inside it'),
      (p('V04c_chimney_stacks_preview.png'), 'One preview: description and condition')]),
    ('7. Roof Covering is one section: Pitched / Mansard / Other are Roof Types, with Flat Roof',
     'Client: "Pitched/Mansard/Other are Roof Types and should be added to Roof Covering ... (Roof Covering is only one section)".',
     [],
     [(p('V05_roof_covering_types.png'), 'Roof type: Pitched / Mansard / Other'),
      (p('V05b_roof_covering_flat_roof.png'), 'Flat Roof inside the same screen'),
      (p('V05c_roof_covering_flashings.png'), 'Flashings inside the same screen'),
      (p('V05d_roof_covering_preview.png'), 'One preview for Roof Covering')]),
    ('8. Main Walls: all the sections are subs of one section',
     'Client: "Move all the sections as subs into one section - Main Walls" (wall type list, Cladding, EWS1, Damp, Movements, Nearby Tree, Wall Tie Corrosion).',
     [c('image9.png'), c('image10.png')],
     [(p('V06_main_walls_top.png'), 'Main Walls: construction type list'),
      (p('V06b_main_walls_cladding.png'), 'Sub: Cladding'),
      (p('V06c_main_walls_wall_tie.png'), 'Sub: Wall Tie Corrosion'),
      (p('V06d_main_walls_preview.png'), 'One preview for Main Walls')]),
    ('9. Flashings go into Roof Covering; DPC and Sub Floor Vents go into Floor',
     'Client: "Move flashing as sub into roof covering / Move DPC and Subfloor Vents into Floor as subs."',
     [c('image11.png')],
     [(p('V05c_roof_covering_flashings.png'), 'Roof Covering: Flashings sub'),
      (p('V07_floor_top.png'), 'Floor'),
      (p('V07b_floor_dpc.png'), 'Sub: Damp Proof Course'),
      (p('V07c_floor_sub_floor_vents.png'), 'Sub: Sub Floor Vents')]),
    ('10. Cancelled sections (already in Accommodation)',
     'Client: "Cancelled sections already in accommodation" (Garage, Outbuildings, Site / Boundaries, Chimney Breasts, Bathroom, Timber Defects, Smoke Detectors).',
     [c('image12.png')],
     [(p('V10_list_outside.png'), 'Outside Property: no Garage, Outbuildings, Site / Boundaries'),
      (p('V10_list_inside.png'), 'Inside Property: no Chimney Breasts, Bathroom, Timber Defects, Smoke Detectors')]),
    ('11. Wood Boring and Timber Decay are subs of Roof Structure',
     'Client: "Move wood and timber into Roof Structure as subs".',
     [c('image13.png')],
     [(p('V08_roof_structure_top.png'), 'Roof Structure'),
      (p('V08b_roof_structure_timber_decay.png'), 'Sub: Timber Decay')]),
    ('12. Internal Decorations and Damp are subs of Walls and Partitions',
     'Client: "Move internal decorations and damp into Walls and Partitions".',
     [c('image14.png')],
     [(p('V09_walls_and_partitions_top.png'), 'Walls and Partitions'),
      (p('V09b_walls_and_partitions_decorations.png'), 'Sub: Internal Decorations'),
      (p('V09c_walls_and_partitions_damp.png'), 'Sub: Damp')]),
    ('13. Answers of 3 Dec: Heating boilers and Gas "Meter"',
     'Client: sealed boiler system and electrical boiler out of the Heating list; the gas option reads "Meter".',
     [],
     [(p('V11_heating_options.png'), 'Heating: the client\'s boiler list'),
      (p('V12_gas_meter.png'), 'Gas: Meter / Meter not found')]),
    ('14. New: singular and plural, in the app (Inspection)',
     'Client: "The bathroom(s) is/are ..." should read "The bathroom is ..." or "The bathrooms are ...". Done where the answers say how many (Number of stacks, ticked places).',
     [],
     [(p('N06_stacks_one.png'), 'Number of stacks = One'),
      (p('N07_stacks_two.png'), 'Number of stacks = Two'),
      (p('N08_consumer_unit_one_place.png'), 'Consumer unit: one place'),
      (p('N09_consumer_unit_two_places.png'), 'Consumer unit: two places')]),
    ('15. New: Recommended Action / Priority on every repair screen (Inspection)',
     'Client: "Recommended Action / Priority (to be added to all repair elements sections)": Immediate, Urgent, Short-term, Planned, Monitor, Investigate.',
     [],
     [(p('N01_priority_dropdown_options.png'), 'The six words, in the client\'s order'),
      (p('N02_flashing_priority_urgent_preview.png'), 'Flashing: Urgent prints one line'),
      (p('N03_repair_windows_priority_short_term.png'), 'Repair windows: sentence, then the priority line'),
      (p('N04_repair_tiles_timescale_and_priority.png'), 'Repair Tiles: next to the old Repair Timescales'),
      (p('N05_no_priority_no_line.png'), 'No priority chosen: no line')]),
]

# report pages (made from the real PDF with report_pages.py), appended after the screens
REPORT_PAGES = [
    ('R1. The real Valuation report (PDF): amount without pence, merged screens, consumer unit by number of places', 'valuation_pages.txt'),
    ('R2. The real Inspection report (PDF): singular / plural sentences and the priority lines', 'inspection_pages.txt'),
]


def fit(images, avail_w, avail_h, gap=24):
    sizes = []
    for f in images:
        with Image.open(f) as im:
            sizes.append(im.size)
    if not sizes:
        return []
    h = avail_h
    total = sum(w / hh * h for w, hh in sizes) + gap * (len(sizes) - 1)
    if total > avail_w:
        h = h * (avail_w - gap * (len(sizes) - 1)) / (total - gap * (len(sizes) - 1))
    return [(w / hh * h, h) for w, hh in sizes]


def add_page(doc, title, ask, client, ours):
    page = doc.new_page(width=PW, height=PH)
    page.insert_text((MARGIN, MARGIN + 18), title, fontsize=22, fontname='helv', color=NAVY)
    page.insert_textbox(fitz.Rect(MARGIN, MARGIN + 30, PW - MARGIN, MARGIN + 80), ask, fontsize=12, fontname='helv', color=GREY)
    top = MARGIN + 100
    label_h = 18
    cap_h = 28
    avail_h = PH - top - MARGIN - label_h - cap_h
    imgs = [f for f in client if os.path.exists(f)] + [f for f, _ in ours if os.path.exists(f)]
    missing = [f for f in client + [o for o, _ in ours] if not os.path.exists(f)]
    for m in missing:
        print('MISSING', m)
    nc = len([f for f in client if os.path.exists(f)])
    gap_between = 60 if nc and ours else 0
    avail_w = PW - 2 * MARGIN - gap_between
    dims = fit(imgs, avail_w, avail_h)
    x = MARGIN
    captions = {f: cap for f, cap in ours}
    for i, f in enumerate(imgs):
        w, h = dims[i]
        if i == 0 and nc:
            page.insert_text((x, top + 12), "Client's marked picture" + ('s' if nc > 1 else ''), fontsize=11, fontname='helv', color=GREY)
        if i == nc:
            if nc:
                x += gap_between
            page.insert_text((x, top + 12), 'In the app now', fontsize=11, fontname='helv', color=NAVY)
        rect = fitz.Rect(x, top + label_h, x + w, top + label_h + h)
        page.insert_image(rect, filename=f, keep_proportion=True)
        page.draw_rect(rect, color=(0.8, 0.8, 0.8), width=0.5)
        cap = captions.get(f)
        if cap:
            page.insert_textbox(fitz.Rect(x, top + label_h + h + 4, x + max(w, 120), top + label_h + h + cap_h + 20), cap, fontsize=9, fontname='helv', color=GREY)
        x += w + 24


def main():
    doc = fitz.open()
    cover = doc.new_page(width=PW, height=PH)
    cover.insert_text((MARGIN, 140), 'Valuation Edit Dec3 (1).docx', fontsize=40, fontname='helv', color=NAVY)
    cover.insert_text((MARGIN, 190), 'Proof of every point, on the final build', fontsize=22, fontname='helv', color=GREY)
    lines = [
        'Each page: what the client marked or wrote, and what the app shows now (the real app, run in a browser against a test backend).',
        'Pages 1-13: the 11 marked points and the 8 answers of 3 Dec. Pages 14-15: the two new items of this file.',
        'R pages: the real PDF reports.',
        '',
        'Not covered by pictures: the app on a phone (no device here), the live server.',
    ]
    for i, l in enumerate(lines):
        cover.insert_text((MARGIN, 260 + i * 28), l, fontsize=14, fontname='helv', color=(0.2, 0.2, 0.2))
    for title, ask, client, ours in PAGES:
        add_page(doc, title, ask, client, ours)
    for title, listing in REPORT_PAGES:
        lst = os.path.join(REPORT, listing)
        if not os.path.exists(lst):
            print('MISSING report list', lst)
            continue
        files = [os.path.join(REPORT, ln.strip().split('|')[0]) for ln in open(lst, encoding='utf8') if ln.strip()]
        caps = [ln.strip().split('|')[1] if '|' in ln else '' for ln in open(lst, encoding='utf8') if ln.strip()]
        add_page(doc, title, 'The report generated by the app itself (PDF), pages cut from it.', [], list(zip(files, caps)))
    doc.save(OUT, garbage=4, deflate=True, deflate_images=True, deflate_fonts=True)
    print('saved', OUT, 'pages', len(doc))


if __name__ == '__main__':
    sys.exit(main())
