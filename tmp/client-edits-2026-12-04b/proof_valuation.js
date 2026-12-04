// Valuation half of the proof pack: every point of "Valuation Edit Dec3 (1).docx" on the final build, one screenshot per point.
// Run on a fresh survey (stage setup first): typed amounts are appended to, so a second run on the same survey would double them.
exports.run = async (c) => {
  const { page, V, L, go, labels, preview, leafTexts, shot, typeInto, SEC } = c;
  const { check, note, section } = L;
  const ui = require('./proof_ui.js').makeUi(c);
  const open = async (sec, id, wait = 9000) => { await go(page, `#/survey/${V}/valuation/section/${sec}/screen/${id}`, wait); await ui.setPreview(false); };
  const textsNow = async () => (await leafTexts(page)).join(' | ');
  const previewText = async () => (await preview(page)).join(' // ');

  section('Point 2 and 3: Valuation screen, "Valuation" / "Valuation amount", only Reinstatement left');
  await open('valuation_completion', 'valuation');
  await typeInto(page, 'Valuation amount', '635000');
  await typeInto(page, 'Reinstatement Value', '517000');
  await ui.shotWith('V01_valuation_screen', null);
  await ui.shotWith('V01c_valuation_reinstatement', 'Higher Reinstatement Value');
  await ui.setPreview(true);
  let pv = await previewText();
  check('the amount prints without pence, in figures and words', pv.includes('£635,000 (Six Hundred and Thirty Five Thousand Pounds)') && !pv.includes('.00'), pv.slice(0, 400));
  await shot(page, 'V01b_valuation_preview_no_pence');

  section('Point 4: Valuation Analysis and Comments (300 words)');
  await open('valuation_completion', 'general_remarks');
  const t4 = (await textsNow()) + ' | ' + (await labels(page)).join(' | ');
  check('screen and field are called Valuation Analysis and Comments (300 words)', t4.includes('Valuation Analysis and Comments') && t4.includes('(300 words)') && !t4.includes('Inspection notes'), t4.slice(0, 300));
  await shot(page, 'V02_analysis_and_comments');

  section('Outside Limitations: the two options are gone');
  await open(SEC, 'activity_outside_property_limitation');
  const t5 = await textsNow();
  check('health and safety considerations and Binoculars / nothing opened up are not offered', !t5.includes('health and safety considerations') && !t5.includes('Binoculars'), t5.slice(0, 300));
  await shot(page, 'V03_outside_limitations');

  section('Point 5 and 6: Chimney Stacks has the Condition inside it');
  await open(SEC, 'activity_outside_property_stacks');
  await ui.ticks('brick', 'original', 'Good');
  await ui.shotWith('V04_chimney_stacks_top', null);
  await ui.shotWith('V04b_chimney_stacks_condition', 'Condition');
  await ui.setPreview(true);
  pv = await previewText();
  check('Chimney Stacks preview has the description and the condition in one screen', /constructed of brick/.test(pv) && /good condition/i.test(pv), pv.slice(0, 500));
  await shot(page, 'V04c_chimney_stacks_preview');

  section('Point 7: Roof Covering is one screen: Pitched / Mansard / Other, Flat Roof, Flashings');
  await open(SEC, 'outside_property_roof_covering');
  await ui.ticks('Pitched', 'main building', 'natural slate', 'Fair');
  await ui.shotWith('V05_roof_covering_types', null);
  await ui.ticks('mineral felt');
  await ui.shotWith('V05b_roof_covering_flat_roof', 'mineral felt');
  await ui.ticks('Lead');
  await ui.shotWith('V05c_roof_covering_flashings', 'Lead');
  await ui.setPreview(true);
  pv = await previewText();
  check('Roof Covering preview prints the pitched roof sentence', /pitched roof covering/i.test(pv), pv.slice(0, 500));
  await shot(page, 'V05d_roof_covering_preview');

  section('Point 8: Main Walls is one screen with subs');
  await open(SEC, 'activity_outside_property_main_walls');
  await ui.ticks('Cavity brick', 'main building', 'Good', 'timber cladding', ['Wall Tie Corrosion', 'Wall Tie Corrosion']);
  await ui.shotWith('V06_main_walls_top', null);
  await ui.shotWith('V06b_main_walls_cladding', 'timber cladding');
  await ui.shotWith('V06c_main_walls_wall_tie', 'Wall Tie Corrosion');
  await ui.setPreview(true);
  pv = await previewText();
  check('Main Walls preview has the walls, cladding and wall tie sentences', /cavity brick/i.test(pv) && /timber cladding/i.test(pv) && /wall tie/i.test(pv), pv.slice(0, 700));
  await shot(page, 'V06d_main_walls_preview');

  section('Point 9: Floor holds the DPC and Sub Floor Vents');
  await open(SEC, 'val_floor_ext');
  await ui.ticks('solid concrete', 'Felt', 'Adequate');
  await ui.shotWith('V07_floor_top', null);
  await ui.shotWith('V07b_floor_dpc', 'Felt');
  await ui.shotWith('V07c_floor_sub_floor_vents', 'Adequate');

  section('Point 11: Wood Boring and Timber Decay are subs of Roof Structure');
  await open(SEC, 'activity_inside_property_about_roof_structure');
  await ui.ticks('traditional cut timber', 'wet rot');
  await ui.shotWith('V08_roof_structure_top', null);
  await ui.shotWith('V08b_roof_structure_timber_decay', 'wet rot');

  section('Point 12: Internal Decorations and Damp are subs of Walls and Partitions');
  await open(SEC, 'activity_inside_property_wap_walls');
  await ui.ticks('solid masonry', 'Paint', 'Damp Not Found');
  await ui.shotWith('V09_walls_and_partitions_top', null);
  await ui.shotWith('V09b_walls_and_partitions_decorations', 'Paint');
  await ui.shotWith('V09c_walls_and_partitions_damp', 'Damp Not Found');

  section('Point 10: Cancelled screens: the lists of Outside and Inside Property');
  for (const [group, key] of [['outside_property', 'outside'], ['inside_property', 'inside']]) {
    await go(page, `#/survey/${V}/valuation/section/${SEC}/node/${group}`, 9000);
    const t = await textsNow();
    const gone = ['Garage', 'Outbuildings', 'Site / Boundaries', 'Chimney Breasts', 'Bathroom', 'Timber Defects', 'Smoke Detectors', 'Flashings', 'DPC', 'Sub Floor Vents', 'Internal Decorations', 'Wall Tie Corrosion'];
    const still = gone.filter((g) => t.split(' | ').includes(g));
    check(`${key} list shows none of the cancelled or folded screens`, still.length === 0, still.join(', ') + ' :: ' + t.slice(0, 300));
    await shot(page, 'V10_list_' + key);
  }

  section('Answers of 3 Dec: Heating and Gas Meter');
  await open(SEC, 'activity_services_heating_about_heating');
  let t = await textsNow();
  check('sealed boiler system and electrical boiler are not offered', !t.includes('sealed boiler system') && !t.includes('electrical boiler'), t.slice(0, 300));
  await shot(page, 'V11_heating_options');
  await open(SEC, 'activity_services_main_gas');
  t = await textsNow();
  check('gas reads Meter / Meter not found', t.includes('Meter') && !t.includes('Metre'), t.slice(0, 300));
  await shot(page, 'V12_gas_meter');
  note('valuation proof done');
};
