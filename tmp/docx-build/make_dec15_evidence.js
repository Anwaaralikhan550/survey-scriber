// Evidence document for the client: every line of her three files of 15 Dec 2026 with its status and proof.
// Inputs: engine_outputs.json (what the app prints, from test/tool/dec15_evidence_dump_test.dart), dec15_evidence_rows.json
// (her sentences compared word for word with the app), dec15_rows.json / dec15_mapping.json (appendices), gate_numbers.json.
const fs = require('fs');
const {
  Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell, WidthType, ShadingType, ImageRun, TableLayoutType,
  BorderStyle, AlignmentType, HeadingLevel, LevelFormat, Header, Footer, PageNumber,
} = require('docx');

const FONT = 'Arial';
const NAVY = '1F3864';
const border = { style: BorderStyle.SINGLE, size: 4, color: 'BFBFBF' };
const borders = { top: border, bottom: border, left: border, right: border };
const TOTAL = 9026;
const ROOT = 'E:/survey-scriber';

const STATUS = {
  done: { label: 'DONE NOW', color: '2E7D32' },
  already: { label: 'ALREADY IN THE APP', color: '1565C0' },
  part: { label: 'PART DONE', color: 'B26A00' },
  answer: { label: 'NEEDS YOUR ANSWER', color: 'C62828' },
  answered: { label: 'ANSWERED', color: '555555' },
  notours: { label: 'NOT A SURVEYSCRIBER FAULT', color: '6A1B9A' },
};

const run = (text, o = {}) => new TextRun({ text, font: FONT, size: o.size || 20, bold: !!o.bold, color: o.color || '000000', italics: !!o.italics });
const paras = (text, o = {}) => String(text).split('\n').map((line) => new Paragraph({ spacing: { after: 40 }, children: [run(line, o)] }));
const cell = (content, w, head) => {
  const c = typeof content === 'object' && content !== null ? content : { t: content };
  return new TableCell({
    width: { size: w, type: WidthType.DXA }, borders,
    margins: { top: 70, bottom: 70, left: 100, right: 100 },
    shading: head ? { type: ShadingType.CLEAR, fill: NAVY } : undefined,
    children: paras(c.t, { bold: head || c.bold, color: head ? 'FFFFFF' : (c.color || '000000'), size: 18 }),
  });
};
const table = (widths, head, rows) => new Table({
  width: { size: TOTAL, type: WidthType.DXA }, columnWidths: widths, layout: TableLayoutType.FIXED,
  rows: [
    new TableRow({ tableHeader: true, cantSplit: true, children: head.map((t, i) => cell(t, widths[i], true)) }),
    ...rows.map((r) => new TableRow({ cantSplit: false, children: r.map((t, i) => cell(t, widths[i])) })),
  ],
});
const h = (t) => new Paragraph({ heading: HeadingLevel.HEADING_1, children: [new TextRun({ text: t, font: FONT })] });
const h2 = (t) => new Paragraph({ heading: HeadingLevel.HEADING_2, children: [new TextRun({ text: t, font: FONT })] });
const p = (t, o = {}) => new Paragraph({ spacing: { after: 120 }, children: [run(t, { size: 21, ...o })] });
const bullet = (t) => new Paragraph({ numbering: { reference: 'bul', level: 0 }, spacing: { after: 50 }, children: [run(t, { size: 21 })] });

// ---- data
const eo = JSON.parse(fs.readFileSync(`${ROOT}/tmp/client-edits-2026-12-21/engine_outputs.json`, 'utf8'));
const cmp = Object.fromEntries(JSON.parse(fs.readFileSync(`${ROOT}/tmp/docx-build/dec15_evidence_rows.json`, 'utf8')).map((r) => [r.id, r]));
const out = Object.fromEntries(eo.inspection.map((r) => [r.id, r.printed.join('\n')]));
const gate = JSON.parse(fs.readFileSync(`${ROOT}/tmp/docx-build/gate_numbers.json`, 'utf8'));
const labels = JSON.parse(fs.readFileSync(`${ROOT}/tmp/docx-build/dec15_rows.json`, 'utf8'));
const mapping = JSON.parse(fs.readFileSync(`${ROOT}/tmp/docx-build/dec15_mapping.json`, 'utf8'));
const tidy = (s) => s.split(' > ').filter((x, i, a) => i === 0 || x !== a[i - 1]).join(' > ');
const same = (id) => (cmp[id] && cmp[id].identical ? 'identical to your text, word for word (compared by a program)' : 'NOT identical: see note');
const q = (s) => `\u201C${s}\u201D`;

