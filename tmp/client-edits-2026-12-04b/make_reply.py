"""Client reply for the two new items of "Valuation Edit Dec3 (1).docx".  python tmp/client-edits-2026-12-04b/make_reply.py"""
from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

OUT = 'docs/Client-Reply-Valuation-2026-12-04-part2.docx'
NAVY = RGBColor(0x24, 0x56, 0x6A)

doc = Document()
sec = doc.sections[0]
sec.page_width, sec.page_height = Cm(21), Cm(29.7)
sec.left_margin = sec.right_margin = Cm(2)
sec.top_margin = sec.bottom_margin = Cm(2)
st = doc.styles['Normal']
st.font.name = 'Calibri'
st.font.size = Pt(10.5)


def shade(cell, fill):
    tcPr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement('w:shd')
    shd.set(qn('w:val'), 'clear')
    shd.set(qn('w:color'), 'auto')
    shd.set(qn('w:fill'), fill)
    tcPr.append(shd)


def heading(text, size=14):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(12)
    p.paragraph_format.space_after = Pt(4)
    r = p.add_run(text)
    r.bold = True
    r.font.size = Pt(size)
    r.font.color.rgb = NAVY
    return p


def para(text, bold_lead=None):
    p = doc.add_paragraph()
    p.paragraph_format.space_after = Pt(4)
    if bold_lead:
        p.add_run(bold_lead).bold = True
    p.add_run(text)
    return p


def table(rows, widths, header=True):
    t = doc.add_table(rows=len(rows), cols=len(rows[0]))
    t.style = 'Table Grid'
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    for i, row in enumerate(rows):
        for j, text in enumerate(row):
            c = t.cell(i, j)
            c.width = Cm(widths[j])
            c.text = ''
            p = c.paragraphs[0]
            p.paragraph_format.space_after = Pt(2)
            run = p.add_run(text)
            run.font.size = Pt(10)
            if header and i == 0:
                run.bold = True
                run.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)
                shade(c, '24566A')
    doc.add_paragraph().paragraph_format.space_after = Pt(2)
    return t


t = doc.add_paragraph()
r = t.add_run('SurveyScriber: Recommended Action / Priority and singular / plural (version 24)')
r.bold = True
r.font.size = Pt(18)
r.font.color.rgb = NAVY
para('Date: 4 December 2026. Reply to the two new items at the end of "Valuation Edit Dec3 (1)". The first eleven points of that file are the same as the earlier one and are in version 23. '
     'Everything below is built and tested; the questions at the end are the points we were not sure about.')

heading('What we did')
table([
    ['#', 'Your point', 'What changed'],
    ['1', 'Recommended Action / Priority',
     'Every repair screen of the Inspection survey (82 screens: the Repairs groups of Outside, Inside, Services and Grounds, and the other repair screens) has a new list "Recommended Action / Priority" '
     'with your six words in your order: Immediate, Urgent, Short-term, Planned, Monitor, Investigate. When one is chosen, the report (PDF and Word) prints one line after that repair\'s sentences: '
     '"Recommended Action / Priority: Urgent", the label in bold. Nothing chosen prints nothing, so surveys and reports made before are the same. The label can be edited in the phrase portal like any other sentence.'],
    ['2', 'Repair Timescales (older)',
     'Not changed. The 15 screens that have "Repair soon / Repair now" keep it; the new list sits below it, as a separate answer.'],
    ['3', 'Singular and plural',
     'A sentence now reads for one thing or for several where the survey says how many (examples below). It is done in the program, with no AI and no cost, and the phrase bank is not changed: '
     'every existing sentence still works. Where the survey does not say how many, the sentence reads as before, with "(s)".'],
    ['4', 'Reports and the editor on a computer',
     'The priority line is its own paragraph in the PDF and in Word, and its own block in the editor on a computer. Two repairs in one element with the same priority each keep their line.'],
], [1, 4, 12])

