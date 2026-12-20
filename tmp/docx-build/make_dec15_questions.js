const fs = require('fs');
const {
  Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell, WidthType, ShadingType,
  BorderStyle, AlignmentType, HeadingLevel, LevelFormat, Header, Footer, PageNumber,
} = require('docx');

const FONT = 'Arial';
const NAVY = '1F3864';
const border = { style: BorderStyle.SINGLE, size: 4, color: 'BFBFBF' };
const borders = { top: border, bottom: border, left: border, right: border };
const TOTAL = 9026;

const run = (text, o = {}) => new TextRun({ text, font: FONT, size: o.size || 20, bold: !!o.bold, color: o.color || '000000', italics: !!o.italics });
const cell = (text, w, head) => new TableCell({
  width: { size: w, type: WidthType.DXA }, borders,
  margins: { top: 70, bottom: 70, left: 100, right: 100 },
  shading: head ? { type: ShadingType.CLEAR, fill: NAVY } : undefined,
  children: String(text).split('\n').map((line) => new Paragraph({ spacing: { after: 40 }, children: [run(line, { bold: !!head, color: head ? 'FFFFFF' : '000000', size: head ? 19 : 19 })] })),
});
const table = (widths, head, rows) => new Table({
  width: { size: TOTAL, type: WidthType.DXA }, columnWidths: widths,
  rows: [
    new TableRow({ tableHeader: true, cantSplit: true, children: head.map((t, i) => cell(t, widths[i], true)) }),
    ...rows.map((r) => new TableRow({ cantSplit: true, children: r.map((t, i) => cell(t, widths[i])) })),
  ],
});
const h = (t) => new Paragraph({ heading: HeadingLevel.HEADING_1, children: [new TextRun({ text: t, font: FONT })] });
const p = (t, o = {}) => new Paragraph({ spacing: { after: 120 }, children: [run(t, { size: 21, ...o })] });
const bullet = (t) => new Paragraph({ numbering: { reference: 'bul', level: 0 }, spacing: { after: 50 }, children: [run(t, { size: 21 })] });

const rows = JSON.parse(fs.readFileSync('E:/survey-scriber/tmp/docx-build/dec15_rows.json', 'utf8'));
const mapping = JSON.parse(fs.readFileSync('E:/survey-scriber/tmp/docx-build/dec15_mapping.json', 'utf8'));
const tidy = (s) => s.split(' > ').filter((x, i, a) => i === 0 || x !== a[i - 1]).join(' > ');

const done = [
  'Wood-boring insects (Woodwork > Infestation): the sentence now prints when the Location box is left empty. Before, an empty Location removed the whole sentence. If a Location is typed it is still added ("... in the loft").',
  'Survey duration: the time was only saved when the app was put away, so a report could show a number that was hours old. It is now saved every 30 seconds. See question 8 for how it is counted.',
  'Create form: Property Type "Other" now has a text box, as the booking form has had since 7 December.',
  'Ceilings and Walls and Partitions: the report now prints the words you typed as the label (for example "plasterboard" and "lath and plaster", "painted, rendered and tiled"). Your wording of the description sentences is unchanged.',
  'Valuation, Property Inspection: a Notes box on every screen that had none (19 screens, so all 22 have one). What is typed is printed after the sentences of that screen, in your words, with a capital letter and a full stop.',
  'Valuation, Chimney Stacks: "Removed chimney or pots" with the locations (front, rear, side, centre) and the work (removed, altered, covered over with roofing). It reads: "Removed chimney or pots: The chimney stack(s) or pots to the front and rear have been removed and altered."',
  'Valuation, Main Walls: the Thickness box is removed. The description reads without it; a survey that already has a thickness typed still prints it.',
  'Extractor fan, Kitchen (Built In Fittings) and Bathroom: the option "No Fan Installed" with "No extractor fan is installed.", and a Condensation choice on each with your two sentences (No condensation noted / Condensation noted).',
  'Drainage: "Inspection chamber not found" (before Not inspected) and "S/V not inspected" (before the soil and vent pipe details), each with your sentence. Walls and Partitions > Condensation: "No condensation found" with your sentence.',
  'Fireplaces: Blocked Fireplace, Removed CB and Boiler Flue are back under the Fireplaces group (they were under Repairs).',
  'Signature: the name box starts with the name of the logged-in user and the role with Surveyor, so it is not typed each time. The roles are Surveyor, Inspector, Other first, then the others.',
  'Booking: when the time is outside the working hours or over another booking, the app tells you why and asks "Book anyway?". Yes makes the booking and marks it. A day the surveyor is marked not available, a past date and an end before the start stay refused. This needs the server to be updated as well.',
  'Report headings: "Services and installations", "External grounds and structures" and "Legal and documentary enquiries" are now the titles in the report tree, so Level 2 and Level 3 print the same words; you can change them in the web admin.',
  'Inspection considerations: your guide is in the bank for 34 groups and screens, with a Level 2 and a Level 3 version (Level 3 holds the Level 2 reminders and adds yours). Which guide section sits on which screens is our choice: see the mapping list we send with this file; please correct it.',
];