// ---- questions (numbered in order; rows refer to them by key)
const oldSrc = fs.readFileSync(`${ROOT}/tmp/docx-build/make_dec15_questions.js`, 'utf8');
const oldQ = eval(oldSrc.match(/const questions = (\[[\s\S]*?\n\]);/)[1]);
const oq = (n) => oldQ.find((r) => r[0] === String(n));
const questions = [
  { key: 'labels', ask: oq(1)[1], why: oq(1)[2] },
  { key: 'garage', ask: oq(2)[1], why: oq(2)[2] },
  { key: 'f6', ask: 'F6 Built In Fittings. Your line says "This should populate from F Inside Property > F6 Built In Fittings > Built In Fittings". Which sentence or words in the report did not come from the form? Please send the sentence you saw in the report and what was ticked.', why: 'The words printed by tick boxes follow your labels only on Ceilings and Walls today (see question 1). We cannot see from the line which words you mean.' },
  { key: 'alterations', ask: oq(3)[1], why: oq(3)[2] },
  { key: 'concrete', ask: oq(4)[1], why: oq(4)[2] },
  { key: 'multi', ask: oq(5)[1], why: oq(5)[2] },
  { key: 'notinsp', ask: oq(6)[1], why: oq(6)[2] },
  { key: 'legal', ask: oq(7)[1], why: oq(7)[2] },
  { key: 'duration', ask: oq(8)[1], why: oq(8)[2] },
  { key: 'offline', ask: oq(9)[1], why: oq(9)[2] },
  { key: 'l3', ask: oq(10)[1], why: oq(10)[2] },
  {
    key: 'risers',
    ask: `Open risers. The sentence you pasted is already in the app (see section 4, File 1, line 5). Its heading is ${q('No handrails:')}; yours is ${q('No handrail:')}. The tick is called ${q('Open risers (no handrails)')} on a screen called ${q('Open Threads')}, next to ${q('Rocking Handrails')}. In your own live bank of 14 December it now reads ${q('Open Risers: The staircase incorporates open risers ...')}. What should we add or rename: a tick named ${q('No handrail')}, a different screen title, or something else?`,
    why: 'We did not want to guess and add a second sentence for the same finding.',
  },
  { key: 'fan', ask: oq(12)[1], why: oq(12)[2] },
  {
    key: 'order',
    ask: 'Section order in the web admin. Level 2 and Level 3 now list the sections in the same order, and the headings can be changed in the report tree. The order itself is fixed inside the app for both levels. You wrote that the report structure should stay configurable through the report tree. Do you want the order of the sections to be editable in the web admin?',
    why: 'Today you can rename a section heading in the web admin but not move a section.',
  },
  { key: 'guide', ask: oq(14)[1], why: oq(14)[2] },
  {
    key: 'proptype',
    ask: 'Create form, Property Type "Other". The box now exists and takes text, but the survey has no Property Type of its own, so what is typed there is not stored or printed anywhere (this was also true for the list choices before). Should the Property Type chosen on the create form be saved with the survey and fill the Property Type in the report (About Property)?',
    why: 'It needs a new field on the survey, so we ask before we add it.',
  },
  {
    key: 'plural',
    ask: 'Singular and plural. Appendix C lists the 45 sentences with our draft wording for one and for several. Please approve or correct each row. Appendix D lists the 31 sentences where the app records no list and no count, for example "The wall(s) may be affected by rising damp". For these, do you want a small One / Several question on the screen, or should they keep the "(s)"?',
    why: 'You wrote that in some of these a count is not required because choosing several options already means plural. That is true where the screen has a list to tick; these 31 have none, so there is nothing to count.',
  },
];
const qn = Object.fromEntries(questions.map((x, i) => [x.key, i + 1]));
const Q = (key) => `question ${qn[key]}`;