heading('Singular and plural: what reads differently now')
table([
    ['Where the number comes from', 'One', 'Several'],
    ['Number of stacks (One / Two / Three / Multiple)', 'The property has one stack. / The chimney stack is constructed of brick. / The chimney stack appears original.',
     'The property has two stacks. / The chimney stacks are constructed of brick. / The chimney stacks appear original.'],
    ['Places ticked: consumer unit', 'There is a consumer unit installed under the stairs.', 'There are consumer units installed under the stairs and in the entrance hall.'],
    ['Places ticked: blocked fireplaces', 'The fireplace in the lounge is vented.', 'The fireplaces in the lounge and dining room are vented.'],
    ['Places ticked: kitchen sinks', 'The kitchen sink is formed in stainless steel material. Where visible, it appears in good condition. The sink was inspected ...',
     'The kitchen and utility room sinks are formed in stainless steel material. Where visible, they appear in good condition. The sinks were inspected ...'],
    ['Places ticked: fire trap windows', 'The design of the window does not provide ... The affected window in the lounge has no opening ...', 'The design of the windows does not provide ... The affected windows in the lounge and dining room have no opening ...'],
    ['Sides ticked: recurring defects', 'The outside wall to the front has been repaired ...', 'The outside walls to the front and rear have been repaired ...'],
    ['Also', 'floor covering, conservatory location, handrails, timber floor defects, roof slopes, poor chimney, removed chimney, local environment features', 'the same sentences, written for several'],
], [5, 6, 6])
para('20 sentences are done this way in the Inspection survey, and the consumer unit sentence in the Valuation survey.')

heading('Your technical question: does SurveyScriber keep the number of selected items?')
para('Yes, in two ways, and that is what we use: (1) the number of choices ticked in a list (rooms, sides, locations, features); (2) the "Number of stacks" list. '
     'No, for anything the surveyor was never asked: for example how many windows are in a room, or how many inspection chambers there are. The program cannot know those, so it does not guess.')
para('Of the 92 Inspection sentences that have "(s)": 20 are resolved now. The other 72 are:')
table([
    ['How many', 'Why they are not resolved', 'What would be needed'],
    ['7', 'The agreement is inside the words of the options (for example "are rotten", "have broken glass", "garage ... a detached").', 'Singular wording for each option, from you.'],
    ['3', 'More than a plural: the dummy chimney, the windowsill and the porch sentence need extra words changed.', 'Your wording for the singular.'],
    ['8', '"(s)" is part of a heading or means something else (for example "Worktop(s):", "remedial action(s)", "vendor(s)").', 'Nothing: they are not a number.'],
    ['54', 'Nothing in the survey says how many (for example "The inspection chamber cover(s) could not be lifted", "the shed(s)").', 'A number field on that screen, or keep "(s)".'],
], [2.5, 9, 5.5])

heading('Questions')
table([
    ['#', 'Topic', 'Question'],
    ['1', 'One item per ticked place',
     'For windows (fire trap), fireplaces, sinks, consumer units, conservatories and handrails we read one ticked place as one item: "the fireplace in the lounge". If a room can have several of them, tell us which sentences should keep "(s)" for one place.'],
    ['2', 'Repair windows and Repair doors',
     '"The window(s) in the lounge are rotten": the number of windows in the lounge is not recorded, so these stay "(s)". Do you want a number field ("How many windows") on these screens, or keep "(s)"?'],
    ['3', 'The 54 sentences with no number',
     'Which of them matter most to you? We can add a number field to those screens first and make the rest later.'],
    ['4', 'The priority line',
     'It prints the chosen word only. Should your "Intended meaning" sentence also print under it, or only in the app as help for the surveyor?'],
    ['5', 'Repair Timescales',
     'Keep it next to the new Priority, or should the new list replace it later (Repair soon / Repair now are close to Short-term / Immediate)?'],
    ['6', 'Which screens',
     'We put it on the repair screens of the Inspection survey. The Valuation survey has no repair sections, and the Risks screen "Repair or improve the property" is not a repair element, so neither has it. Correct?'],
    ['7', 'Valuation chimney sentence',
     'It keeps "(s)": it is joined to the next sentence ("... and some or all the stacks are original"), which says "stacks" whatever the number. Is that all right?'],
], [1, 4.5, 11.5])

heading('Pictures')
para('The pack "Proof-Pack-Valuation-Edit-Dec3.pdf" shows every point of your file, your marked picture beside the app now, and the real PDF pages of the reports.')
doc.save(OUT)
print('saved', OUT)
