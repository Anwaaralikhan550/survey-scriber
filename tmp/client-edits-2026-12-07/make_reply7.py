"""Client reply for the message of 7 Dec 2026.  python tmp/client-edits-2026-12-07/make_reply7.py"""
from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

OUT = 'docs/Client-Reply-Valuation-2026-12-07.docx'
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


def para(text):
    p = doc.add_paragraph()
    p.paragraph_format.space_after = Pt(4)
    p.add_run(text)


def table(rows, widths):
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
            if i == 0:
                run.bold = True
                run.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)
                shade(c, '24566A')
    doc.add_paragraph().paragraph_format.space_after = Pt(2)


t = doc.add_paragraph()
r = t.add_run('SurveyScriber: your message of 7 December (version 26)')
r.bold = True
r.font.size = Pt(18)
r.font.color.rgb = NAVY
para('Date: 7 December 2026. Every point of your message, what we found and what we did. Where you wrote "no sentence for X", '
     'the sentence is the one the Inspection form prints for the same tick ("see phrase from inspection"); we wrote no new wording. '
     'Only the Valuation form changed for this list; the Inspection form is untouched.')

heading('The inspection that could not be downloaded (points 1 and 2)')
table([
    ['Your point', 'What we found', 'What we did'],
    ['The form should be on the phone once it is created, and be saved in the cloud and on the phone while you work',
     'This already works that way: the inspection is made with the booking, the phone downloads it by itself when the app starts and every 30 seconds while there is a signal, and from then on you can work with no signal; what you enter is kept on the phone and sent to the cloud when there is a signal again.',
     'Nothing to change in how it is saved.'],
    ['"The inspection could not be downloaded. Please check your connection." Only with a valuation',
     'We could not make it fail on our test phones, with a new valuation or an inspection. In the program we found the cause: when you tapped Open Inspection the app waited only about 10 seconds for the download, and did not wait for a download that was already running. A valuation is the newest and the biggest, so its download comes last and can take longer than that on a phone.',
     'The app now waits for the download that is running (up to 2.5 minutes), shows "Downloading the inspection...", and asks the server for everything once more before it gives up. If it still happens, tell us the job reference and the time and we will look at your account on the server.'],
], [4.2, 7.0, 5.8])

heading('Your list for the Valuation form (point 3)')
table([
    ['Screen', 'Your words', 'What the form and the report do now'],
    ['Chimney Stacks', 'No sentence for pots and numbers',
     'Pots: "The chimney stack(s) are fitted with clay pots." and Number: "The property has two stacks." (the Inspection sentences).'],
    ['Roof Covering', 'Original and replacement are separate options that complete the sentence',
     'A choice Original / Replacement under Material, before the cover types. "clay tiles" is one cover type. The report reads "...is covered with original natural slate." With several types the word leads the list: "original clay tiles and natural slate."'],
    ['Main Walls', 'Wall thickness and finished not in the sentence',
     '"Description: The external walls of the building are constructed of 280 mm solid brick walls." (digits are millimetres; no thickness typed: the sentence is as before). The finish has its sentence: "Wall Finished: The outer face of the external walls is rendered."'],
    ['Windows', 'One condition, remove the condition for glazing', 'The Glazing seals condition is removed. One Condition is left.'],
    ['Floor (outside)', 'Remove the condition for DPC and sub floor vent', 'Both Condition dropdowns and their Notes are removed.'],
    ['Inside Property: Limitations', 'Only "limited by" prints; review the Inspection',
     'Concealed or inaccessible parts, Roof space inaccessible, Visual and non-invasive inspection, Roof space access available, Roof not fully inspected (with its reasons) and Unsafe floor print their Inspection sentences.'],
    ['Walls and Partitions', 'No punctuation in the internal decoration sentence; remove the condition for dampness; wrong sentence for damp not found; remove Inspection Limitations',
     'The notes and remarks of Internal Decorations end with a full stop. The dampness Condition (and its Notes) is removed. Damp not found prints the Inspection sentence: "No Damp: Random moisture readings were taken to accessible wall surfaces using a hand-held electronic moisture meter. No elevated moisture readings were recorded at the time of inspection." Inspection Limitations is no longer offered (a survey that already chose it still prints).'],
    ['Floors', 'Floor Covering, floor finishes only, remove Floor formed in, no sentence for finishes',
     'Renamed Floor Covering. The construction group is removed. "Description: The floor finishes comprise floorboards and carpet finishes."'],
    ['Built In Fittings', 'Remove everything from sink to the end', 'The form ends with the Condition after Units formed in.'],
    ['Electricity', 'No sentence for meter not found and consumer unit not found; remove "consumer unit incorporates"; leave dated or old',
     'Both print ("Meter not found: I did not find the electric meter..." in your spelling, "Not found: I did not find the consumer unit(s)..."). The four "incorporates" ticks are removed. Dated or old is as it was.'],
    ['Gas', 'No sentence for gas smell, capped, meter not found, dated or old', 'All four print their Inspection sentences (Meter in your spelling).'],
    ['Water', 'No sentence for not found and lead rising', 'Both print their Inspection sentences.'],
    ['Heating', 'No sentence for no heating, heating not found, communal; boiler one sentence for all types; remove all location; leave dated or old; no sentence for room heaters',
     'No heating, Heating not found, Communal heating and Room heaters print. One Boiler sentence for all the types: "Boiler: The property is heated by a combination boiler and conventional boiler." The boiler locations are removed. Old boiler prints its Inspection sentence (see question 1).'],
], [3.2, 5.0, 8.8])

