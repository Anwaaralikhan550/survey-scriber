"""Client release report, version 27: the file "Surveyscriber Edit 11 Dec" (22 points) is live. What is live, how that was checked on the live server, every point with pictures, questions.
python tmp/client-edits-2026-12-11/make_release_report.py      Output: docs/Client-Release-Report-2026-12-14.docx
"""
import json
import os
import re

from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor
from PIL import Image, ImageChops, ImageOps

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = 'docs/Client-Release-Report-2026-12-14.docx'
IMG = os.path.join(HERE, 'img')
os.makedirs(IMG, exist_ok=True)
NAVY = RGBColor(0x24, 0x56, 0x6A)
GREY = RGBColor(0x55, 0x55, 0x55)

pr = lambda n: os.path.join(HERE, 'proof', n)
rp = lambda n: os.path.join(HERE, 'report', n)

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


def heading(text, size=14, before=14, keep=True):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(before)
    p.paragraph_format.space_after = Pt(4)
    p.paragraph_format.keep_with_next = keep
    r = p.add_run(text)
    r.bold = True
    r.font.size = Pt(size)
    r.font.color.rgb = NAVY
    return p


def para(text, italic=False, size=None, keep=False):
    p = doc.add_paragraph()
    p.paragraph_format.space_after = Pt(4)
    p.paragraph_format.keep_with_next = keep
    r = p.add_run(text)
    r.italic = italic
    if size:
        r.font.size = Pt(size)
    return p


def bullets(items):
    for text in items:
        p = doc.add_paragraph(style='List Bullet')
        p.paragraph_format.space_after = Pt(2)
        p.add_run(text)


def no_split(t):
    for row in t.rows:
        trPr = row._tr.get_or_add_trPr()
        trPr.append(OxmlElement('w:cantSplit'))


def table(rows, widths, header=True, size=10):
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
            run.font.size = Pt(size)
            if header and i == 0:
                run.bold = True
                run.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)
                shade(c, '24566A')
    no_split(t)
    if header:
        trPr = t.rows[0]._tr.get_or_add_trPr()
        trPr.append(OxmlElement('w:tblHeader'))
    doc.add_paragraph().paragraph_format.space_after = Pt(2)
    return t


def bordered(path):
    out = os.path.join(IMG, 'b_' + os.path.basename(path))
    if not os.path.exists(out) or os.path.getmtime(out) < os.path.getmtime(path):
        ImageOps.expand(Image.open(path).convert('RGB'), border=2, fill=(190, 190, 190)).save(out)
    return out


def report_crop(path, top=0.0, bottom=0.92):
    """A real report page without its blank lower part: the content between the header and the footer, so it can be shown wide enough to read."""
    out = os.path.join(IMG, f'crop_{top}_{bottom}_' + os.path.basename(path))
    if not os.path.exists(out) or os.path.getmtime(out) < os.path.getmtime(path):
        im = Image.open(path).convert('RGB')
        body = im.crop((0, int(im.height * top), im.width, int(im.height * bottom)))
        l, t, r, b = ImageChops.difference(body, Image.new('RGB', body.size, 'white')).getbbox()
        ImageOps.expand(body.crop((max(l - 8, 0), max(t - 8, 0), min(r + 8, body.width), min(b + 8, body.height))), border=2, fill=(190, 190, 190)).save(out)
    return out


def figures(items, width=None):
    """A row of pictures with a caption under each. items = [(png path, caption)], at most 4 per row. Paths from report_crop are used as they are."""
    missing = [f for f, _ in items if not os.path.exists(f)]
    if missing:
        raise SystemExit(f'missing pictures: {missing}')
    n = len(items)
    w = width or {1: 7.0, 2: 7.6, 3: 5.4, 4: 4.1}[n]
    t = doc.add_table(rows=2, cols=n)
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    no_split(t)
    for j, (f, cap) in enumerate(items):
        c = t.cell(0, j)
        c.width = Cm(16.8 / n)
        p = c.paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        p.paragraph_format.keep_with_next = True
        p.add_run().add_picture(f if os.path.basename(f).startswith('crop_') else bordered(f), width=Cm(w))
        c2 = t.cell(1, j)
        c2.width = Cm(16.8 / n)
        p2 = c2.paragraphs[0]
        p2.alignment = WD_ALIGN_PARAGRAPH.CENTER
        r = p2.add_run(cap)
        r.font.size = Pt(8.5)
        r.font.color.rgb = GREY
    doc.add_paragraph().paragraph_format.space_after = Pt(2)