const questions = [
  ['1', 'Words from your labels. In the Appendix there are 87 options where the label you typed in the web admin is different from the word the report prints. Today only Ceilings and Walls and Partitions print your label. For each row, should the report print your label? Please write Yes or No in the last column.',
    'For some options your label is the text of the form ("double glazing") while our sentence needs the short word ("double glazed units"). We cannot tell which you mean. Where you say Yes, we also check that your sentence reads well with the label (for example "constructed of single skin brick walls." needs the word "wall(s)" taken out of the sentence).'],
  ['2', 'Garage. Under H1 Garage > Garage there are two screens with the same name "Garage". One has the garage type, walls, roof, floor, doors and defects (76 fields); every garage sentence comes from it. The other has only the condition rating and the note (8 fields). You asked to delete the first one. Which screen should stay? And for "The property incorporates a single detached garage.": please give the choices (single / double, detached / semi-detached / integral ...) and the sentence as you want it.',
    'Deleting the 76-field screen would remove the options and the sentences, and the answers already saved on it.'],
  ['3', 'Internal alterations ("Removed Wall"). Your line reads "has been {IA_STATE} removed from the {IA_LOCATION} kitchen". Please write the final sentence in full and show each choice as a list, for example: "... an internal wall has been [removed / partially removed / altered] ...", and say which room list it uses.',
    'Today the state and the room are two separate sentences; we do not want to guess how they join.'],
  ['4', 'Valuation, "Add concrete to type". Which type field do you mean? In Main Walls the construction type already lists Concrete (and Precast concrete panels).', 'We could not find a type list without Concrete that fits.'],
  ['5', 'Valuation, Main Walls "multiple entry". Do you mean (a) tick more than one construction type on the one entry, for example brick and timber frame, with one sentence that lists them, or (b) a second Main Walls entry for a part of the house, for example the extension? If (a), please write the sentence for two types.',
    'The form has one list of wall types and the sentences are built on one type. We removed the Thickness box and built nothing else.'],
  ['6', 'Valuation, "Add not inspected to all Property Inspection sections". Please give the wording of the Not inspected sentence (one sentence for all screens, or one for each screen).',
    'The Valuation wording has no general "not inspected" sentence and we do not write wording for you. Only Electricity has such an option today.'],
  ['7', 'Valuation, Removed chimney or pots. The Inspection report adds a sentence for your legal adviser after the first one. Do you want it in the Valuation as well? The Inspection list has three kinds of work (removed, altered, covered over with roofing); your line listed "covered" twice. Is the third one right as it is?',
    'We used only the first sentence, which is the one you wrote.'],
  ['8', 'Survey duration. You were on site for 2.5 hours and it showed 22 minutes. We now count the time the survey is open with the app in front of you, including short breaks to the camera or a pop-up message; the count stops when the phone is locked or another app is in front. Is that how you want it counted, or should it be the time from opening the survey to exporting it?',
    'This changes what the report prints under Survey Duration.'],
  ['9', 'Inspection did not open without internet. Which button did you press (the survey list, a booking, the survey card)? Was the survey created from a booking or on the phone? Which app version is installed (see About)?',
    'The inspection tree and the phrase bank are kept on the phone and should open offline; a survey made from a booking may not be on the phone until the first synchronisation. We need to see which case this is.'],
  ['10', 'Level 3, from your answers of 15 December:\n(a) "Keep - Select Survey Type": do you want the Level 2 / Level 3 choice on the create form kept as built?\n(b) The lines "Keep" and "." stand alone: which questions do they answer?\n(c) RICS review of the sample report (question 6 of the report) and the final sign-off (question 10): who and when?\n(d) Three sentences name the Level 2 survey ("cannot be fully inspected during a Home Survey", "The Home Survey is a visual inspection only", "outside the scope of a Level 2 Home Survey"). In a Level 3 report should they stay or be changed?\n(e) The guide asks Level 3 to explain probable causes; your answer says the AI must not invent causes. May the AI name a probable cause only where the surveyor\'s Notes give it?\n(f) The guide (section 5) describes a limitation record: element, location, reason, extent, next step. Do you want it now or later?',
    'Each one changes what we build next for Level 3.'],
  ['11', 'Woodwork, "Add next to Rocking handrail: No handrail". The staircase open risers sentence you pasted is already in the app: the screen "Open Threads" (tick "Open risers (no handrails)") sits beside "Rocking Handrails" under Woodwork. In your own live bank it now reads "Open Risers: The staircase incorporates open risers ...". What should we add: a tick named "No handrail" with that sentence, a different label, or something else?',
    'We did not want to guess and add a second sentence for the same finding.'],
  ['12', 'Extractor fan options. Bathroom reads "Working extractor fan / Fan not working / No Fan Installed" and Kitchen "Operating / Not operating / No Fan Installed" (the new option is the last one). You wrote "Working fan / Fan not working / No Fan Installed" for both. Should we rename the first two on both screens? The Kitchen sentence reads "The kitchen extractor fan was operating ...".',
    'A new name changes the words the existing sentences print.'],
  ['13', 'Level 3 section order. Level 3 keeps its own order of sections (About Inspection, About Property, Outside, Grounds, Inside, Services, Rooms, Legal, Risks ...). Your answer says both levels keep the same report structure. Should Level 3 use the Level 2 order?',
    'Only the three headings are shared today.'],
  ['14', 'Inspection considerations. (a) Please check the list of which guide section is on which screens. (b) Sections 4 (cross-element prompts), 5 (limitation record) and 6 (Level 3 reporting depth) of the guide are not about one element. Where should they appear: on the overview, on each Limitations screen, or only as a final check list?',
    'The card shows per screen; these three have no screen of their own.'],
];