heading('Points 4 and 5')
table([
    ['Screen', 'Your words', 'What the form and the report do now'],
    ['Water Heating', 'No sentence for not found, communal, poor cylinder insulation', 'All three print their Inspection sentences.'],
    ['Drainage', 'No sentence for chamber finding; remove the rest of the sections',
     'The chamber finding prints ("The inspection chamber cover(s) were lifted where possible. Recent blockage was noted. ..."). Everything after it is removed (see question 2).'],
    ['Valuation shows $', 'It should be a pound sign', 'The Valuation tiles show a pound sign.'],
    ['Booking, point 5', 'Property type Other has no text entry', 'Choose Other: a box "Other property type" appears; the words you type are saved as the property type (up to 50 characters).'],
], [3.2, 5.0, 8.8])
para('Surveys that were saved before this version and hold an answer of a field that is now removed (for example the dampness condition) still print it, so no old report changes.')

heading('Questions (what we did unless you tell us otherwise)')
table([
    ['#', 'Question'],
    ['1', 'Heating: you wrote "leave dated or old". There is no "Dated or old" tick on Heating, only "Old boiler". We kept it and it prints its Inspection sentence. Is that right?'],
    ['2', 'Drainage: "the rest of the sections" is everything after the chamber finding. The tick "Not inspected" was after it, so it went too. Do you want "Not inspected" back?'],
    ['3', 'Windows: "Safety glass markings" is still on the screen and prints nothing (the Inspection prints a sentence for each choice). Do you want those sentences?'],
    ['4', 'Some ticks print nothing in the Valuation though the Inspection has a sentence: "General maintenance" (Walls and Partitions, Floor Covering, Electricity), "Textured coating", "Heat emitters", "Point-of-use", "No defects noted" (Drainage). You did not list them, so we left them. Which do you want?'],
    ['5', 'Internal decorations: we added the full stop to the notes and remarks of that screen only. Do you want the same for the notes and remarks of the other screens?'],
    ['6', 'The Inspection sentence for Lead rising says "(see Section J3 - Risks)". The Valuation has no such section. Do you want the reference taken out?'],
], [1, 16])

heading('Pictures')
para('The pack "Proof-Pack-Valuation-7-Dec.pdf" shows each change in the app and in the real PDF and Word reports.')
doc.save(OUT)
print('saved', OUT)
