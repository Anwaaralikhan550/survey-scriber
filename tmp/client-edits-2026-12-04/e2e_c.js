// Phase C: the new build, the other changes of the client file, read in the real app.
const fs = require('fs');

const tree = JSON.parse(fs.readFileSync('E:/survey-scriber/assets/property_valuation/valuation_tree.json', 'utf8'));
const nodes = {};
for (const s of tree.sections) for (const n of s.nodes) nodes[n.id] = n;
const childTitles = (parent) => Object.values(nodes).filter((n) => n.parentId === parent && n.type === 'screen').map((n) => n.title);

exports.run = async (c) => {
  const { browser, L, F, serve, stop, NEW, STATE, OUT, go, labels, preview, bring, tapLabel, isTicked, shot, EMAIL, SEC } = c;
  const { check, note, section, sleep } = L;
  const st = JSON.parse(fs.readFileSync(STATE, 'utf8'));
  const V = st.V;
  let page = c.page;
  if (!page) {
    await stop();
    await serve(NEW);
    page = await F.openApp(browser);
    await sleep(6000);
    await F.enable(page);
    if (/email address|sign in/i.test((await labels(page)).join(' | '))) {
      await F.login(page, EMAIL);
      await sleep(8000);
    }
  }
  const open = async (secKey, id, wait = 6000) => { await go(page, `#/survey/${V}/valuation/section/${secKey}/screen/${id}`, wait); return labels(page); };
  const absent = (ls, words) => words.filter((w) => ls.includes(w));
  const typeInto = async (label, value) => {
    const n = await bring(page, label);
    if (!n) throw new Error('no field ' + label);
    await page.mouse.click(n.x + n.w / 2, n.y + n.h / 2);
    await sleep(800);
    await page.keyboard.type(value, { delay: 30 });
    await sleep(700);
  };

  section('the Property Inspection lists show the screens the client left');
  for (const [group, key] of [['outside_property', 'outside'], ['inside_property', 'inside']]) {
    await go(page, `#/survey/${V}/valuation/section/${SEC}/node/${group}`, 9000);
    const ls = [...(await labels(page)), ...(await c.leafTexts(page))];
    const want = childTitles(group);
    const missing = want.filter((t) => !ls.includes(t));
    note(`${key} tiles in the tree: ${want.join(' | ')}`);
    check(`${key} list: every screen of the tree is a tile`, missing.length === 0, `missing: ${missing.join(', ')} :: ${ls.join(' | ').slice(0, 300)}`);
    const gone = ['Garage', 'Outbuildings', 'Site / Boundaries', 'Chimney Breasts', 'Bathroom', 'Timber Defects', 'Smoke Detectors', 'Chimney Stacks Condition',
      'Roof Covering - Pitched', 'Roof Covering - Mansard', 'Roof Covering - Flat', 'Flashings', 'Main Walls - Solid brick wall', 'Main Walls - Cavity brick wall',
      'Main Walls - Cladding', 'Wall Tie Corrosion', 'DPC', 'Sub Floor Vents', 'Roof Structure - Wood Boring', 'Roof Structure - Timber Decay', 'Internal Decorations', 'Damp'];
    check(`${key} list: none of the cancelled or folded screens is a tile`, absent(ls, gone).length === 0, absent(ls, gone).join(', '));
    await shot(page, 'C_list_' + key);
  }

  section('Valuation screen: five fields, amount without pence');
  let ls = await open('valuation_completion', 'valuation');
  const lt = await c.leafTexts(page);
  ls = [...ls, ...lt];
  check('Valuation screen headings and fields', ['Valuation', 'Valuation amount', 'Reinstatement', 'Reinstatement Value', 'Higher Reinstatement Value'].every((w) => ls.includes(w)), ls.join(' | ').slice(0, 300));
  check('cancelled fields are gone', absent(ls, ['Purchase Information', 'Purchase Price', 'Estimated Value (Pre-Inspection)', 'Valuation Figures', 'Open Market Value', 'Value of Share', 'Share (%)', 'After Works Value', 'Retention', 'Suitable Security']).length === 0, absent(ls, ['Purchase Price', 'Share (%)', 'Retention']).join(', '));
  await typeInto('Valuation amount', '635000');
  const pv = (await preview(page)).join(' // ');
  check('the sentence has the amount in figures and words, no pence', pv.includes('£635,000 (Six Hundred and Thirty Five Thousand Pounds)') && !pv.includes('.00'), pv.slice(0, 300));
  await shot(page, 'C_valuation_screen');

  section('Valuation Analysis and Comments');
  ls = await open('valuation_completion', 'general_remarks');
  check('the screen is called Valuation Analysis and Comments (300 words)', ls.includes('Valuation Analysis and Comments') && ls.some((l) => l.includes('Valuation Analysis and Comments (300 words)')), ls.join(' | ').slice(0, 300));
  check('Inspection notes is gone', !ls.includes('Inspection notes'));
  await shot(page, 'C_analysis');

  section('outside Limitations');
  ls = await open(SEC, 'activity_outside_property_limitation');
  check('health and safety considerations and Binoculars are gone, the rest stays', absent(ls, ['health and safety considerations', 'Binoculars / nothing opened up']).length === 0 && ls.includes('vegetation') && ls.includes('No direct access to the rear'), ls.join(' | ').slice(0, 400));
  await shot(page, 'C_limitations');

  section('Heating');
  ls = await open(SEC, 'activity_services_heating_about_heating');
  check('sealed boiler system and electrical boiler are gone, the client list stays', absent(ls, ['sealed boiler system', 'electrical boiler']).length === 0 && ['combination boiler', 'conventional boiler', 'oil-fired boiler'].every((w) => ls.includes(w)), ls.join(' | ').slice(0, 400));
  await shot(page, 'C_heating');

  section('Gas reads Meter');
  ls = await open(SEC, 'activity_services_main_gas');
  check('the gas option reads Meter and Meter not found, not Metre', ls.includes('Meter') && ls.includes('Meter not found') && !ls.includes('Metre') && !ls.includes('Metre not found'), ls.join(' | ').slice(0, 300));
  await tapLabel(page, 'Meter');
  await sleep(600);
  const gpv = (await preview(page)).join(' // ');
  note('gas preview: ' + gpv.slice(0, 200));
  await shot(page, 'C_gas');

  section('Main Walls: the wall type is a list');
  ls = await open(SEC, 'activity_outside_property_main_walls');
  check('Construction type list is the client list; Cavity blockwork is not offered', ['Solid brick', 'Solid masonry', 'Cavity brick', 'Cavity', 'Timber frame', 'Steel frame', 'Concrete', 'Precast concrete panels', 'Other'].every((w) => ls.includes(w)) && !ls.includes('Cavity blockwork'), ls.slice(0, 40).join(' | '));
  await tapLabel(page, 'Concrete');
  await sleep(800);
  let wp = (await preview(page)).join(' // ');
  check('choosing Concrete prints "constructed of concrete walls"', wp.includes('constructed of concrete walls.'), wp.slice(0, 300));
  await tapLabel(page, 'Precast concrete panels');
  await sleep(800);
  wp = (await preview(page)).join(' // ');
  check('Precast concrete panels prints without the word walls', wp.includes('constructed of precast concrete panels.') && !wp.includes('panels walls'), wp.slice(0, 300));
  await shot(page, 'C_main_walls_precast');
  await tapLabel(page, 'Timber frame');
  await sleep(800);
  wp = (await preview(page)).join(' // ');
  check('Timber frame prints "constructed of timber frame walls"', wp.includes('constructed of timber frame walls.'), wp.slice(0, 300));

  section('Roof Covering: the roof type is a list');
  ls = await open(SEC, 'outside_property_roof_covering');
  check('Roof type list Pitched / Mansard / Other', ['Roof type', 'Pitched', 'Mansard', 'Other'].every((w) => ls.includes(w)), ls.slice(0, 20).join(' | '));
  await tapLabel(page, 'Pitched');
  await sleep(800);
  let rp = (await preview(page)).join(' // ');
  check('choosing Pitched prints "The pitched roof covering"', rp.includes('The pitched roof covering'), rp.slice(0, 400));
  await shot(page, 'C_roof_pitched');
  note('C done');
};