def footer():
    p = sec.footer.paragraphs[0]
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r = p.add_run('SurveyScriber release report, version 27 (14 December 2026)   |   page ')
    r.font.size = Pt(8.5)
    r.font.color.rgb = GREY
    run = p.add_run()
    run.font.size = Pt(8.5)
    run.font.color.rgb = GREY
    for kind, text in (('begin', None), (None, 'PAGE'), ('end', None)):
        if kind:
            el = OxmlElement('w:fldChar')
            el.set(qn('w:fldCharType'), kind)
        else:
            el = OxmlElement('w:instrText')
            el.set(qn('xml:space'), 'preserve')
            el.text = text
        run._r.append(el)


footer()
gate = json.load(open(os.path.join(HERE, 'gate_numbers.json'), encoding='utf-8'))

# ------------------------------------------------------------------ title
t = doc.add_paragraph()
r = t.add_run('SurveyScriber: release report, version 27')
r.bold = True
r.font.size = Pt(20)
r.font.color.rgb = NAVY
para('Date: 14 December 2026. This is the answer to your file "Surveyscriber Edit 11 Dec" (22 points; the second copy of the file, sent later on 12 December, added points 21 and 22). '
     'For each point it says whether the problem really existed, what the cause was, what we changed, a picture of the result, and how it was checked. '
     'Every picture is the real app (run in a browser against a test server) or a page of the real PDF or Word report the app produces.')
para('Status: everything below is LIVE since 12 December 2026. The server program and the phrase bank (sentences) are updated, the phrase portal is updated, and the phone app is built as version 27. '
     'What is left on your side: install version 27 on the phones, and give us the mail sender (see "What we need from you"). Your own edits in the phrase portal were not overwritten (see point 20).')

heading('What is live now', size=13, before=8)
table([
    ['Part', 'State', 'How we know (checked again on 14 December)'],
    ['Server program (e-mail, Word upload, editor session)', 'Live since 12 Dec, 12:50 UTC',
     'The new database column was added; the 8 changed program files on the server are byte for byte the tested ones; the server has run since then without a restart; its health check answers "ok" with the database up (3 ms). '
     'A "send report" request from someone not logged in to the app is refused (401), as it must be.'],
    ['Home Survey sentences (phrase bank)', 'Version 650, live since 12 Dec, 12:51 UTC',
     '1,316 sentences (26 added, 13 updated, 4 replaced by your 11 December wording, 4 typos corrected, 3 of your edits carried to the sentence the app prints). The sentences the server serves are identical to the tested file. Your other edits are untouched.'],
    ['Valuation sentences (phrase bank)', 'Version 35, live since 12 Dec, 12:51 UTC',
     '3 empty entries added for Water Heating (so the new ticks exist in the portal). The 18 sentences you edited are untouched. The served bank is identical to the tested file.'],
    ['Phrase portal (portal.surveyscriber.com)', 'Build 0462053',
     'Serves the Home Survey form of version 17 (with your edits baked in) and the Valuation form of version 13; marks sentences the app does not print with "Not used by the app".'],
    ['Phone app', 'Version 27 built; install needed',
     'File SurveyScriber-v27-arm64.apk (35.0 MB; too big to send in chat, we send it separately). We opened the finished file and compared its forms and sentences with the tested ones: identical. Not yet tried on a real phone.'],
    ['Safety copies', 'Taken before every step',
     'Full database copy, copies of both phrase banks, of the old portal and of the old program files, kept on the server, so any step can be undone.'],
], [4.2, 3.6, 9.2], size=9)
para('What reaches a phone: only the text of the sentences (phrase bank) reaches every phone by itself. The new ticks and screens, the report layout and the new way the sentences are put together need version 27, '
     'so install it on every phone. A phone that stays on version 26 gets the updated sentence texts but none of the new ticks or screens.', size=9.5)