const doc = new Document({
  styles: {
    default: { document: { run: { font: FONT, size: 21 } } },
    paragraphStyles: [
      { id: 'Title', name: 'Title', basedOn: 'Normal', run: { font: FONT, size: 38, bold: true, color: NAVY }, paragraph: { spacing: { before: 0, after: 100 } } },
      { id: 'Heading1', name: 'Heading 1', basedOn: 'Normal', next: 'Normal', quickFormat: true, run: { font: FONT, size: 26, bold: true, color: NAVY }, paragraph: { spacing: { before: 300, after: 120 }, keepNext: true, outlineLevel: 0 } },
    ],
  },
  numbering: { config: [{ reference: 'bul', levels: [{ level: 0, format: LevelFormat.BULLET, text: '\u2022', alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 540, hanging: 270 } } } }] }] },
  sections: [{
    properties: { page: { size: { width: 11906, height: 16838 }, margin: { top: 1134, right: 1440, bottom: 1134, left: 1440 } } },
    headers: { default: new Header({ children: [new Paragraph({ alignment: AlignmentType.RIGHT, children: [run('SurveyScriber: your edits of 15 December 2026', { size: 16, color: '7F7F7F' })] })] }) },
    footers: { default: new Footer({ children: [new Paragraph({ alignment: AlignmentType.CENTER, children: [new TextRun({ children: ['Page ', PageNumber.CURRENT, ' of ', PageNumber.TOTAL_PAGES], font: FONT, size: 16, color: '7F7F7F' })] })] }) },
    children: [
      new Paragraph({ style: 'Title', children: [new TextRun({ text: 'Your edits of 15 December: what is done and what we need from you', font: FONT })] }),
      p('20 December 2026. We read your three files (the Level 2 and Valuation list, your answers to the Level 3 report, and the Inspection completeness guide). Everything in section 1 was checked with automated tests and, for the Valuation items, in a report made through the real report process. It has not been tried on a phone yet.'),

      h('1. Done (in the next app version, not yet on your phone)'),
      ...done.map(bullet),
      p('Valuation: the form of the Valuation changed, so it has a new form version. Surveys already saved print as before.', { italics: true }),

      h('2. Why some words did not follow your changes'),
      p('In the report, a ticked box prints a word that is fixed inside the app for that sentence. Your label is what the surveyor sees on the form. For dropdown lists the report already prints your label. For tick boxes it did not, so after you edited a label and the sentence in the web admin, the sentence and the word no longer matched (Ceilings printed "plaster and plasterboard" for "plasterboard" and "lath and plaster"). We have switched on "print the label" for Ceilings and Walls and Partitions. For all other tick boxes we need your answer to question 1, because the same switch would break some sentences.'),

      h('3. Questions'),
      table([500, 5100, 3426], ['#', 'Question', 'Why we ask'], questions),

      h('4. Still to come'),
      bullet('The whole-survey summary of related defects at Level 3 (causes, extent, repair, priority). It is a new AI feature and depends on your answer to question 10(e).'),
      bullet('Valuation: Not inspected and Main Walls multiple entry, after your answers to questions 5 and 6.'),
      p('We also owe you the "Singular and plural" sheet (45 sentences): you could not find it because we did not attach it. We will send it as a clean Word sheet.'),

      new Paragraph({ pageBreakBefore: true, children: [] }),
      h('Appendix: words printed today and your labels (question 1)'),
      p('"Follows label?" says whether the report prints your label today. Please write Yes or No in the last column for the rows that say No.'),
      table([2900, 1700, 1900, 1100, 1426], ['Where', 'Printed today', 'Your label', 'Follows label?', 'Should it? (Yes / No)'],
        rows.map((r) => [tidy(r.where), r.printed, r.label, r.follows ? 'Yes' : 'No', ''])),
      new Paragraph({ pageBreakBefore: true, children: [] }),
      h('Appendix B: where the Inspection considerations show (question 14a)'),
      p('A group stands for every screen under it. Please correct any row.'),
      table([3300, 5726], ['Guide section', 'Shown on'], mapping.map((m) => [m.section, m.shown])),
    ],
  }],
});

Packer.toBuffer(doc).then((buf) => {
  fs.mkdirSync('E:/survey-scriber/docs/client-edits-dec15', { recursive: true });
  const out = 'E:/survey-scriber/docs/client-edits-dec15/SurveyScriber_Dec15_Done_and_Questions_20Dec2026.docx';
  fs.writeFileSync(out, buf);
  console.log('written', buf.length);
});