// ---- file 1
const f1 = [
  ['Kitchen / Extractor Fan: Working fan, Fan not working, No Fan Installed', 'done',
    `New last choice ${q('No Fan Installed')}. The app prints:\n${q(out.kitchen_no_fan)}\nThis is ${same('kitchen_no_fan')}.\nThe other two choices keep their names (Operating / Not operating): see ${Q('fan')}.`],
  ['Kitchen: No condensation noted / Condensation noted', 'done',
    `A Condensation choice under the fan with your two sentences. The app prints:\n${q(out.kitchen_cond_none)}\n${q(out.kitchen_cond_yes)}\nBoth ${same('kitchen_cond_none')}.`],
  ['Bathroom / Extractor Fan: Working fan, Fan not working, No Fan Installed', 'done',
    `New last choice ${q('No Fan Installed')}. The app prints: ${q(out.bath_no_fan)}\nThis is ${same('bath_no_fan')}.`],
  ['Bathroom: the same two condensation sentences', 'done',
    `The same two sentences as the Kitchen, under the Bathroom fan. Both ${same('bath_cond_none')}.`],
  ['Woodwork: add next to Rocking handrail, No handrail (open risers)', 'already',
    `It was already in the app: Inside Property > Woodwork > screen ${q('Open Threads')}, tick ${q('Open risers (no handrails)')}, next to ${q('Rocking Handrails')}.\nThe app prints (bundled wording):\n${q(out.open_risers)}\nAfter the heading it is identical to your text. The heading differs: yours ${q('No handrail:')}, the app ${q('No handrails:')}. We built nothing new because we cannot tell what you did not find: see ${Q('risers')}.`],
  ['Infestation / Wood boring insect: no sentence generated', 'done',
    `Cause: the sentence needed all four boxes, including the typed Location; an empty Location removed the whole sentence. Now severity, activity and parts are enough.\nTicked: minor, active, staircase, no Location:\n${q(out.wood_boring_no_location)}\nWith the Location ${q('loft')}: ...in parts of the staircase in the loft. The extent of any concealed damage...\nFrom ${q('The extent of any concealed damage')} to the end the sentence is ${same('wood_boring')}; before that your wording has the ticked choices filled in.`],
  ['Drainage, Soil and vent pipe: add S/V not inspected before the found details', 'done',
    `New tick ${q('S/V not inspected')} placed before the pipe details. The app prints:\n${q(out.svp_not_inspected)}\nThis is ${same('svp_not_inspected')}.`],
  ['F3 Walls and Partitions, Description: finishes should read painted, rendered ...\n(also: "paint, plaster and paper lining finishes")', 'done',
    `Cause: a ticked box printed a word fixed inside the app, not the label you typed in the web admin. Walls (construction and finish) and Ceilings (materials) now print your labels.\nBefore: ${q(out.walls_before)}\nNow: ${q(out.walls_after)}\nThe other 77 options where label and printed word differ are in Appendix A: ${Q('labels')}.`],
  ['Fireplaces / Repairs: move Blocked Fireplace, Removed CB and Boiler Flue back to Fireplaces', 'done',
    'The three screens are under the Fireplaces group again (they were under Repairs). Checked in the form tree by a test: Blocked Fireplace, Removed CB and Boiler Flue all sit under the Fireplaces group. Their sentences are unchanged.'],
  ['F6 Built In Fittings: should populate from F6 > Built In Fittings', 'answer',
    `We could not tell which words did not populate. ${Q('f6')}.`],
  ['Garage: should populate from H1 Garage; delete activity_grounds_garage', 'answer',
    `Two screens are called Garage; the one you asked to delete holds every garage option and sentence, so we did not delete it. ${Q('garage')}.`],
  ['Signature: default Surveyor name from the user profile; role Surveyor / Inspector / Other', 'done',
    'The signature page starts with the name of the logged-in user and the role Surveyor. The role list starts with Surveyor, Inspector, Other, then the older ones (Client, Witness, Property Owner, Tenant, Contractor). Old signatures with no name still print "Unknown". Checked by automated tests of the signature page and of the role list.'],
  ['Creating booking: Property Type / Other has no text box', 'done',
    `The booking page has had the box since 7 December. The create-survey form did not; it has it now (tested: choose Other, the box appears, the typed text is kept, choosing another type hides it).\nThe typed text is not stored on the survey, as the survey has no Property Type field: ${Q('proptype')}.`],
  ['Survey duration: 2.5 hours recorded as 22m', 'done',
    `Cause: the time was saved only when the app was put away, so a report could show an old number; the timer also stopped on every short interruption. Now it is saved every 30 seconds, a short interruption (camera, message) still counts, a locked phone or another app in front does not. Checked by a simulated test: 10 minutes leave a saved value within 30 seconds of 10 minutes without any pause. How it should be counted is for you to confirm: ${Q('duration')}.`],
  ['Garage: "The property incorporates a detached." and "many instances"; add single / double', 'answer',
    `Cause found: the word printed is fixed in the app (${q('a detached')}) while your bank sentence expects the label text. We did not switch the Garage words to your labels, because the Garage screens question is open and some of your Garage sentences only read well with the short word. Single / double needs the list of choices from you. ${Q('garage')} and ${Q('labels')}.`],
  ['Ceilings: generated sentence is missing "lath"', 'done',
    `Before (plasterboard and lath and plaster ticked): ${q(out.ceilings_before)}\nNow: ${q(out.ceilings_after)}`],
  ['Removed Wall: Internal alteration and Alteration location combined', 'answer',
    `Your line has two placeholders in one sentence, and the final sentence is not written out. ${Q('alterations')}.`],
  ['Drainage: add before Not inspected: Inspection chamber not found', 'done',
    `New tick ${q('Inspection chamber not found')}, placed before ${q('Inspection chamber not inspected')}. The app prints:\n${q(out.chamber_not_found)}\nThis is ${same('chamber_not_found')}.`],
  ['Walls and Partitions / Condensation: add No condensation found', 'done',
    `New tick ${q('No condensation found')} as the first choice. The app prints:\n${q(out.walls_no_condensation)}\nThis is ${same('walls_no_condensation')}.`],
  ['Valuation: add Notes to all Property Inspection sections that have none', 'done',
    'All 22 screens of Valuation > Property Inspection have a Notes box (19 got a new one). What is typed prints after the sentences of that screen, in the surveyor\'s own words, with a capital letter and a full stop. Example from a real report: typed ' + q('gutter to the rear is being replaced') + ', printed ' + q('Gutter to the rear is being replaced.') + ' under Rainwater Goods (Figure 1 below).'],
  ['Valuation: add Removed chimney or pots', 'done',
    `On Chimney Stacks: locations front / rear / side / centre, work removed / altered / covered over with roofing. Ticked front, rear, removed, covered over:\n${q(eo.valuation.removed_pots.printed.join(' '))}\nOnly the first sentence is used, as you wrote it; the legal adviser sentence is ${Q('legal')}. Figure 1 shows it in a real report.`],
  ['Question: does the survey tree include the valuation?', 'answered',
    'No. The Valuation has its own form tree and its own phrase bank, separate from the Home Survey. That is why the items under your Valuation heading needed separate work, and why a change to the Home Survey form does not change the Valuation.'],
  ['Valuation, Main Walls: should be multiple entry (remove wall thickness)', 'part',
    `The Thickness box is removed (an old survey that has a thickness typed still prints it). Multiple entry is not built: ${Q('multi')}.`],
  ['Creating Inspection / Valuation: allow the user to override double booking and outside working hours', 'done',
    'When the time is outside working hours or over another booking, the server still refuses first, now with the reasons; the app shows them and asks "Book anyway?" (Change the time / Book anyway). Yes makes the booking and marks it as overridden. A day the surveyor is marked not available, a date in the past and an end before the start stay refused. Checked by: 4 app tests, the server tests, and the database change run on a real PostgreSQL 16 (a normal second booking at the same start is rejected; marked ones are allowed). The server part is live since 21 December; the app part comes with version 29.'],
  ['Valuation: add concrete to type; add not inspected to all Property Inspection sections', 'answer',
    `Concrete: the Main Walls type already lists Concrete, so we do not know which list you mean: ${Q('concrete')}. Not inspected: there is no general sentence and none was given: ${Q('notinsp')}.`],
  ['Screenshot under Web Admin: Suggest wording says "The AI assistant is not available right now"', 'notours',
    'Not a fault in the page. The AI on our server is switched off because Google refuses the access key stored on the server ("permission denied", at every start of the server). While that is so, Suggest wording and every other AI feature shows this message and the report stays unchanged. It needs a working key to be put on the server. The heading "Risks" in your file has nothing written under it.'],
];