heading('1. At a glance')
table([
    ['#', 'Your point', 'Did it exist?', 'Result'],
    ['1', 'Remove the blue banner on the report cover', 'Yes', 'Done, PDF and Word'],
    ['2', 'No Google Map link in the booking', 'Yes', 'Done: "Open in Google Maps" button'],
    ['3', 'Send report by e-mail: no Word file, the PDF does not arrive', 'Yes, two causes', 'Live: Word is stored and can be sent; the server no longer says "sent" when it was not. A real sender address is still needed from you for the mail to arrive reliably (see "What we need from you")'],
    ['4', 'Environment: "No adverse features found"', 'Yes', 'Done: new tick, your sentence'],
    ['5', 'Walls and Partitions: Alteration location / Defect location', 'Yes', 'Done: location ticks, both sentences'],
    ['6', 'Construction as one continuous paragraph', 'Yes', 'Done'],
    ['7', 'Other services: "No connected services"', 'Yes', 'Done: new tick, your sentence'],
    ['8', 'Parking incomplete, no sentence', 'Yes', 'Done: "Parking: ..."; the kind alone is enough'],
    ['9', 'Flat / Maisonette sentence not generated', 'Yes', 'Done: any answer given prints its part'],
    ['10', 'Grounds as one block; fence with its garden', 'Yes', 'Done (question 1)'],
    ['11', 'Chimney description order', 'Yes', 'Done: number and place first'],
    ['12', 'Water heating: general comment and service reports', 'Yes', 'Done'],
    ['13', 'Inside Property / Other: "Property is a flat"', 'Yes', 'Done: new tick, your sentence'],
    ['14', 'Inside Property / Other: Condition', 'Yes, wording unclear', 'Not changed: we need your wording (question 3)'],
    ['15', 'G5 Water Heating: hot water availability', 'Yes', 'Done: dropdowns and sentence'],
    ['16', 'Risks: J3 came before J2', 'Yes', 'Done: J1, J2, J3, J4'],
    ['17', 'Risks: your revised wording', 'Yes', 'Done: your wording, 13 J1 ticks, new J2 screen, cladding, noisy location'],
    ['18', 'Editor asks for a new link after a couple of hours', 'Yes', 'Done: the session now moves forward while you work'],
    ['19', 'After several edits the Word file stops syncing, the PDF still does', 'Probable', 'Cause found and fixed: both files are now uploaded'],
    ['20', 'Phrase portal: some edits record but the report prints old text; wrong spaces and words', 'Yes', 'Done: unused sentences are marked in the portal, 3 edits carried to the sentence the app prints, typos fixed (Appendix A)'],
    ['21', 'Facilities and Local Environment to the bottom of About Property', 'Yes', 'Done: form list and report end with Road, Noisy Area, Facilities, Local Environment'],
    ['22', 'Local Environment: remove what Noisy Area already has', 'Yes', 'Done: the six ticks are removed (questions 7 and 8)'],
], [0.9, 5.8, 2.7, 7.6], size=9.5)

heading('What we need from you', size=12, before=6)
bullets([
    'Install version 27 on every phone (file SurveyScriber-v27-arm64.apk).',
    'Mail from the server (point 3): the mailbox the reports should come from (for example noreply@francisblackstonesurveyors.com on your Google Workspace) and an "app password" for it. '
    'Until then the sender is a placeholder and report mails may be refused or end up in spam. Details in point 3.',
    'Your answers to the eight questions in section 5. Where you say nothing we keep what we did.',
])

# ------------------------------------------------------------------ cover, maps, mail
heading('2. The app and the report')

heading('Point 1: the blue banner on the cover', size=12, before=8)
para('"Remove the blue banner." The cover title block no longer has the blue box; the text is dark on the white page, in the PDF and in the Word report. The logo is kept and is a little larger.', keep=True)
figures([(report_crop(rp('p01.png'), 0.0, 0.5), 'Real PDF: cover'), (rp('w01.png'), 'Real Word report: cover')], width=7.6)

heading('Point 2: Google Maps in the booking', size=12, before=8)
para('The booking showed the address and the postcode and nothing could be tapped. Booking Details now has an "Open in Google Maps" button; it opens the address (with the postcode) in the Maps app or in the browser.', keep=True)
figures([(pr('M01_booking_open_in_google_maps.png'), 'Booking Details: Open in Google Maps')], width=5.0)

