// Run: node --test tool/phrase_portal/test.js   (Node 18+, no dependencies)
const test = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');
const { entriesOf, applyEdit, isTemplatesBank, entryCount, API_TYPE } = require('./public/bank-logic.js');
const BankLogic = require('./public/bank-logic.js');
const { BASELINE } = require('./server.js');

const REPO = path.resolve(__dirname, '..', '..');
const load = (rel) => JSON.parse(fs.readFileSync(path.join(REPO, rel), 'utf8'));

test('portal roles: staff get in, field users do not; admin pages stay with the administrator', () => {
  const AL = require('./public/admin-logic.js');
  assert.ok(AL.canUsePortal('ADMIN'));
  assert.ok(AL.canUsePortal('MANAGER'));
  assert.ok(!AL.canUsePortal('SURVEYOR'));
  assert.ok(!AL.canUsePortal('VIEWER'));
  assert.ok(!AL.canUsePortal(undefined));
  for (const key of ['subAdmins', 'email', 'settings']) {
    assert.ok(AL.canSee(key, 'ADMIN'), key);
    assert.ok(!AL.canSee(key, 'MANAGER'), key);
  }
  for (const key of ['dash', 'fieldUsers', 'options', 'tree', 'inspection', 'valuation']) {
    assert.ok(AL.canSee(key, 'MANAGER'), key);
  }
  assert.strictEqual(AL.roleLabel('MANAGER'), 'Sub Admin');
});

test('the address bar opens only pages the role may see', () => {
  const AL = require('./public/admin-logic.js');
  assert.strictEqual(AL.startPage('#/fieldUsers', 'MANAGER'), 'fieldUsers');
  assert.strictEqual(AL.startPage('#/settings', 'MANAGER'), 'dash');
  assert.strictEqual(AL.startPage('#/settings', 'ADMIN'), 'settings');
  assert.strictEqual(AL.startPage('#/nonsense', 'ADMIN'), 'dash');
  assert.strictEqual(AL.startPage('', 'ADMIN'), 'dash');
});