// ---- file 2
const f2 = [
  ['Create form: Level 2 Home Survey / Level 3 Building Survey', 'already', 'Built on 18 December: the create form has the choice, and a booking of type Building Survey makes a Level 3 survey. Your answer "Keep - Select Survey Type" means we leave it as built.'],
  ['Level 3 stored and synchronised on its own, apart from Level 2', 'already', 'Built on 18 December and on the live server since then: each survey carries its level to the server and back, and existing surveys stay Level 2. Not yet tried on a phone: app version 28 is not installed anywhere.'],
  ['Three headings applied to both Level 2 and Level 3', 'done', 'Services and installations, External grounds and structures and Legal and documentary enquiries are now the titles in the report tree, so Level 2 and Level 3 print the same words and you can change them in the web admin. Checked by tests that build a Level 2 and a Level 3 report.'],
  ['Level 3 surveys open in the desktop editor as report type L3; same for Level 2', 'already', 'Built on 18 December: a Level 3 report is filed as type L3, and the accepted commentary goes to the editor as ordinary paragraphs and comes back unchanged (test of the whole flow).'],
  ['Where can I find the 45 sentences and our decision on the 31?', 'part', `Appendix C (45 sentences, our draft for one and for several) and Appendix D (the 31) are in this file. They need your decisions: ${Q('plural')}.`],
  ['Inspection considerations card: provided', 'done', `Your guide is published as the reminders (version 2, 21 December): 34 groups and screens, each with a Level 2 and a Level 3 version (68 entries; Level 3 holds the Level 2 reminders plus your additional depth). Your words are only split into one reminder per line. Checked by tests (every entry belongs to a screen or group of the form; Level 3 contains every Level 2 line). Which guide section sits on which screen is our choice: ${Q('guide')}.`],
  ['YES, add to WebAdmin: a portal tab for editing the reminders', 'done', 'New page "Inspection reminders" under Phrase banks. It shows every screen or group that has reminders, with its name from the form; you edit the lines for All levels, Level 2 and Level 3, add a screen from a list of the form, switch a level off for a screen, and publish. Tested with 24 new automated checks of its logic and of the file it publishes; it was run against a simulated page, not yet in a real browser. It is on the web admin now (21 December); the reminders it edits are version 2, with your guide in them.'],
  ['Our agreed approach: one shared phrase bank; Level 2 from the answers; Level 3 = AI combines the Level 2 sentence with the Notes; no Notes keeps the Level 2 wording; no invented findings', 'already', 'This is how Level 3 was built on 18 December. The AI is given the recorded choices, the Level 2 sentences and the Notes of that screen, and its answer is checked by the server before the surveyor sees it: every paragraph must refer to something recorded, no invented figure, causes only as possibilities, no condition rating. The surveyor reads, edits and accepts; only accepted text goes into the report. We changed none of the 14 Level 2 sections for Level 3.'],
  ['Do you know how much this is costing me? (AI: is the existing Gemini service and monthly budget acceptable?)', 'answered', 'We cannot give a figure today: no AI request is being served, because Google refuses the key on the server. Once a working key is in place every request is counted and logged on the server (answers are also kept so the same request is not paid for twice), so we can then tell you the number of requests per month. Please tell us the monthly amount you accept.'],
  ['YES - build an offline queue. "I tried to open a few times with no internet and it did not open inspection."', 'part', `Offline queue: DONE NOW for the Level 3 AI commentary. If the phone has no internet when you ask for the commentary of a screen, the screen says Queued, the request is kept on the phone (it survives closing the app), and it is sent when the internet returns or the app starts online. The text then waits on that screen for your review like any other; nothing is accepted for you. A server error is tried again up to 3 times. Tested with 17 new automated checks and 2 on the card. Opening an inspection with no internet: we have not seen this fail; ${Q('offline')}.`],
  ['Priority terms the same for L2 / L3 (Immediate, Urgent, Short-term, Planned, Monitor, Investigate)', 'already', 'Live since 4 and 5 December; checked on 18 December that all six terms print in a Level 3 report exactly as in Level 2.'],
  ['Lines that stand alone: "Keep" and "."', 'answer', `We do not know which questions they answer: ${Q('l3')} (b).`],
  ['A Level 3 survey is sent to the server and read back as Level 3; the database upgrade keeps existing surveys as Level 2', 'already', 'As built on 18 December. Note: an app older than version 28 that updates a Level 3 survey turns it into a Level 2 survey on the server, so Level 3 must only be used on phones with version 28 or later.'],
  ['Level 3 gives more analytical depth from the Notes and from the completeness assistance', 'already', 'The Notes feed the commentary (see the approach above) and the completeness card (Settings > Survey Preferences > Inspection Reminders, off by default) shows the reminders per screen.'],
  ['Related defects across sections: when all is recorded, AI cross-checks and writes a summary of causal relations, extent, repair and priority', 'answer', `Not built. Today the AI of one screen is shown the screens that belong with it (six relations) and may point out a possible relationship, but it may not conclude that one defect caused another. A whole-survey summary is a new feature and, written the way your line reads, would have to name causes: ${Q('l3')} (e).`],
  ['Unified phrase bank for Level 2 and Level 3 (statement)', 'already', 'There is one phrase bank and one form tree for both levels; nothing was duplicated.'],
  ['Report headings: which sections belong under each heading of section 4.3? ("not required because of the below explanation")', 'answered', 'Understood: not required, the question is closed. Level 2 and Level 3 keep the same report structure.'],
  ['Both levels keep the same report structure, report tree, phrase bank and report generation', 'already', 'Level 2 and Level 3 list the sections in the same order (A, D, E, H, F, G, R, I, J, K, O). This was the case already; it is now pinned by a test, so it cannot drift apart unnoticed.'],
  ['The report structure should stay configurable through the report tree, not hard-coded in the app', 'part', `Section headings are in the report tree (changeable in the web admin). The order of the sections is fixed in the app, the same for both levels: ${Q('order')}.`],
];