heading('Points 3 and 19: sending the report, and the Word file', size=12, before=8)
para('What we found, three separate causes:', keep=True)
bullets([
    'The server had no mail login. Its mail setting points to the server itself with no user name and password, so every mail (4 report mails and 21 booking mails so far) was written to a log and never left the server, '
    'while the app still said "sent". That is why the PDF never arrived. This part is changed, see "Where mail stands now" below.',
    'Only the PDF was ever stored as the survey\'s report. The Word file was never uploaded, so the server could not mail it, and after several edits the phone and the cloud disagreed about which Word version was current (your point 19).',
    'The e-mail screen was written for the PDF only.',
])
para('What we changed: the app uploads the PDF and the Word report each time you export. The e-mail screen has a format choice (PDF, Word or both) and the server mails exactly what was asked. '
     'When the mail cannot be sent, or the Word report was never stored, the answer says so in words instead of "sent".', keep=True)
para('Checked with the real server code and a stand-in mail server that keeps what it receives: PDF only, Word only and both each arrive with the right attachments; a wrong file is refused; no mail server gives an error, not "sent"; Word asked for but never stored gives a clear message (12 checks).')
para('Where mail stands now (14 December): since the update the server no longer throws mails away; it hands each mail to the mail program that runs on the same machine. We have not sent a real mail yet, and we expect it not to be good enough, for two reasons. '
     'First, the sender address the server uses is still a placeholder (noreply@surveyscriber.local), which mail providers refuse or put in the spam folder. '
     'Second, your domain francisblackstonesurveyors.com sends its mail through Google Workspace, and its sender record (SPF) lists only Google, so a mail that comes from our server under your domain may be judged not genuine and land in spam.')
para('What we propose: the server sends through your Google Workspace. We need (1) a mailbox of your domain for the reports, for example noreply@francisblackstonesurveyors.com, and (2) an "app password" for that mailbox '
     '(in the Google account: 2-Step Verification on, then Security, App passwords; or your Workspace administrator creates it). We enter the address and the app password in the server settings, restart the server and send one test mail to an address you name. '
     'If you prefer another sending service, tell us and we use that instead.', keep=False)

heading('Point 18: the editor asking for a new link', size=12, before=8)
para('The editor used to end exactly 2 hours after the link was opened, however busy you were. Now the 2 hours count from your last action: every read and every save moves the end forward, so a reviewer who keeps working is never thrown out. '
     'A session nobody uses still ends after 2 hours, and no session lasts longer than 12 hours in all. The link itself (72 hours) is checked as before. '
     'Checked with server tests (a busy session is carried past the first 2 hours, an unused one ends, a few seconds of activity do not move the end, the 12-hour limit holds).')

# ------------------------------------------------------------------ about property
heading('3. The Home Survey form and report')
para('The sentences are the words from your file or the existing approved sentences; where you gave no wording we took the smallest change and ask in section 5.')

heading('Points 4 and 7: No adverse features found, No connected services', size=12, before=8)
para('Two new ticks, each with your sentence. Environment: "There are no known or apparent adverse features of the location, and I am not aware of any adverse features that will materially affect the subject property." '
     'Other services: "There are no other services or energy sources connected to the property at the time of my inspection."', keep=True)
figures([(pr('E01_environment_no_adverse_features.png'), 'Environment: the tick and its sentence'), (pr('E02_other_services_none.png'), 'Other services: the tick and its sentence')], width=5.6)

heading('Points 8 and 9: Parking, Flat information', size=12, before=8)
para('Parking: before, a kind ticked without "Available", or "Available" without a kind, printed nothing. Now a kind alone is enough: "Parking: The property comes with private parking." The line begins "Parking:" as in your sample (it used to begin "Type:").', keep=True)
para('Flat information: before, the sentence needed the "Flat information" tick and all four dropdowns. Now each answer you give prints its part (for example floor and storeys: "The property is located on the first floor of a three storey building."), with no tick needed.', keep=True)
figures([(pr('E03_parking_kind_only.png'), 'Parking: only "private" ticked'), (pr('E04_flat_two_answers_no_tick.png'), 'Flat: two answers, no tick')], width=5.6)

heading('Points 6 and 10: Construction and Grounds', size=12, before=8)
para('Construction is one continuous paragraph (no more Type:, Roof type:, Roof cover:, External walls: lines); the external and internal walls are one sentence, as in your sample: '
     '"The external walls are constructed of cavity brick walls, and the internal walls are constructed of solid masonry and timber stud partitions."', keep=True)
para('Grounds is one block with the fence joined to its garden: "Front garden: ... comprising paving. The property boundaries are formed by timber fencing sections." '
     'We also found and fixed a wrong word: the Front garden sentence said "The rear garden is landscaped".', keep=True)