test('every page has its nav button and every nav button has a page', () => {
  const AL = require('./public/admin-logic.js');
  const html = fs.readFileSync(path.join(__dirname, 'public', 'index.html'), 'utf8');
  const nav = [...html.matchAll(/class="nav-item[^"]*" data-view="([a-zA-Z]+)"/g)].map((m) => m[1]);
  assert.deepStrictEqual(nav.slice().sort(), AL.PAGES.map((p) => p.key).sort());
});

test('admin pages never put text in through innerHTML', () => {
  const dir = path.join(__dirname, 'public');
  const files = ['ui.js', 'app.js', ...(fs.existsSync(path.join(dir, 'pages')) ? fs.readdirSync(path.join(dir, 'pages')).map((f) => 'pages/' + f) : [])];
  for (const file of files) {
    const code = fs.readFileSync(path.join(dir, file), 'utf8');
    const uses = [...code.matchAll(/innerHTML\s*=\s*([^;]+);/g)].map((m) => m[1].trim());
    assert.ok(uses.every((u) => u === "''"), file + ': ' + uses.join(' | '));
  }
});

const TL = require('./public/tree-logic.js');
const sampleTree = () => ({
  baseBundledVersion: 8,
  sections: [{
    key: 'E',
    title: 'Outside Property',
    nodes: [
      { id: 'g', title: 'Chimney', type: 'group', parentId: null },
      { id: 's', title: 'Repairs', type: 'screen', parentId: 'g', fields: [
        { id: 'd', label: 'Condition', type: 'dropdown', options: ['Good', 'Fair', 'Poor'] },
        { id: 't', label: 'Note', type: 'text' },
      ] },
    ],
  }],
});

test('dropdowns are found with where they live', () => {
  const list = TL.dropdowns(sampleTree());
  assert.strictEqual(list.length, 1);
  assert.strictEqual(list[0].path, 'Outside Property > Chimney > Repairs');
  assert.strictEqual(list[0].field.id, 'd');
});

test('tick boxes are listed per screen, and found by search', () => {
  const tree = sampleTree();
  tree.sections[0].nodes[1].fields.push({ id: 'cb1', label: 'Cracked', type: 'checkbox' });
  const list = TL.tickLists(tree);
  assert.strictEqual(list.length, 1);
  assert.strictEqual(list[0].path, 'Outside Property > Chimney > Repairs');
  assert.deepStrictEqual(list[0].ticks.map((f) => f.label), ['Cracked']);
  assert.ok(TL.matchesTicks(list[0], 'crack'));
  assert.ok(TL.matchesTicks(list[0], 'chimney'));
  assert.ok(!TL.matchesTicks(list[0], 'roof'));
});

test('both real trees: every tick box is listed and a rename shows in the changes', () => {
  for (const file of ['assets/property_inspection/inspection_tree.json', 'assets/property_valuation/valuation_tree.json']) {
    const tree = load(file);
    const all = TL.nodesOf(tree).flatMap((n) => n.fields || []).filter((f) => f.type === 'checkbox');
    assert.strictEqual(TL.tickLists(tree).flatMap((e) => e.ticks).length, all.length);
    const edited = TL.clone(tree);
    TL.tickLists(edited)[0].ticks[0].label = 'Renamed tick';
    assert.ok(TL.treeChanges(tree, edited).some((c) => c.what.includes('now called "Renamed tick"')));
    assert.deepStrictEqual(TL.treeProblems(edited), []);
  }
});

test('both real trees: every dropdown is listed', () => {
  const inspection = load('assets/property_inspection/inspection_tree.json');
  const valuation = load('assets/property_valuation/valuation_tree.json');
  assert.ok(TL.dropdowns(inspection).length >= 195); // 196 before the Pebble dash screen was merged into Rendered masonry (client, 23 Nov 2026)
  assert.strictEqual(TL.dropdowns(valuation).length, 40); // 45 before six dropdowns left the form (glazing seals, the conditions of the damp proof course, sub floor vents and dampness, the sink condition, the extractor fan) and Original / Replacement joined the roof (client, 7 Dec 2026); 46 before the Flashings condition left the form (client, 5 Dec 2026); 56 before six Condition screens left the form and four wall screens were folded into Main Walls (client, 3 Dec 2026); 55 before the Other-construction dropdown (client, 1 Dec 2026); 50 before the Inspection screens were imported into the Valuation form (client, 29 Nov 2026)
  assert.deepStrictEqual(TL.problems(inspection), []);
  assert.deepStrictEqual(TL.problems(valuation), []);
});

test('renaming keeps the stored value; going back removes the rename', () => {
  const f = TL.dropdowns(sampleTree())[0].field;
  TL.rename(f, 'Good', ' Very good ');
  assert.deepStrictEqual(f.options, ['Good', 'Fair', 'Poor']);
  assert.strictEqual(TL.wordsOf(f, 'Good'), 'Very good');
  TL.rename(f, 'Good', 'Good');
  assert.strictEqual(f.optionLabels, undefined);
});

test('hiding and bringing back', () => {
  const f = TL.dropdowns(sampleTree())[0].field;
  TL.setHidden(f, 'Poor', true);
  assert.deepStrictEqual(f.hiddenOptions, ['Poor']);
  assert.ok(TL.isHidden(f, 'Poor'));
  TL.setHidden(f, 'Poor', false);
  assert.strictEqual(f.hiddenOptions, undefined);
});

test('adding: empty and duplicates refused, including against new words', () => {
  const f = TL.dropdowns(sampleTree())[0].field;
  assert.ok(TL.addOption(f, '  '));
  assert.ok(TL.addOption(f, 'fair'));
  TL.rename(f, 'Good', 'Very good');
  assert.ok(TL.addOption(f, 'VERY GOOD'));
  assert.strictEqual(TL.addOption(f, 'Excellent'), null);
  assert.ok(f.options.includes('Excellent'));
});

test('problems: nothing left, duplicates, empty words', () => {
  const f = TL.dropdowns(sampleTree())[0].field;
  assert.strictEqual(TL.problemWith(f), null);
  TL.rename(f, 'Good', '   ');
  assert.match(TL.problemWith(f), /no text/);
  TL.rename(f, 'Good', 'Good');
  TL.rename(f, 'Fair', 'good');
  assert.match(TL.problemWith(f), /twice/);
  TL.rename(f, 'Fair', 'Fair');
  f.options.forEach((o) => TL.setHidden(f, o, true));
  assert.match(TL.problemWith(f), /At least one/);
});

test('a hidden option may share words with a shown one', () => {
  const f = TL.dropdowns(sampleTree())[0].field;
  TL.setHidden(f, 'Fair', true);
  TL.rename(f, 'Poor', 'Fair');
  assert.strictEqual(TL.problemWith(f), null);
});

test('the review lists each change in plain words', () => {
  const before = sampleTree();
  const after = TL.clone(before);
  const f = TL.dropdowns(after)[0].field;
  TL.rename(f, 'Good', 'Very good');
  TL.setHidden(f, 'Poor', true);
  TL.addOption(f, 'Excellent');
  const what = TL.treeChanges(before, after).map((c) => c.what);
  assert.deepStrictEqual(what.sort(), ['"Good" now reads "Very good"', 'Added "Excellent"', 'Hid "Poor"'].sort());
  assert.deepStrictEqual(TL.treeChanges(before, TL.clone(before)), []);
});

test('both real trees pass every tree check as they are', () => {
  for (const rel of ['assets/property_inspection/inspection_tree.json', 'assets/property_valuation/valuation_tree.json']) {
    assert.deepStrictEqual(TL.treeProblems(load(rel)), [], rel);
  }
});

test('every node of a real tree is listed once, under its parent', () => {
  const tree = load('assets/property_inspection/inspection_tree.json');
  for (const section of tree.sections) {
    const rows = TL.rowsOf(section);
    assert.strictEqual(rows.length, section.nodes.length, section.key);
    const at = new Map(rows.map((r, i) => [r.node.id, i]));
    for (const r of rows) {
      if (r.node.parentId && at.has(r.node.parentId)) assert.ok(at.get(r.node.parentId) < at.get(r.node.id));
    }
  }
});

test('new ids follow the mobile admin and never collide', () => {
  const tree = sampleTree();
  const a = TL.addNode(tree, 'E', { title: 'Lift Check!', isGroup: false, parentId: 'g' });
  const b = TL.addNode(tree, 'E', { title: 'Lift Check', isGroup: false, parentId: 'g' });
  const c = TL.addNode(tree, 'E', { title: 'Lift Check', isGroup: true, parentId: null });
  assert.strictEqual(a.id, 'activity_lift_check');
  assert.strictEqual(b.id, 'activity_lift_check_2');
  assert.strictEqual(c.id, 'group_lift_check');
  assert.strictEqual(TL.newField(a, { label: 'Is it OK?', type: 'dropdown', options: ['Y'] }).id, 'android_material_design_spinner_is_it_ok');
  assert.strictEqual(TL.newField(a, { label: 'Is it OK?', type: 'checkbox' }).id, 'cb_is_it_ok');
  a.fields.push({ id: 'edittext_note', label: 'Note', type: 'text' });
  assert.strictEqual(TL.newField(a, { label: 'Note', type: 'text' }).id, 'edittext_note_2');
});

test('deleting a group takes everything inside it', () => {
  const tree = sampleTree();
  const inner = TL.addNode(tree, 'E', { title: 'Inner', isGroup: true, parentId: 'g' });
  TL.addNode(tree, 'E', { title: 'Deep', isGroup: false, parentId: inner.id });
  const gone = TL.removeNode(tree, 'g');
  assert.strictEqual(gone.size, 4);
  assert.strictEqual(tree.sections[0].nodes.length, 0);
});

test('tree checks: each mistake is named', () => {
  const problemOf = (edit) => {
    const tree = sampleTree();
    edit(tree, tree.sections[0].nodes[1]);
    return TL.treeProblems(tree).map((p) => p.problem).join(' ');
  };
  assert.strictEqual(problemOf(() => {}), '');
  assert.match(problemOf((t, s) => { s.title = '  '; }), /title is needed/);
  assert.match(problemOf((t) => { TL.addNode(t, 'E', { title: 'Empty', isGroup: true, parentId: null }); }), /empty/);
  assert.match(problemOf((t, s) => { t.sections[0].nodes.push({ ...s }); }), /share the id/);
  assert.match(problemOf((t, s) => { s.parentId = 'nowhere'; }), /parent no longer/);
  assert.match(problemOf((t) => { t.sections[0].nodes[0].parentId = 's'; }), /inside itself/);
  assert.match(problemOf((t, s) => { s.fields[0].label = ''; }), /needs a label/);
  assert.match(problemOf((t, s) => { s.fields[0].options = []; }), /at least one option/);
  assert.match(problemOf((t, s) => { s.fields[0].options = ['A', 'a']; }), /listed twice/);
  assert.match(problemOf((t, s) => { s.fields[1].conditionalOn = 'nope'; }), /not on this screen/);
  assert.match(problemOf((t, s) => { s.fields[1].conditionalOn = 'd=Good & !gone'; }), /"gone"/);
  assert.match(problemOf((t, s) => { s.fields[1].conditionalOn = 't'; }), /depend on itself/);
  assert.match(problemOf((t, s) => { s.fields[1].conditionalOn = 'd'; s.fields[1].conditionalValue = 'Bad'; }), /does not offer/);
  assert.match(problemOf((t, s) => { s.fields[1].conditionalOn = 'd'; s.fields[1].conditionalMode = 'maybe'; }), /show or hide/);
  assert.match(problemOf((t, s) => { s.fields[1].phraseTemplate = 'It is {other}.'; }), /\{other\}/);
  assert.strictEqual(problemOf((t, s) => { s.fields[1].phraseTemplate = 'It is {d} and {t}.'; }), '');
});

test('applying an edit: removed options lose their words, clearing a condition clears it all', () => {
  const f = TL.dropdowns(sampleTree())[0].field;
  TL.rename(f, 'Good', 'Very good');
  TL.rename(f, 'Fair', 'Okay');
  TL.setHidden(f, 'Poor', true);
  TL.applyField(f, { label: ' Rating ', options: ['Fair', 'Bad'], conditionalOn: 'x', conditionalValue: 'y', conditionalMode: 'hide', phraseTemplate: ' T ' });
  assert.strictEqual(f.label, 'Rating');
  assert.deepStrictEqual(f.options, ['Fair', 'Bad']);
  assert.deepStrictEqual(f.optionLabels, { Fair: 'Okay' });
  assert.strictEqual(f.hiddenOptions, undefined);
  assert.strictEqual(f.phraseTemplate, 'T');
  TL.applyField(f, { label: 'Rating', options: ['Fair', 'Bad'], conditionalOn: '', conditionalValue: 'y', conditionalMode: 'hide', phraseTemplate: '' });
  for (const key of ['conditionalOn', 'conditionalValue', 'conditionalMode', 'phraseTemplate']) assert.strictEqual(f[key], undefined, key);
});

test('an edit leaves everything else in the JSON exactly as it was', () => {
  const before = load('assets/property_inspection/inspection_tree.json');
  const after = TL.clone(before);
  const node = TL.nodesOf(after).find((n) => n.id === 'activity_property_flate');
  const field = node.fields.find((f) => f.id === 'actv_a2_floor');
  TL.applyField(field, { label: field.label, options: field.options });
  assert.ok(TL.sameTree(before, after));
  node.title = 'Flats';
  assert.deepStrictEqual(TL.treeChanges(before, after).map((c) => c.what), ['"Flat Maisonettes" is now called "Flats"']);
  node.title = 'Flat Maisonettes';
  assert.ok(TL.sameTree(before, after));
});

test('the review names every kind of tree change', () => {
  const before = sampleTree();
  const after = TL.clone(before);
  const [group, screen] = after.sections[0].nodes;
  group.title = 'Chimneys';
  screen.fields[0].label = 'State';
  screen.fields[1].conditionalOn = 'd';
  screen.fields[1].phraseTemplate = 'It is {d}.';
  screen.fields.push(TL.newField(screen, { label: 'Lift', type: 'text' }));
  screen.fields[0].options = ['Good', 'Fair'];
  const added = TL.addNode(after, 'E', { title: 'New', isGroup: false, parentId: 'g' });
  added.fields.push(TL.newField(added, { label: 'Inside', type: 'text' }));
  const what = TL.treeChanges(before, after).map((c) => c.what);
  for (const line of ['"Chimney" is now called "Chimneys"', 'Field "Condition" is now called "State"', 'Changed when "Note" shows',
    'Changed the phrase template of "Note"', 'Added field "Lift"', 'Removed "Poor"', 'Added screen "New"', 'Added field "Inside"']) {
    assert.ok(what.includes(line), line);
  }
  const removed = TL.clone(before);
  TL.removeNode(removed, 's');
  assert.deepStrictEqual(TL.treeChanges(before, removed).map((c) => c.what), ['Deleted screen "Repairs"']);
  screen.fields = [];
  assert.ok(TL.treeChanges(before, after).some((c) => c.what === 'Removed field "Condition"'));
});

test('a field that others depend on is known', () => {
  const screen = sampleTree().sections[0].nodes[1];
  screen.fields[1].conditionalOn = '!d & other=true';
  assert.deepStrictEqual(TL.conditionKeys(screen.fields[1].conditionalOn), ['d', 'other']);
  assert.deepStrictEqual(TL.dependentsOf(screen, 'd').map((f) => f.id), ['t']);
  assert.deepStrictEqual(TL.dependentsOf(screen, 't'), []);
});

test('search across the tree finds names, ids and field labels', () => {
  const tree = sampleTree();
  assert.deepStrictEqual(TL.searchNodes(tree, 'repairs').map((r) => r.node.id), ['s']);
  assert.deepStrictEqual(TL.searchNodes(tree, 'CONDITION').map((r) => r.node.id), ['s']);
  assert.deepStrictEqual(TL.searchNodes(tree, 'chimney').map((r) => r.path), ['Outside Property > Chimney']);
  assert.deepStrictEqual(TL.searchNodes(tree, '  '), []);
});

test('report_nodes.json only names nodes that exist', () => {
  const nodes = JSON.parse(fs.readFileSync(path.join(__dirname, 'public', 'assets', 'trees', 'report_nodes.json'), 'utf8'));
  const inspection = new Set(TL.nodesOf(load('assets/property_inspection/inspection_tree.json')).map((n) => n.id));
  const valuation = new Set(TL.nodesOf(load('assets/property_valuation/valuation_tree.json')).map((n) => n.id));
  assert.ok(nodes.inspection.length > 100);
  assert.ok(nodes.inspection.every((id) => inspection.has(id)));
  assert.ok(nodes.valuation.every((id) => valuation.has(id)));
});

test('search finds a screen, a list, an option and new words', () => {
  const entry = TL.dropdowns(sampleTree())[0];
  assert.ok(TL.matches(entry, 'chimney'));
  assert.ok(TL.matches(entry, 'condition'));
  assert.ok(TL.matches(entry, 'poor'));
  assert.ok(!TL.matches(entry, 'zebra'));
  TL.rename(entry.field, 'Good', 'Superb');
  assert.ok(TL.matches(entry, 'superb'));
});

test('option_rules.json fits the trees', () => {
  const rules = JSON.parse(fs.readFileSync(path.join(__dirname, 'public', 'assets', 'trees', 'option_rules.json'), 'utf8'));
  const screens = new Set(TL.nodesOf(load('assets/property_inspection/inspection_tree.json')).map((n) => n.id));
  for (const screen of Object.keys(rules.inspection)) assert.ok(screens.has(screen), screen);
  const vals = new Set(TL.nodesOf(load('assets/property_valuation/valuation_tree.json')).map((n) => n.id));
  for (const screen of Object.keys(rules.valuation)) assert.ok(vals.has(screen), screen);
});

test('the portal knows which built-in tree this app has', () => {
  const { bundledVersions } = require('./server.js');
  const v = bundledVersions();
  assert.ok(Number.isInteger(v.inspection) && v.inspection >= 8);
  assert.ok(Number.isInteger(v.valuation));
});

test('inspection bank (flat map) loads every key', () => {
  const raw = load('assets/property_inspection/phrase_texts.json');
  const entries = entriesOf(raw);
  assert.strictEqual(entries.length, Object.keys(raw).length);
  assert.ok(entries.every((e) => typeof e.value === 'string'));
  assert.strictEqual(entryCount(raw), entries.length);
});

test('valuation bank ({meta, templates}) lists its templates, not meta/templates', () => {
  const raw = load('assets/property_valuation/phrase_texts.json');
  assert.ok(isTemplatesBank(raw));
  const entries = entriesOf(raw);
  assert.strictEqual(entries.length, Object.keys(raw.templates).length);
  assert.ok(entries.length > 100);
  assert.ok(!entries.some((e) => e.key === 'meta' || e.key === 'templates'));
  assert.ok(entries[0].value.length > 20, 'text is shown, not an object');
  assert.ok(entries[0].screenId, 'screenId is carried for display/search');
});

test('valuation edit changes only text and keeps screenId and the other fields', () => {
  const raw = load('assets/property_valuation/phrase_texts.json');
  const key = Object.keys(raw.templates)[0];
  const before = { ...raw.templates[key] };
  const r = applyEdit(raw, key, before.text + ' Extra.');
  assert.strictEqual(r.status, 200);
  assert.strictEqual(raw.templates[key].text, before.text + ' Extra.');
  assert.strictEqual(raw.templates[key].screenId, before.screenId);
  assert.deepStrictEqual(Object.keys(raw.templates[key]), Object.keys(before));
  assert.ok(raw.meta, 'meta untouched');
});

test('token lock works for both bank shapes (409, nothing written)', () => {
  const inspection = { '{A}::{B}': 'Hello {X}.' };
  const r1 = applyEdit(inspection, '{A}::{B}', 'Hello {Y}.');
  assert.strictEqual(r1.status, 409);
  assert.strictEqual(inspection['{A}::{B}'], 'Hello {X}.');

  const valuation = { meta: {}, templates: { T1: { screenId: 's', text: 'Value {PRICE}.' } } };
  const r2 = applyEdit(valuation, 'T1', 'Value.');
  assert.strictEqual(r2.status, 409);
  assert.strictEqual(valuation.templates.T1.text, 'Value {PRICE}.');
  assert.strictEqual(applyEdit(valuation, 'T1', 'Value.', true).status, 200); // explicit override
});

test('unknown key is 404 and a missing key is 400', () => {
  assert.strictEqual(applyEdit({ a: 'x' }, 'nope', 'y').status, 404);
  assert.strictEqual(applyEdit({ a: 'x' }, '', 'y').status, 400);
  assert.strictEqual(applyEdit({ meta: {}, templates: {} }, 'nope', 'y').status, 404);
});

test('API bank types match the backend contract', () => {
  assert.deepStrictEqual(API_TYPE, { inspection: 'inspection_phrases', valuation: 'valuation_phrases' });
});

test('baseline banks served by the dev server are the repo assets', () => {
  for (const file of Object.values(BASELINE)) assert.ok(fs.existsSync(file), file);
  const insp = JSON.parse(fs.readFileSync(BASELINE['/assets/banks/inspection.json'], 'utf8'));
  assert.ok(Object.keys(insp).length > 1000);
});

test('an edited bank round-trips through JSON unchanged apart from the edit (publish payload)', () => {
  const raw = load('assets/property_inspection/phrase_texts.json');
  const key = Object.keys(raw)[0];
  const draft = JSON.parse(JSON.stringify(raw));
  applyEdit(draft, key, raw[key] + ' EDIT', true);
  const back = JSON.parse(JSON.stringify(draft));
  assert.strictEqual(back[key], raw[key] + ' EDIT');
  delete back[key]; delete raw[key];
  assert.deepStrictEqual(back, raw);
});

test('search finds what people mean: (s), plurals, dashes, and says when the other tab has the answer', () => {
  const TLs = require('./public/tree-logic.js');
  const entry = { path: 'Inside > Bathroom', ticks: [{ label: 'Ensuite bathroom(s)' }, { label: 'Shower room(s)' }, { label: '1900 – 1929' }, { label: 'Natural slate' }] };
  for (const q of ['ensuite bathrooms', 'ensuite bathroom', 'shower rooms', '1900-1929', '1900 - 1929', 'natural slates', 'NATURAL  SLATE']) {
    assert.ok(TLs.matchesTicks(entry, q), q);
  }
  assert.ok(!TLs.matchesTicks(entry, 'hedges'));
  const field = { id: 'f', label: 'Roof cover', type: 'dropdown', options: ['Natural slate', 'Clay tiles'] };
  assert.ok(TLs.matches({ path: 'A > B', field }, 'natural slates'));
  assert.ok(!TLs.matches({ path: 'A > B', field }, 'hedges'));
});

test('both real trees: every option word of the client lists is found in one tab or the other', () => {
  const TLs = require('./public/tree-logic.js');
  const val = load('assets/property_valuation/valuation_tree.json');
  // Words from the client's 13 Nov valuation file, as typed. (Ensuite bathrooms, shower rooms and other garages left with the
  // Bathroom and Garage screens the client cancelled on 3 Dec 2026.)
  const words = ['clay tiles', 'fibre cement slates', 'asbestos cement', 'cast iron', 'cavity brick', 'beam and block',
    'precast concrete panels', 'blocked gullies', 'combination boiler',
    'sealed boiler system', 'in a communal cupboard', 'under the stairs', 'summer house', 'lath and plaster', 'granite', 'corian'];
  const missing = words.filter((w) => {
    const n = TLs.countMatches(val, w);
    return n.dropdowns + n.ticks === 0;
  });
  assert.deepStrictEqual(missing, []);
  const n = TLs.countMatches(val, 'clay tiles');
  assert.ok(n.ticks > 0 || n.dropdowns > 0);
});

// ── Valuation bank-driven sentences (28 Nov 2026): hiding a sentence, retired entries, new keys from the app ──
test('an empty or whitespace-only text hides the sentence: allowed without override, tokens stay on record', () => {
  const raw = { meta: {}, templates: { T1: { screenId: 'condition', text: '{SUBJECT} {IS_ARE} good.', allowedTokens: ['{IS_ARE}', '{SUBJECT}'] } } };
  for (const blank of ['', '   ', '\n\t ', ' ']) {
    const r = applyEdit(raw, 'T1', blank);
    assert.strictEqual(r.status, 200, JSON.stringify(blank));
    assert.strictEqual(r.body.hidden, true);
    assert.strictEqual(raw.templates.T1.text, '');
    assert.deepStrictEqual(entriesOf(raw)[0].tokens, ['{IS_ARE}', '{SUBJECT}'], 'the placeholders stay locked while hidden');
    raw.templates.T1.text = '{SUBJECT} {IS_ARE} good.';
  }
  assert.ok(BankLogic.isBlank('    '));
  assert.ok(!BankLogic.isBlank(' x '));
});

test('bringing a hidden sentence back needs its placeholders; the wrong ones are refused', () => {
  const raw = { meta: {}, templates: { T1: { screenId: 'c', text: '', allowedTokens: ['{LIST}'] } } };
  assert.strictEqual(applyEdit(raw, 'T1', 'Formed in clay.').status, 409);
  assert.strictEqual(raw.templates.T1.text, '');
  assert.strictEqual(applyEdit(raw, 'T1', 'Formed in {LIST}.').status, 200);
  assert.strictEqual(raw.templates.T1.text, 'Formed in {LIST}.');
  assert.strictEqual(raw.templates.T1.screenId, 'c');
});

test('retired entries are kept in the bank but not listed; the server count still includes them', () => {
  const raw = { meta: {}, templates: { A: { text: 'One.' }, OLD: { text: 'Old whole sentence.', retired: true } } };
  assert.strictEqual(BankLogic.visibleEntries(raw).length, 1);
  assert.strictEqual(entriesOf(raw).length, 2);
  assert.strictEqual(entryCount(raw), 2);
  const r = applyEdit(raw, 'A', 'Two.');
  assert.strictEqual(raw.templates.OLD.retired, true, 'an edit never drops the retired flag of another entry');
  assert.strictEqual(r.status, 200);
  applyEdit(raw, 'OLD', 'Edited old.');
  assert.strictEqual(raw.templates.OLD.retired, true, 'editing keeps the flag');
});

test('keys the app added after the last publish fill a published valuation bank; a published key is never touched', () => {
  const published = { meta: { v: 1 }, templates: { A: { text: 'Edited by the client.' }, B: { text: '' } } };
  const baseline = { meta: { v: 2 }, templates: { A: { text: 'App wording.' }, B: { text: 'App B.' }, C: { text: 'New C.' } } };
  const f = BankLogic.fillMissing(published, baseline);
  assert.strictEqual(f.added, 1);
  assert.strictEqual(f.raw.templates.A.text, 'Edited by the client.');
  assert.strictEqual(f.raw.templates.B.text, '', 'a hidden sentence stays hidden');
  assert.strictEqual(f.raw.templates.C.text, 'New C.');
  assert.deepStrictEqual(f.raw.meta, { v: 1 });
  assert.strictEqual(BankLogic.fillMissing({ a: 'x' }, { a: 'y', b: 'z' }).added, 0, 'inspection bank is left alone');
});

test('the real valuation bank: retired old sentences are hidden, bank-driven ones are listed', () => {
  const raw = load('assets/property_valuation/phrase_texts.json');
  const all = entriesOf(raw);
  const shown = BankLogic.visibleEntries(raw);
  assert.ok(shown.length >= 23, 'condition keys at least');
  assert.ok(shown.every((e) => !e.retired));
  assert.ok(all.every((e) => typeof e.value === 'string'));
});

// ── Inspection reminders (bank type completeness_prompts) ──────────────────────────────────────────────
const RL = require('./public/reminders-logic.js');
const SEED_FILE = path.join(REPO, 'assets', 'property_inspection', 'completeness_prompts.json');
const seedText = () => fs.readFileSync(SEED_FILE, 'utf8');
const seedBank = () => RL.parseBank(JSON.parse(seedText())).bank;
const portalFile = (rel) => fs.readFileSync(path.join(__dirname, rel), 'utf8');

test('reminders: the page is registered for staff, after Valuation, and the address bar opens it', () => {
  const AL = require('./public/admin-logic.js');
  const keys = AL.PAGES.map((p) => p.key);
  assert.strictEqual(keys.indexOf('reminders'), keys.indexOf('valuation') + 1);
  assert.strictEqual(AL.pageOf('reminders').title, 'Inspection reminders');
  assert.deepStrictEqual(AL.pageOf('reminders').roles, AL.pageOf('valuation').roles, 'same roles as the phrase pages');
  assert.ok(AL.canSee('reminders', 'ADMIN'));
  assert.ok(AL.canSee('reminders', 'MANAGER'));
  assert.ok(!AL.canSee('reminders', 'SURVEYOR'));
  assert.ok(!AL.canSee('reminders', 'VIEWER'));
  assert.strictEqual(AL.startPage('#/reminders', 'MANAGER'), 'reminders');
  assert.strictEqual(AL.startPage('#/reminders', 'SURVEYOR'), 'dash');
});

test('reminders: nav button sits in the Phrase banks group, and both scripts are in index.html in load order', () => {
  const html = portalFile('public/index.html');
  const at = (s) => html.indexOf(s);
  assert.ok(at('data-view="reminders"') > at('data-view="valuation"'));
  assert.ok(at('data-view="reminders"') < at('nav-label admin-only'), 'before the System group');
  assert.ok(at('data-view="reminders"') > at('>Phrase banks<'));
  assert.ok(at('<span>Inspection reminders</span>') > at('data-view="reminders"'));
  const logic = at('<script src="reminders-logic.js"></script>');
  const page = at('<script src="pages/reminders.js"></script>');
  assert.ok(logic > at('bank-logic.js') && logic < at('src="ui.js"'), 'logic loads before the pages');
  assert.ok(page > at('pages/tree-data.js') && page > at('src="ui.js"') && page < at('src="app.js"'), 'page loads after ui and tree data, before app.js');
  assert.strictEqual(html.split('pages/reminders.js').length, 2, 'once');
});

test('reminders: the page file registers itself and publishes the whole bank through the upload route', () => {
  const code = portalFile('public/pages/reminders.js');
  assert.match(code, /window\.SSPages\.reminders\s*=/);
  assert.match(code, /render\(box\)/);
  assert.match(code, /unsaved:\s*\(\)\s*=>/);
  assert.match(code, /'\/admin\/config\/phrase-bank\/upload'/);
  assert.match(code, /RL\.buildUpload\(view\.draft\)/);
  assert.match(code, /'\/config\/phrase-bank\/'\s*\+\s*RL\.API_TYPE/);
  assert.match(code, /assets\/banks\/completeness_prompts\.json/);
});

test('reminders: the bank type is the one the backend accepts', () => {
  assert.strictEqual(RL.API_TYPE, 'completeness_prompts');
  const dto = fs.readFileSync(path.join(REPO, 'backend', 'src', 'modules', 'config', 'dto', 'phrase-bank.dto.ts'), 'utf8');
  assert.match(dto, /PHRASE_BANK_TYPES = \[[^\]]*'completeness_prompts'/);
});

test('reminders: key names, with and without a level', () => {
  assert.deepStrictEqual(RL.splitKey('group_roof_structure_58'), { id: 'group_roof_structure_58', level: 'plain' });
  assert.deepStrictEqual(RL.splitKey('group_roof_structure_58@LEVEL_2'), { id: 'group_roof_structure_58', level: 'L2' });
  assert.deepStrictEqual(RL.splitKey('group_roof_structure_58@LEVEL_3'), { id: 'group_roof_structure_58', level: 'L3' });
  assert.deepStrictEqual(RL.splitKey('x@LEVEL_4'), { id: 'x@LEVEL_4', level: 'plain' }, 'only the two levels of the app');
  for (const level of ['plain', 'L2', 'L3']) assert.deepStrictEqual(RL.splitKey(RL.keyOf('a_b', level)), { id: 'a_b', level });
  assert.deepStrictEqual(RL.LEVELS.map((l) => l.label), ['All levels', 'Level 2', 'Level 3']);
});

test('reminders: lines are split and joined the way the app reads them', () => {
  assert.deepStrictEqual(RL.splitLines('a\r\n- b\n\n  * c  \n• d\n   \n'), ['a', 'b', 'c', 'd']);
  assert.deepStrictEqual(RL.splitLines(''), []);
  assert.deepStrictEqual(RL.splitLines(undefined), []);
  assert.strictEqual(RL.joinLines(['a', ' ', '- b', ' c ']), 'a\nb\nc');
  assert.strictEqual(RL.joinLines([]), '');
  assert.strictEqual(RL.cleanLine('-  Roof ventilation. '), 'Roof ventilation.');
  assert.strictEqual(RL.cleanLine('Keep - inside'), 'Keep - inside');
});

test('reminders: the bundled seed parses to its entries and round-trips byte for byte', () => {
  const raw = seedText();
  const { bank, skipped } = RL.parseBank(JSON.parse(raw));
  assert.deepStrictEqual(skipped, []);
  assert.strictEqual(Object.keys(bank).length, 68);
  assert.strictEqual(JSON.stringify(bank, null, 2) + '\n', raw);
  const entries = RL.entriesOf(bank);
  assert.strictEqual(entries.length, 68);
  assert.ok(entries.every((e) => e.state === 'lines' && e.lines.length >= 2 && (e.level === 'L2' || e.level === 'L3')));
  assert.strictEqual(RL.idsOf(bank).length, 34);
  assert.deepStrictEqual(Object.keys(RL.textsOf(bank, 'group_construction_2')), ['plain', 'L2', 'L3']);
  assert.strictEqual(RL.textsOf(bank, 'group_construction_2').plain, undefined);
});

test('reminders: committing every entry of the seed unchanged changes nothing', () => {
  const bank = seedBank();
  const draft = RL.clone(bank);
  for (const e of RL.entriesOf(bank)) RL.applyEdit(draft, e.id, e.level, e.lines);
  assert.deepStrictEqual(draft, bank);
  assert.strictEqual(JSON.stringify(draft, null, 2) + '\n', seedText());
  assert.deepStrictEqual(RL.changesOf(bank, draft), []);
});

test('reminders: one edited line changes that entry only, and nothing else moves', () => {
  const bank = seedBank();
  const draft = RL.clone(bank);
  const key = 'group_construction_2@LEVEL_2';
  const lines = RL.splitLines(bank[key]);
  lines[1] = 'Approximate age of the building';
  assert.strictEqual(RL.applyEdit(draft, 'group_construction_2', 'L2', lines), 'lines');
  assert.deepStrictEqual(RL.changesOf(bank, draft), [{ key, id: 'group_construction_2', level: 'L2', kind: 'edited', off: false }]);
  assert.strictEqual(draft[key].split('\n')[1], 'Approximate age of the building');
  assert.strictEqual(draft[key].split('\n').length, bank[key].split('\n').length);
  assert.deepStrictEqual(Object.keys(draft), Object.keys(bank), 'same keys in the same order');
  for (const k of Object.keys(bank)) if (k !== key) assert.strictEqual(draft[k], bank[k], k);
  // Typing and then undoing is no change at all.
  lines[1] = RL.splitLines(bank[key])[1];
  RL.applyEdit(draft, 'group_construction_2', 'L2', lines);
  assert.deepStrictEqual(RL.changesOf(bank, draft), []);
});

test('reminders: an empty level entry is kept as empty text, never dropped, and means off', () => {
  const bank = seedBank();
  const draft = RL.clone(bank);
  RL.switchOff(draft, 'group_ground_3', 'L3');
  assert.strictEqual(draft['group_ground_3@LEVEL_3'], '');
  assert.ok('group_ground_3@LEVEL_3' in draft);
  assert.strictEqual(RL.stateOf(draft['group_ground_3@LEVEL_3']), 'off');
  assert.strictEqual(RL.stateOf(undefined), 'none');
  assert.strictEqual(RL.stateOf('  \n '), 'off');
  assert.deepStrictEqual(RL.changesOf(bank, draft), [{ key: 'group_ground_3@LEVEL_3', id: 'group_ground_3', level: 'L3', kind: 'edited', off: true }]);
  // through the upload body and back
  const body = JSON.parse(JSON.stringify(RL.buildUpload(draft)));
  assert.strictEqual(body.bank['group_ground_3@LEVEL_3'], '');
  assert.strictEqual(Object.keys(body.bank).length, 68);
  assert.strictEqual(RL.parseBank(body.bank).bank['group_ground_3@LEVEL_3'], '');
  // a new empty entry is added as '' too
  RL.switchOff(draft, 'group_h1_garage_50', 'plain');
  assert.strictEqual(draft.group_h1_garage_50, '');
  assert.deepStrictEqual(RL.changesOf(bank, draft).map((c) => c.kind + ':' + c.key + ':' + c.off),
    ['edited:group_ground_3@LEVEL_3:true', 'added:group_h1_garage_50:true']);
});

test('reminders: clearing every line of an entry switches it off; a blank row not typed in yet changes nothing', () => {
  const bank = seedBank();
  const draft = RL.clone(bank);
  assert.strictEqual(RL.applyEdit(draft, 'group_ground_3', 'L2', ['', ' ']), 'off');
  assert.strictEqual(draft['group_ground_3@LEVEL_2'], '');
  // an entry that does not exist yet stays absent while its row is blank
  assert.strictEqual(RL.applyEdit(draft, 'group_ground_3', 'plain', ['']), 'none');
  assert.ok(!('group_ground_3' in draft));
  // an entry that is off stays off while a blank row waits to be typed in
  assert.strictEqual(RL.applyEdit(draft, 'group_ground_3', 'L2', ['']), 'off');
  assert.strictEqual(draft['group_ground_3@LEVEL_2'], '');
  // typing makes it reminders again
  assert.strictEqual(RL.applyEdit(draft, 'group_ground_3', 'L2', ['Check the falls']), 'lines');
  assert.strictEqual(draft['group_ground_3@LEVEL_2'], 'Check the falls');
  // removing the entry drops the key, so the app looks further up
  RL.removeEntry(draft, 'group_ground_3', 'L2');
  assert.ok(!('group_ground_3@LEVEL_2' in draft));
  assert.deepStrictEqual(RL.changesOf(bank, draft).map((c) => c.kind), ['removed']);
});

test('reminders: lines are added, deleted and reordered', () => {
  const bank = { a: 'one\ntwo\nthree' };
  const rows = RL.splitLines(bank.a);
  assert.deepStrictEqual(RL.moveLine(rows, 0, 1), ['two', 'one', 'three']);
  assert.deepStrictEqual(RL.moveLine(rows, 2, -1), ['one', 'three', 'two']);
  assert.deepStrictEqual(RL.moveLine(rows, 0, -1), rows, 'cannot go above the first');
  assert.deepStrictEqual(RL.moveLine(rows, 2, 1), rows, 'cannot go below the last');
  assert.notStrictEqual(RL.moveLine(rows, 0, -1), rows, 'a new list each time');
  RL.applyEdit(bank, 'a', 'plain', RL.moveLine(rows, 0, 1));
  assert.strictEqual(bank.a, 'two\none\nthree');
  RL.applyEdit(bank, 'a', 'plain', [...RL.splitLines(bank.a), 'four']);
  assert.strictEqual(bank.a, 'two\none\nthree\nfour');
  const left = RL.splitLines(bank.a);
  left.splice(1, 1);
  RL.applyEdit(bank, 'a', 'plain', left);
  assert.strictEqual(bank.a, 'two\nthree\nfour');
});

test('reminders: entries the editor did not touch, including unknown keys, are published as they were', () => {
  const live = { 'screen_x@LEVEL_2': 'x2', screen_x: 'x', 'odd key': 'kept', 'y@LEVEL_4': 'unknown level', meta_note: '  - keep my bullet and spaces  ' };
  const { bank } = RL.parseBank(live);
  const draft = RL.clone(bank);
  RL.applyEdit(draft, 'screen_x', 'L2', ['x2 edited']);
  const body = RL.buildUpload(draft);
  assert.strictEqual(body.bank['screen_x@LEVEL_2'], 'x2 edited');
  for (const k of ['screen_x', 'odd key', 'y@LEVEL_4', 'meta_note']) assert.strictEqual(body.bank[k], live[k], k);
  assert.deepStrictEqual(Object.keys(body.bank), Object.keys(live));
});

test('reminders: a live entry that is not text is reported and left out, never sent', () => {
  const { bank, skipped } = RL.parseBank({ a: 'ok', b: ['list'], c: null, d: 5, e: '' });
  assert.deepStrictEqual(Object.keys(bank), ['a', 'e']);
  assert.deepStrictEqual(skipped, ['b', 'c', 'd']);
  assert.deepStrictEqual(RL.parseBank(null), { bank: {}, skipped: [] });
  assert.deepStrictEqual(RL.parseBank(['a']), { bank: {}, skipped: [] });
  assert.ok(RL.validate({ a: 1 }).some((e) => /not text/.test(e)));
});

test('reminders: validation follows the server (not empty, text only, 8 MB, never below half of what is live)', () => {
  assert.deepStrictEqual(RL.validate({ a: 'x' }), []);
  assert.deepStrictEqual(RL.validate({ a: '' }), [], 'an empty entry is allowed');
  assert.ok(RL.validate({}).some((e) => /no reminders at all/.test(e)));
  assert.ok(RL.validate({ a: 'x'.repeat(RL.MAX_BYTES) }).some((e) => /8 MB/.test(e)));
  assert.deepStrictEqual(RL.validate({ a: 'x'.repeat(RL.MAX_BYTES - 100) }), [], 'just under the cap');
  const bank = (n) => Object.fromEntries(Array.from({ length: n }, (_, i) => ['k' + i, 'v']));
  assert.deepStrictEqual(RL.validate(bank(5), { publishedCount: 10 }), [], 'exactly half is allowed (server: after < before * 0.5)');
  assert.ok(RL.validate(bank(4), { publishedCount: 10 }).some((e) => /less than half/.test(e)));
  assert.deepStrictEqual(RL.validate(bank(1), { publishedCount: 0 }), [], 'no guard when nothing is live');
  assert.deepStrictEqual(RL.validate(bank(1)), []);
  // multi-byte text counts in bytes, like the server
  assert.ok(RL.validate({ a: '€'.repeat(Math.ceil(RL.MAX_BYTES / 3)) }).some((e) => /8 MB/.test(e)));
});

test('reminders: a bank where every entry is off is warned about (the app would use its built-in set)', () => {
  assert.strictEqual(RL.warningsOf({ a: '', 'b@LEVEL_2': ' ' }).length, 1);
  assert.deepStrictEqual(RL.warningsOf({ a: '', b: 'x' }), []);
  assert.deepStrictEqual(RL.warningsOf({}), []);
});

test('reminders: the upload body is the whole bank for the right type, and a copy', () => {
  const bank = seedBank();
  const body = RL.buildUpload(bank);
  assert.deepStrictEqual(Object.keys(body).sort(), ['bank', 'bankType']);
  assert.strictEqual(body.bankType, 'completeness_prompts');
  assert.deepStrictEqual(body.bank, bank);
  assert.notStrictEqual(body.bank, bank);
  body.bank.extra = 'x';
  assert.ok(!('extra' in bank));
  assert.ok(Object.values(body.bank).every((v) => typeof v === 'string'));
});

test('reminders: a publish by someone else since the page opened is noticed', () => {
  assert.ok(!RL.publishedChanged(5, 5));
  assert.ok(RL.publishedChanged(5, 6));
  assert.ok(RL.publishedChanged(null, 1), 'started from the built-in set, then someone published');
  assert.ok(!RL.publishedChanged(null, 0), 'nothing published then, nothing now');
  assert.ok(!RL.publishedChanged(undefined, undefined));
});

test('reminders: the built-in set fills only what the live bank lacks, and never touches a live entry', () => {
  const builtIn = { a: 'built a', b: 'built b', 'c@LEVEL_3': 'built c' };
  const live = { a: 'client wording', b: '' };
  assert.deepStrictEqual(RL.missingBuiltIn(live, builtIn), ['c@LEVEL_3']);
  const draft = RL.clone(live);
  assert.strictEqual(RL.addBuiltIn(draft, builtIn), 1);
  assert.deepStrictEqual(draft, { a: 'client wording', b: '', 'c@LEVEL_3': 'built c' });
  assert.strictEqual(RL.addBuiltIn(draft, builtIn), 0);
  assert.deepStrictEqual(RL.missingBuiltIn(live, null), []);
});

test('reminders: every id of the seed is named from the real Home Survey tree', () => {
  const tree = load('assets/property_inspection/inspection_tree.json');
  const index = RL.nodeIndex(tree);
  assert.strictEqual(index.size, TL.nodesOf(tree).length, 'every node once');
  for (const id of RL.idsOf(seedBank())) {
    const n = RL.nameOf(index, id);
    assert.ok(n.known, id + ' is in the tree');
    assert.ok(n.title && n.title !== id, id + ' has a title');
    assert.ok(n.kind === 'group' || n.kind === 'screen');
    assert.ok(n.path.length > 0, id + ' says where it sits');
  }
  assert.strictEqual(RL.nameOf(index, 'group_construction_2').title, 'Construction');
  assert.strictEqual(RL.nameOf(index, 'group_construction_2').kind, 'group');
  assert.deepStrictEqual(RL.nameOf(index, 'not_a_node'), { known: false, id: 'not_a_node', kind: '', title: 'not_a_node', path: '' });
  assert.strictEqual(RL.nameOf(new Map(), 'x').known, false);
});

test('reminders: names, paths and order follow the tree', () => {
  const index = RL.nodeIndex(sampleTree());
  assert.deepStrictEqual(RL.nameOf(index, 'g'), { known: true, id: 'g', kind: 'group', title: 'Chimney', path: 'Outside Property' });
  assert.deepStrictEqual(RL.nameOf(index, 's'), { known: true, id: 's', kind: 'screen', title: 'Repairs', path: 'Outside Property > Chimney' });
  assert.deepStrictEqual(RL.orderIds(['zzz', 's', 'aaa', 'g'], index), ['g', 's', 'aaa', 'zzz'], 'tree order, then the ids the tree lacks');
  assert.strictEqual(RL.nodeIndex(null).size, 0);
});

test('reminders: the picker and the list search find by name, where it sits, id or reminder text', () => {
  const index = RL.nodeIndex(sampleTree());
  assert.deepStrictEqual(RL.searchNodes(index, 'repairs').items.map((n) => n.id), ['s']);
  assert.deepStrictEqual(RL.searchNodes(index, 'outside chimney').items.map((n) => n.id), ['g', 's'], 'every word, anywhere');
  assert.deepStrictEqual(RL.searchNodes(index, '').items.map((n) => n.id), ['g'], 'no search: the groups');
  assert.deepStrictEqual(RL.searchNodes(index, 'zebra'), { items: [], total: 0 });
  const real = RL.nodeIndex(load('assets/property_inspection/inspection_tree.json'));
  const all = RL.searchNodes(real, 'a', 10);
  assert.strictEqual(all.items.length, 10);
  assert.ok(all.total > 10);
  const info = RL.nameOf(index, 's');
  assert.ok(RL.matchesQuery('REPAIRS', 's', info, []));
  assert.ok(RL.matchesQuery('flue liner', 's', info, ['Check the flue', 'Check the liner']), 'found in a reminder');
  assert.ok(!RL.matchesQuery('zebra', 's', info, ['Check the flue']));
  assert.ok(RL.matchesQuery('', 's', info, []));
});

test('reminders: the dev server and the build serve the built-in set to the page', () => {
  assert.strictEqual(BASELINE['/assets/banks/completeness_prompts.json'], SEED_FILE);
  assert.ok(fs.existsSync(SEED_FILE));
  const deploy = portalFile('deploy.sh');
  assert.match(deploy, /completeness_prompts\.json" "\$DIST\/assets\/banks\/completeness_prompts\.json"/);
  assert.match(deploy, /readFileSync\('completeness_prompts\.json'/);
  assert.match(deploy, /"\$DIST"\/\*\.js/, 'the logic file travels with the other root scripts');
  assert.match(deploy, /"\$DIST"\/pages\/\*\.js/);
  assert.match(deploy, /"\$DIST"\/assets\/banks\/\*\.json/);
});

test('reminders: the README describes the page', () => {
  const readme = portalFile('README.md');
  assert.match(readme, /Inspection reminders/);
  assert.match(readme, /reminders-logic\.js/);
  assert.match(readme, /completeness_prompts/);
});