// ---- file 3
const f3 = [
  ['The completeness guide as Inspection considerations content', 'done', 'See file 2, line 6. 68 entries, your wording only split into one reminder per line.'],
  ['Which guide section appears on which screens', 'answer', `Our choice, listed in Appendix B: ${Q('guide')}.`],
  ['Guide sections 4 (cross-element prompts), 5 (limitation record) and 6 (Level 3 reporting depth)', 'answer', `Not about one element, so no screen to put them on: ${Q('guide')}.`],
];

const all = [...f1, ...f2, ...f3];
const count = (rows, k) => rows.filter((r) => r[1] === k).length;
const summaryRows = [
  ['File 1: Level 2, Valuation, Web Admin list', ...Object.keys(STATUS).map((k) => String(count(f1, k))), String(f1.length)],
  ['File 2: your Level 3 answers', ...Object.keys(STATUS).map((k) => String(count(f2, k))), String(f2.length)],
  ['File 3: completeness guide', ...Object.keys(STATUS).map((k) => String(count(f3, k))), String(f3.length)],
  ['All lines', ...Object.keys(STATUS).map((k) => String(count(all, k))), String(all.length)],
];

const lineTable = (rows, startNo) => table([450, 2500, 1350, 4726], ['No', 'Your line', 'Status', 'What the app does now, and how we know'],
  rows.map((r, i) => [String(startNo + i), r[0], { t: STATUS[r[1]].label, bold: true, color: STATUS[r[1]].color }, r[2]]));