figures([(report_crop(rp('p03.png'), 0.0, 0.925), 'Real PDF, About Property: Flat information, Construction, Grounds, Energy, Road, Noisy Area, Facilities')], width=13.5)

# ------------------------------------------------------------------ points 21, 22
heading('Points 21 and 22: Facilities, Local Environment, Noisy Area', size=12, before=8)
para('Point 21: Facilities and Local Environment now come last on About Property, after Road and Noisy Area, in the list of screens on the phone and in the report: Property Location, Road, Noisy Area, Facilities, Local Environment.', keep=True)
para('Point 22: Local Environment no longer has Railway line, Busy road, Commercial premises, Industrial premises, Public house and School, because Noisy Area has them. '
     'What is left: No adverse features found, Susceptible to flooding, Electricity substation, Overhead power lines, Pylons, Airport flight path and Other. '
     'A survey that was saved with one of the removed ticks still prints its sentence, so no old report changes. '
     'Noisy Area has no Public house (it has train lines or a station, major roads, commercial premises, industrial premises, public open space and schools): see question 7. '
     'On the morning of 12 December you had also changed the label of the Local Environment tick "Public house" to "Bus stop" in the form editor; your file, written afterwards, says to remove Public house, so that tick is gone, and "Bus stop" with it: see question 8.', keep=True)
figures([(pr('N01_about_property_list_bottom.png'), 'About Property: the last screens are Road, Noisy Area, Facilities, Local Environment (taken before your correction of the first title to "Property Location" was added)'),
         (pr('N02_local_environment_without_the_six.png'), 'Local Environment without the six ticks'),
         (pr('N03_noisy_area.png'), 'Noisy Area, unchanged')], width=5.4)
figures([(report_crop(rp('p03.png'), 0.55, 0.925), 'Real PDF, About Property: Energy, Road, Noisy Area, Facilities ...'), (report_crop(rp('p04.png'), 0.0, 0.3), '... and Local Environment last (next page)')], width=7.8)

heading('Point 11: Chimney order', size=12, before=8)
para('The description now says how many stacks and where, then what they are built of and fitted with, in one sentence, then the rest: '
     '"The property has one stack. The chimney stack is constructed of brick and is fitted with clay pots."', keep=True)
figures([(report_crop(rp('p05.png')), 'Real PDF, Chimney Stacks')], width=15.6)

heading('Points 5, 13 and 14: Walls and Partitions, Inside Property / Other', size=12, before=8)
para('Walls and Partitions, Removed Wall: new ticks for "Alteration location" and "Defect location" (lounge, kitchen, bedroom ...). They print "The altered wall is in the lounge and dining room." and "The defect location is in the lounge." '
     'Before, the "Defects noted" sentence was not printed at all without the typed location, and a typed "the lounge" gave "in the the lounge".', keep=True)
para('Inside Property / Other: the tick "Property is a flat" now exists on this screen too and prints the management-company paragraph.', keep=True)
figures([(pr('E05_removed_wall_locations.png'), 'Removed wall: location ticks'), (pr('E06_inside_other_property_is_a_flat.png'), 'Inside / Other: Property is a flat')], width=5.6)
figures([(report_crop(rp('p07.png')), 'Real PDF, Inside Property: altered wall, defect location, flat paragraph')], width=15.6)
para('Point 14 (Condition on Inside Property / Other): we did not change it. The screen has Notes, a Condition Rating (1, 2, 3) and General maintenance, and your example sentence is the bathroom one. We need your wording: question 3.', keep=True)

heading('Points 12 and 15: Water Heating', size=12, before=8)
para('New: "Hot water" availability (available / not available) with the reason ("Not available because ..."), and the tick "Service reports not inspected". '
     'The general comment of the Water Heating group is printed (it was asked for under a name the phrase bank never had, so it printed nothing).', keep=True)
figures([(pr('E07_water_heating_availability.png'), 'Water Heating: not available because the boiler was switched off; service reports not inspected')], width=5.6)
figures([(report_crop(rp('p09.png'), 0.0, 0.62), 'Real PDF, G5 Water Heating')], width=15.6)

