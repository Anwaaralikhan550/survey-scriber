"""Proof pack for the client message of 7 Dec 2026: one page per point, the client's words above, what the app shows now below.
python tmp/client-edits-2026-12-07/build_pack7.py      Output: tmp/client-edits-2026-12-07/Proof-Pack-Valuation-7-Dec.pdf
"""
import os
import sys

import fitz

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'client-edits-2026-12-04b'))
import build_pack as bp  # noqa: E402  (add_page: the drawing of one page)

P5 = os.path.join(os.path.dirname(HERE), 'client-edits-2026-12-05')
PROOF = os.path.join(P5, 'proof')
D7 = os.path.join(P5, 'proof_dec7')
REPORT = os.path.join(HERE, 'report')
OUT = os.path.join(HERE, 'Proof-Pack-Valuation-7-Dec.pdf')
p = lambda n: os.path.join(PROOF, n)
b = lambda n: os.path.join(D7, n)
r = lambda n: os.path.join(REPORT, n)

PAGES = [
    ('Points 1 and 2: the inspection that could not be downloaded',
     'Client: "The inspection could not be downloaded ... Only present with valuation."',
     [(b('valuation_after_open.png'), 'A valuation booking: Open Inspection downloads and opens the valuation (the app waits for the download and shows "Downloading the inspection...")')]),
    ('Chimney Stacks: pots and numbers',
     'Client: "Chimney, no sentence for pots and numbers."',
     [(p('E01_chimney_preview.png'), 'Pots and Number print (Inspection wording)')]),
    ('Roof Covering: original / replacement',
     'Client: "original and replacement are separate options that complete the sentence e.g. original followed by any cover type."',
     [(p('E01_roof_original_slate_preview.png'), 'Original + natural slate: "...is covered with original natural slate."'),
      (p('E03_roof_replacement_clay_preview.png'), 'Replacement + clay tiles + natural slate')]),
    ('Main Wall: thickness and finish in the sentence',
     'Client: "Main Wall, wall thickness and finished not included in the sentence."',
     [(p('E04_main_walls_preview.png'), '280 mm solid brick walls; Wall Finished: rendered')]),
    ('Window and Floor: conditions removed',
     'Client: "Window, it should one condition for Window, remove condition for glazing. Floor, remove condition for dpc and sub floor vent."',
     [(p('E05_windows_screen.png'), 'Windows: one Condition, no Glazing seals condition'),
      (p('E06_floor_ext_bottom.png'), 'Floor: no condition for the damp proof course and the sub floor vents')]),
    ('Inside Property: Limitations',
     'Client: "Limitations, the only sentence generated is limited by ... review inspection for guidance."',
     [(p('E01_limitations_preview.png'), 'Concealed, roof space inaccessible and visual inspection print their Inspection sentences')]),
    ('Inside Property: Walls and Partitions, Floor Covering',
     'Client: "no punctuation in internal decoration sentence, remove condition for dampness, incorrect sentence for damp not found ... remove inspection Limitations. Floor replace with Floor Covering ... remove Floor formed in, no sentence is generated for floor finishes."',
     [(p('E07_walls_partitions_preview.png'), 'Walls and Partitions: damp not found prints the Inspection sentence'),
      (p('E08_inside_list_floor_covering.png'), 'The list says Floor Covering'),
      (p('E09_floor_covering_preview.png'), 'Floor Covering: the floor finishes sentence')]),
    ('Built-in Fittings and Electricity',
     'Client: "Built-in Fitting, remove everything from sink to the end. Electricity, no sentence for metre not found, no sentence for consumer unit not found, remove consumer unit incorporates subs."',
     [(p('E10_fittings_bottom.png'), 'Built In Fittings ends with the Condition'),
      (p('E11_electricity_preview.png'), 'Meter not found and Consumer unit not found print')]),
    ('Gas and Water',
     'Client: "Gas, no sentence for gas smell, capped, and meter not found and dated or old. Water, no sentence for not found and lead rising."',
     [(p('E02_gas_preview.png'), 'Gas smell noted, Capped gas, Dated or old'),
      (p('E12_water_preview.png'), 'Stopcock not found and Lead rising')]),
    ('Heating and Water Heating',
     'Client: "Heating, no sentence for no heating, heating not found and communal heating, boiler should be one sentence for all boiler types, remove all location ... Water heating, no sentence for not found, communal water heating, no sentence for poor cylinder insulation."',
     [(p('E03_heating_preview.png'), 'One Boiler sentence, no place; No heating'),
      (p('E04_water_heating_preview.png'), 'Water heating not found, communal, poor cylinder insulation')]),
    ('Drainage',
     'Client: "Drainage, no sentence for chamber finding, remove the rest of the sections."',
     [(p('E13_drainage_preview.png'), 'The form ends with the chamber finding, which prints its sentence')]),
    ('Valuation shows a pound sign',
     'Client: "Valuation currently showing $ instead of the pound sign."',
     [(p('E05_valuation_completion_list_pound.png'), 'Valuation & Completion: the pound sign')]),
    ('Booking: property type Other',
     'Client: "Creating new inspection and valuation booking, the property type Other is missing text entry for other type."',
     [(b('B01_property_type_menu.png'), 'Property Type list'),
      (b('B02_other_text_box.png'), 'Other: the box "Other property type"'),
      (b('B03_other_typed.png'), 'The typed words')]),
    ('The real PDF report (the app\'s own export)',
     'The report generated by the app itself from a survey with every screen above filled in.',
     [(r('valuation_p2_big.png'), 'Page 2'), (r('valuation_p3_big.png'), 'Page 3: Walls and Partitions, Floor Covering, Electricity, Gas, Water'),
      (r('valuation_p4_big.png'), 'Page 4')]),
]


def main():
    doc = fitz.open()
    cover = doc.new_page(width=bp.PW, height=bp.PH)
    cover.insert_text((bp.MARGIN, 140), 'Client message of 7 December 2026', fontsize=38, fontname='helv', color=bp.NAVY)
    cover.insert_text((bp.MARGIN, 190), 'Proof of each point, on the final build', fontsize=22, fontname='helv', color=bp.GREY)
    lines = [
        'Each page: what the client wrote, and what the app shows now (the real app, run in a browser against a test backend; the PDF pages are the real report).',
        '',
        'Not covered by pictures: the app on a phone (no device here), the live server.',
    ]
    for i, l in enumerate(lines):
        cover.insert_text((bp.MARGIN, 260 + i * 28), l, fontsize=14, fontname='helv', color=(0.2, 0.2, 0.2))
    for title, ask, ours in PAGES:
        missing = [f for f, _ in ours if not os.path.exists(f)]
        if missing:
            raise SystemExit(f'missing pictures: {missing}')
        bp.add_page(doc, title, ask, [], ours)
    doc.save(OUT, garbage=4, deflate=True, deflate_images=True, deflate_fonts=True)
    print('saved', OUT, 'pages', len(doc))


if __name__ == '__main__':
    sys.exit(main())