// ---- appendices C and D
const md = fs.readFileSync(`${ROOT}/docs/grammar-proposals-2026-12-18.md`, 'utf8').split('\n').filter((l) => /^\| [a-z0-9_]+ \| `/.test(l));
const proposals = md.map((l) => l.split(' | ').map((s) => s.replace(/^\| /, '').replace(/ \|$/, '')));
const lead = (s) => (s.match(/^([^:]{1,40}):/) || [null, ''])[1];
const audit = fs.readFileSync(`${ROOT}/docs/grammar-audit-s-entries-2026-12-18.txt`, 'utf8').split('\n').filter((l) => l.startsWith('open')).map((l) => l.split(' | '));
const noCount = audit.filter((r) => r[4].trim() === 'lists=');
const bank = JSON.parse(fs.readFileSync(`${ROOT}/assets/property_inspection/phrase_texts.json`, 'utf8'));
// The note column of the proposals, said in plain words.
const plainNote = (raw) => (raw || '').replace(/\s*\|\s*$/, '').split(';').map((x) => x.trim()).filter(Boolean).map((x) => {
  if (x === 'check the verb') return 'Please check the verb (is / are, has / have).';
  if (x === 'several (s) in one sentence') return 'The sentence has more than one "(s)".';
  const m = x.match(/^count from (.+): rule must name one$/);
  if (m) return 'The number could come from more than one list in the sentence. Please say which one decides one or several.';
  return x;
}).join('\n');

const img = fs.readFileSync(`${ROOT}/tmp/client-edits-2026-12-20/val_report/proof_notes_and_removed_pots.png`);

const doc = new Document({
  styles: {
    default: { document: { run: { font: FONT, size: 21 } } },
    paragraphStyles: [
      { id: 'Title', name: 'Title', basedOn: 'Normal', run: { font: FONT, size: 38, bold: true, color: NAVY }, paragraph: { spacing: { before: 0, after: 100 } } },
      { id: 'Heading1', name: 'Heading 1', basedOn: 'Normal', next: 'Normal', quickFormat: true, run: { font: FONT, size: 26, bold: true, color: NAVY }, paragraph: { spacing: { before: 300, after: 120 }, keepNext: true, outlineLevel: 0 } },
      { id: 'Heading2', name: 'Heading 2', basedOn: 'Normal', next: 'Normal', quickFormat: true, run: { font: FONT, size: 23, bold: true, color: NAVY }, paragraph: { spacing: { before: 200, after: 80 }, keepNext: true, outlineLevel: 1 } },
    ],
  },
  numbering: { config: [{ reference: 'bul', levels: [{ level: 0, format: LevelFormat.BULLET, text: '\u2022', alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 540, hanging: 270 } } } }] }] },
  sections: [{
    properties: { page: { size: { width: 11906, height: 16838 }, margin: { top: 1134, right: 1440, bottom: 1134, left: 1440 } } },
    headers: { default: new Header({ children: [new Paragraph({ alignment: AlignmentType.RIGHT, children: [run('SurveyScriber: status and evidence for your edits of 15 December 2026', { size: 16, color: '7F7F7F' })] })] }) },
    footers: { default: new Footer({ children: [new Paragraph({ alignment: AlignmentType.CENTER, children: [new TextRun({ children: ['Page ', PageNumber.CURRENT, ' of ', PageNumber.TOTAL_PAGES], font: FONT, size: 16, color: '7F7F7F' })] })] }) },
    children: [
      new Paragraph({ style: 'Title', children: [new TextRun({ text: 'Your edits of 15 December: what is done, what was already there, and what we need from you', font: FONT })] }),
      p('21 December 2026. This document goes through every line of your three files of 15 December: "Surveyscriber Edit 15 Dec", "Surveyscriber L3 Edit 15 Dec" (your answers on Level 3) and the Inspection Completeness Guide. For each line it says what happened and how we know. It replaces the shorter list of 20 December.'),
      p('Everything marked DONE NOW is built and tested on our side. The server, the phrase banks, the form trees and the web admin were updated on 21 December. The app part reaches your phone with app version 29: please install it on every phone. Until a phone has version 29, it shows the older built-in form, without the edits you made in the web admin since 12 December.', { bold: true }),

      h('1. The status words'),
      table([2300, 6726], ['Status', 'Meaning'], [
        [{ t: STATUS.done.label, bold: true, color: STATUS.done.color }, 'We built it in this round and checked it.'],
        [{ t: STATUS.already.label, bold: true, color: STATUS.already.color }, 'It was already in the app before your list (for example built on 18 December, or on the booking page since 7 December). We say where to find it.'],
        [{ t: STATUS.part.label, bold: true, color: STATUS.part.color }, 'One part is done; the other part needs something from you.'],
        [{ t: STATUS.answer.label, bold: true, color: STATUS.answer.color }, 'We did not build it because the line does not say enough, or the wording is yours to give. We write what we understood and ask. The questions are in section 5.'],
        [{ t: STATUS.answered.label, bold: true, color: STATUS.answered.color }, 'A question of yours, or an answer of yours that closes a question. We give our reply.'],
        [{ t: STATUS.notours.label, bold: true, color: STATUS.notours.color }, 'The cause is outside the app and the forms (here: the access key of the AI service).'],
      ]),

      h('2. At a glance'),
      table([2326, 1000, 1000, 1000, 1000, 1000, 700, 1000].map((x, i) => (i === 7 ? 1000 : x)),
        ['', 'Done now', 'Already there', 'Part done', 'Needs your answer', 'Answered', 'Not ours', 'Lines'], summaryRows),
      p('A line is counted once, under the status that describes it best. Some lines of your files hold two requests; those are marked PART DONE.', { italics: true, size: 18 }),

      h('3. How we checked'),
      bullet('Your sentences: a program compared every sentence you wrote in your file with what the app prints for the same ticks. Of the 11 sentences, 9 are identical word for word. The open-risers sentence is identical except its heading ("No handrail:" in your file, "No handrails:" in the app). The wood-boring sentence is identical from "The extent of any concealed damage" to its end; its start is your wording with the ticked choices filled in.'),
      bullet(`Automated tests: the full run of 21 December passed ${gate.appPass} app tests, ${gate.backendPass} server tests and ${gate.portalPass} web admin tests. ${gate.fails}`),
      bullet('A real report: a Valuation report made through the normal report process shows the new Notes and Removed chimney or pots (Figure 1).'),
      bullet('The server change for booking (the "Book anyway" override) was run on a real PostgreSQL 16 database.'),
      h2('Not checked yet'),
      bullet('Nothing has been tried on a phone yet. The server part of the booking override was checked on the live server only as far as it answers and refuses a request without a login; we had no production login to make a real booking.'),
      bullet('The AI itself: Google refuses the key on the server, so no real AI answer was produced. The checks use a stand-in.'),
      bullet('The new web admin page was run against a simulated page, not yet in a real browser; its look and layout are unchecked.'),
      bullet('The offline queue was tested by simulating no internet and then internet, not on a phone that was really offline.'),

      h('4. Line by line'),
      h2('File 1: Surveyscriber Edit 15 Dec'),
      lineTable(f1, 1),
      new Paragraph({ spacing: { before: 200, after: 80 }, keepNext: true, children: [new ImageRun({ type: 'png', data: img, transformation: { width: 331, height: 468 }, altText: { title: 'Valuation report page', description: 'Valuation report page with Chimney Stacks and Rainwater Goods notes', name: 'figure1' } })] }),
      new Paragraph({ spacing: { after: 120 }, children: [run('Figure 1. A Valuation report page made through the normal report process: Chimney Stacks with Removed chimney or pots, and the Notes typed on Rainwater Goods. (Example property.)', { size: 18, italics: true })] }),
      h2('File 2: Surveyscriber L3 Edit 15 Dec'),
      lineTable(f2, 1),
      h2('File 3: Inspection Completeness Guide'),
      lineTable(f3, 1),

      h('5. What we need from you'),
      p('Each question below stops one or more lines marked NEEDS YOUR ANSWER. Short answers are enough.'),
      table([500, 5100, 3426], ['#', 'Question', 'Why we ask'], questions.map((x, i) => [String(i + 1), x.ask, x.why])),

      h('6. Still to come, after your answers'),
      bullet(`The whole-survey summary of related defects at Level 3 (${Q('l3')}).`),
      bullet(`Valuation: Not inspected, Main Walls multiple entry and the Concrete type (${Q('notinsp')}, ${Q('multi')}, ${Q('concrete')}).`),
      bullet(`The Garage screens and words, Internal alterations and the other 77 label words (${Q('garage')}, ${Q('alterations')}, ${Q('labels')}).`),
      bullet(`Singular and plural wording for the 45 + 31 sentences (${Q('plural')}).`),
      bullet(`The guide's sections 4, 5 and 6 (${Q('guide')}).`),

      new Paragraph({ pageBreakBefore: true, children: [] }),
      h('Appendix A: words printed today and your labels (question ' + qn.labels + ')'),
      p('"Follows label?" says whether the report prints your label today. Please write Yes or No in the last column for the rows that say No.'),
      table([2900, 1700, 1900, 1100, 1426], ['Where', 'Printed today', 'Your label', 'Follows label?', 'Should it? (Yes / No)'],
        labels.map((r) => [tidy(r.where), r.printed, r.label, r.follows ? 'Yes' : 'No', ''])),
      new Paragraph({ pageBreakBefore: true, children: [] }),
      h('Appendix B: where the Inspection considerations show (question ' + qn.guide + ')'),
      p('A group stands for every screen under it. Please correct any row.'),
      table([3300, 5726], ['Guide section', 'Shown on'], mapping.map((m) => [m.section, m.shown])),
      new Paragraph({ pageBreakBefore: true, children: [] }),
      h('Appendix C: the 45 singular and plural sentences (question ' + qn.plural + ')'),
      p('Today each of these sentences carries "(s)" and prints a list of things the surveyor ticks. The draft columns were made by a rule (noun to plural, then the first is / are type word), so please read each one. The app is not changed yet. After your approval, one ticked choice would read the Singular wording and two or more the Plural wording; where the number is not known the sentence reads as it does today.'),
      table([400, 1500, 2650, 2650, 1826], ['#', 'Sentence (bank key)', 'One ticked', 'Two or more ticked', 'Our note / your decision'],
        proposals.map((r, i) => [String(i + 1), `${lead(r[3]) || r[0]}\n${r[1].replace(/`/g, '')}`, r[3], r[4], plainNote(r[5]) ? `Our note: ${plainNote(r[5])}\n\nYour decision:` : 'Your decision:'])),
      new Paragraph({ pageBreakBefore: true, children: [] }),
      h('Appendix D: the 31 sentences with "(s)" and no count (question ' + qn.plural + ')'),
      p('These sentences print "(s)" and the screen has no list to count. Please say for each row, or for the whole list: add a One / Several question, or keep the "(s)".'),
      table([450, 2100, 5000, 1476], ['#', 'Sentence (bank key)', 'Sentence today (wording of the app version)', 'Your choice'],
        noCount.map((r, i) => {
          const key = r[2].trim();
          const text = (bank[key] || r[r.length - 1]).trim();
          return [String(i + 1), `${lead(text) || ''}\n${key}`, text, ''];
        })),
    ],
  }],
});

Packer.toBuffer(doc).then((buf) => {
  fs.mkdirSync(`${ROOT}/docs/client-edits-dec15`, { recursive: true });
  const outFile = `${ROOT}/docs/client-edits-dec15/SurveyScriber_Dec15_Status_and_Evidence_21Dec2026.docx`;
  fs.writeFileSync(outFile, buf);
  console.log('written', buf.length, 'lines', all.length, 'questions', questions.length, 'C rows', proposals.length, 'D rows', noCount.length);
});