# ------------------------------------------------------------------ risks
heading('Points 16 and 17: Risks, in your wording and in the right order', size=12, before=8)
para('Order: the report printed J1, J3, J2, J4 because the J2 text was added after J3. It is now J1 Risk To Building, J2 Risk To Grounds, J3 Risk To People, J4 Other.', keep=True)
para('Wording: your revised Risks paragraphs are now the sentences of the app (the introduction and J1 to J4); where your new wording and an older edit of yours disagreed, your 11 December wording wins. '
     'Your J1 statements that had no tick are new ticks, one per statement: No movement, Acceptable movement, Significant movement (investigate), No subsidence noted, Subsidence (repair and monitor), Subsidence (investigate), '
     'No dampness found, Dampness (repair and monitor), Dampness (investigate), No timber decay observed, Timber decay (investigate) and Infestation (woodworm) (each with its list of places) and Trees close to the building. '
     'J2 is now a screen of its own: Contamination (radon), Contamination (landfill) and Flooding, with Sloping Ground as before; J3 has Confirm external wall cladding; J4 has Noisy Location with the kind (train station, train line, motorway or other, typed). '
     '"Influencing trees" moved from J2 to J1, as in your text.', keep=True)
figures([(pr('E08_risks_j1_movement_dampness.png'), 'J1: No Movement, Dampness (repair and monitor)'), (pr('E08b_risks_j1_decay_trees.png'), 'J1: Trees, Timber decay (investigate)')], width=5.6)
figures([(pr('E09_risks_j2_grounds.png'), 'J2: Contamination, Flooding'), (pr('E10_risks_j3_cladding.png'), 'J3: Confirm External Wall Cladding'), (pr('E11_risks_j4_noisy.png'), 'J4: Noisy Location')], width=5.4)
figures([(report_crop(rp('p10.png')), 'Real PDF, page 1 of Risks: introduction, J1, J2')], width=15.6)
figures([(report_crop(rp('p11.png')), 'Real PDF, page 2 of Risks: J2, J3, J4')], width=15.6)

# ------------------------------------------------------------------ web admin
heading('4. Point 20: the phrase portal')
para('You wrote that some updates appear to record and the report still prints the old text, and that some sentences came out wrong or with a missing space.', italic=True)
para('What we found. The portal shows every sentence of the phrase bank, but the app only prints some of them. Of your 437 edited Home Survey sentences, 97 are sentences the app never prints '
     '(for example the old one-line sentences for Construction and Grounds, replaced earlier by sentences built from the form), so editing them can never change a report. 7 more had a twin sentence that the app does print and that still held the old text. '
     'Wrong output also came from the sentences themselves, for example "concrete sections sections", "other garden garden", "shared shared", "a adopted", "a undercroft", "an pylons", ".." and double spaces.')
para('What we changed:', keep=True)
bullets([
    'The portal now marks every sentence the app does not print with "Not used by the app" (361 sentences in all). Edit the others.',
    'Three of your edits that sat on an unused twin were carried to the sentence the app prints. Your edits are never overwritten: a sentence is updated only if you had not changed it.',
    'The app corrects doubled words, "a" before a vowel (and "an" before a consonant), double full stops and double spaces when it builds a sentence, so a small slip in the portal does not reach the report. '
    'Four wrong sentences on the live server (the Front garden saying "rear" three times, one double space) are corrected in the same update.',
])
para('Appendix A lists the 97 edited sentences that the app never prints, with your text, so you can see which edits had no effect.')

# ------------------------------------------------------------------ questions
heading('5. Questions (what we did unless you tell us otherwise)')
table([
    ['#', 'Point', 'Question'],
    ['1', '10', 'Grounds: we kept the lines of your sample (Topology, Front garden, Rear garden, Parking) inside one Grounds block. Do you want one single paragraph instead?'],
    ['2', '6', 'Construction: we joined the external and internal walls in one sentence, as in your sample. Is that what you want everywhere?'],
    ['3', '14', 'Inside Property / Other: which wording do you want for "Condition"? Your example is the bathroom sentence. Until you tell us we left the screen as it was.'],
    ['4', '17', 'Risks: Subsidence and Dampness each have a "repair and monitor" and an "investigate" version in your text. We made each version its own tick, so the surveyor picks one. Is that what you want?'],
    ['5', '10', 'The Front garden sentence said "The rear garden is landscaped"; we changed it to "front". Right?'],
    ['6', '3', 'Which mailbox should the report mails come from? We suggest noreply@francisblackstonesurveyors.com on your Google Workspace, with an "app password" that we enter in the server settings (see point 3). Or name another sending service.'],
    ['7', '22', 'Public house: Noisy Area has no "Public house" tick, and you asked us to remove it from Local Environment. Do you want a "public house" tick added to Noisy Area, so that the option is not lost?'],
    ['8', '22', 'Bus stop: on 12 December you renamed the Local Environment tick "Public house" to "Bus stop" in the form editor, and later asked for Public house to be removed. We removed the tick, so "Bus stop" is not on the form any more. Do you want "Bus stop" as a tick of its own (we would add it to Local Environment)?'],
], [1, 1.6, 14.4])

# ------------------------------------------------------------------ evidence
heading('6. How it was checked')
table([
    ['Check', 'Result'],
    ['Automated checks of the Inspection form and sentences', gate['inspection']],
    ['Automated checks of the Valuation form and sentences', gate['valuation']],
    ['Automated checks of the PDF and Word reports', gate['report_export']],
    ['Every sentence in every combination of ticks (permutation audit) and the phrase-portal checks', gate['audit']],
    ['All other checks of the app (screens, saving, sync, booking, e-mail sheet)', gate['other']],
    ['Server tests (mail, Word upload, editor session)', '634 pass'],
    ['The real app in a browser, every new screen of this report on the final build', '19 + 18 checks pass; pictures above'],
    ['The real PDF and Word reports from one survey with every changed screen filled in', 'Pages looked at one by one; the Word file reads the same as the PDF'],
    ['Sending the report from the real server code: PDF, Word, both, wrong file, no mail server', '12 checks pass'],
    ['The live form and phrase bank, dumped again right before the update', 'Form version 51 and sentences version 649: your 88 label edits and your 2 newer edits (the title "Property Location") are inside the new app version; the update adds 26 sentences, changes 13 that you had not edited, '
     'keeps every sentence you edited (4 are replaced by your 11 December wording), corrects 4 typos and carries 3 edits'],
    ['The live server after the update', 'Database column added, 8 program files identical to the tested ones, server running and healthy, mail request without login refused; sentences served = tested file (Home Survey version 650, Valuation version 35); portal build 0462053'],
    ['The new sentences against the live phrase bank', 'The 34 checks of this list run on the sentences the server serves: 31 pass; the 3 that differ are your own edits ("three-storey" with a hyphen, "in the lounge"), which we kept'],
    ['The finished phone app (version 27)', 'Opened and compared: the forms and sentences inside are identical to the tested ones; the new screens (Open in Google Maps, Edit on a computer, Remove from list) are inside'],
], [8.5, 8.5])
heading('What we could not check', size=12, before=6)
bullets([
    'The app on a real phone: we have no phone here. The pictures are the real app in a browser. Please try version 27 on a phone and tell us what you see.',
    'A live log-in test of the server: we have no password of yours and do not create users on your live system; the server checks above need no login.',
    'A real e-mail delivery: the server now hands mail to its own mail program, but we sent no real mail (it would reach a real person) and the sender address is still a placeholder; see "Where mail stands now" under point 3. We proved the part we control with a stand-in mail server.',
    'Point 19 on a phone: we could not make the Word sync fail in our tests. The fix comes from the cause found in the program (the Word file was never stored as the report); if it still goes wrong, tell us the job reference and the time.',
])

# ------------------------------------------------------------------ appendix
heading('Appendix A: your edited sentences that the app never prints (97)')
para('Key = the sentence in the phrase portal. "Your text" = what the portal held on 11 December. Editing these never changes a report; the portal marks them "Not used by the app".', size=9.5)
dead = json.load(open(os.path.join(HERE, 'edited_dead.json'), encoding='utf-8'))['edited_dead_unused']
bank = json.load(open(os.path.join(HERE, 'live_insp_bank_now.json'), encoding='utf-8'))
rows = [['#', 'Key', 'Your text']]
for i, k in enumerate(dead, 1):
    txt = ' '.join(re.sub(r'<[^>]+>', ' ', str(bank.get(k, ''))).split())
    rows.append([str(i), k.replace('}::{', '  /  ').strip('{}'), txt if len(txt) <= 120 else txt[:117] + '...'])
table(rows, [0.9, 6.2, 9.9], size=8)

doc.save(OUT)
print('saved', OUT)
