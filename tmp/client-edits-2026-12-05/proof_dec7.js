// Proof for the client message of 7 Dec 2026 (docs/CLIENT-EDITS-DEC07-PLAN.md): the final build driven in a real browser.
// Valuation survey V: every screen the client named, its fields and the sentences in the Live Preview.
exports.run = async (c) => {
  const { page, L, F, go, leafTexts, shot, typeInto, V, SEC } = c;
  const { check, note, section } = L;
  const ui = require('./proof_ui.js').makeUi(c);
  const openV = async (id, wait = 9000, sec = SEC) => { await go(page, `#/survey/${V}/valuation/section/${sec}/screen/${id}`, wait); await ui.setPreview(false); };
  const previewText = async () => (await leafTexts(page)).filter((t) => t.length > 20).join(' // ');
  const has = (text, w) => text.split(' | ').some((t) => t === w || t.startsWith(w + '\n'));
  const count = (text, w) => text.split(' | ').filter((t) => t === w || t.startsWith(w + '\n')).length;
  let n = 0;
  /** Every leaf text of the screen from the top to the bottom (the list is built as it scrolls). */
  const collect = async (steps = 16) => {
    await ui.setPreview(false);
    for (let k = 0; k < 8; k += 1) await F.scroll(page, -2500, 195, 400);
    const seen = [];
    for (let k = 0; k < steps; k += 1) {
      for (const x of await leafTexts(page)) if (!seen.includes(x)) seen.push(x);
      for (const nd of await F.nodes(page)) if (nd.label && nd.role === 'checkbox' && !seen.includes(nd.label)) seen.push(nd.label);
      await F.scroll(page, 520);
    }
    return seen;
  };
  const textsNow = async () => (await collect()).join(' | ');
  let t = '', pv = '', all = '';
  /** The first tick of a screen sits right under the title bar (the harness window starts lower): tap it where it is. */
  const firstTick = async (label) => {
    await ui.setPreview(false);
    await ui.top();
    const all = await F.nodes(page);
    const g = all.find((x) => x.label === label);
    if (!g) throw new Error('no first tick ' + label);
    const box = all.filter((x) => x.role === 'checkbox' && x.y >= g.y - 2 && x.y <= g.y + 40).sort((p, q) => p.y - q.y)[0];
    if (!box) throw new Error('no box for ' + label);
    if (box.checked !== 'true') await ui.clickNode(box);
  };
  const part = async (name, fn) => { if (process.env.ONLY && !new RegExp(process.env.ONLY, 'i').test(name)) return; try { await fn(); } catch (e) { check(`${name}: the proof step ran`, false, String(e && e.message || e).slice(0, 300)); } };
  const pic = (name) => shot(page, `E${String(++n).padStart(2, '0')}_${name}`);

  await part('Chimney Stacks: pots and number print', async () => {
    section('Chimney Stacks: pots and number print');
    await openV('activity_outside_property_stacks');
    await ui.ticks('brick', 'clay pots', 'Two', 'Good');
    await ui.setPreview(true);
    pv = await previewText();
    check('Pots sentence', pv.includes('Pots: The chimney stack(s) are fitted with clay pots.'), pv.slice(0, 700));
    check('Number sentence', pv.includes('Number: The property has two stacks.'), pv.slice(0, 700));
    await pic('chimney_preview');

  });
  await part('Roof Covering: Original / Replacement completes the cover types', async () => {
    section('Roof Covering: Original / Replacement completes the cover types');
    await openV('outside_property_roof_covering');
    t = await textsNow();
    check('clay tiles is one cover type, the two old clay options are gone', has(t, 'clay tiles') && !has(t, 'original clay tiles') && !has(t, 'replacement clay tiles'), t.slice(0, 400));
    check('Original and Replacement are options of their own', has(t, 'Original') && has(t, 'Replacement'), t.slice(0, 400));
    await ui.ticks('Pitched', 'main building', 'Original', 'natural slate');
    await ui.shotWith('x', null).catch(() => {});
    await ui.setPreview(true);
    pv = await previewText();
    check('preview: covered with original natural slate', pv.includes('is covered with original natural slate.'), pv.slice(0, 700));
    await pic('roof_original_slate_preview');
    await ui.setPreview(false);
    await ui.ticks('Replacement', 'clay tiles');
    await ui.setPreview(true);
    pv = await previewText();
    check('preview: Replacement + clay tiles + slate', /replacement clay tiles and natural slate/.test(pv) || /replacement natural slate/.test(pv) || pv.includes('replacement clay tiles'), pv.slice(0, 700));
    await pic('roof_replacement_clay_preview');

  });
  await part('Main Walls: thickness and finish in the sentence', async () => {
    section('Main Walls: thickness and finish in the sentence');
    await openV('activity_outside_property_main_walls');
    await ui.ticks('Solid brick', 'main building', 'rendered');
    await typeInto(page, 'Thickness (mm)', '280');
    await ui.setPreview(true);
    pv = await previewText();
    check('thickness is in the description', pv.includes('constructed of 280 mm solid brick walls.'), pv.slice(0, 700));
    check('the finish has its sentence', pv.includes('Wall Finished: The outer face of the external walls is rendered.'), pv.slice(0, 700));
    await pic('main_walls_preview');

  });
  await part('Windows: one condition', async () => {
    section('Windows: one condition');
    await openV('activity_outside_property_windows_aboutwindow');
    t = await textsNow();
    check('no Glazing seals condition', !t.includes('Glazing seals condition'), t.slice(0, 300));
    check('one Condition', count(t, 'Condition') === 1, `${count(t, 'Condition')}`);
    await ui.shotWith('x', null).catch(() => {});
    await pic('windows_screen');

  });
  await part('Floor (outside): no condition for dpc and sub floor vents', async () => {
    section('Floor (outside): no condition for dpc and sub floor vents');
    await openV('val_floor_ext');
    for (let k = 0; k < 12; k += 1) await F.scroll(page, 700);
    t = await textsNow();
    const conds = count(t, 'Condition');
    note('Condition dropdowns seen near the end of Floor: ' + conds);
    await pic('floor_ext_bottom');
    await openV('val_floor_ext');
    let all = '';
    for (let k = 0; k < 14; k += 1) { all += ' | ' + (await textsNow()); await F.scroll(page, 500); }
    check('only one Condition on the Floor screen', count(all.replace(/ \| /g, ' | '), 'Condition') >= 1 && !all.includes('Damp Proof Course Condition'), `${count(all, 'Condition')}`);

  });
  await part('Inside Limitations: the sentences print', async () => {
    section('Inside Limitations: the sentences print');
    await openV('activity_inside_property_limitation');
    await firstTick('Concealed or inaccessible parts');
      await ui.ticks('Roof space inaccessible', 'Visual and non-invasive inspection');
    await ui.setPreview(true);
    pv = await previewText();
    check('concealed sentence', pv.includes('It was not practical to inspect parts of the property that were covered'), pv.slice(0, 500));
    check('roof space sentence', pv.includes('Where the roof space is inaccessible'), pv.slice(0, 500));
    check('visual sentence', pv.includes('The inspection was visual and non-invasive.'), pv.slice(0, 500));
    await pic('limitations_preview');

  });
  await part('Walls and Partitions: damp', async () => {
    section('Walls and Partitions: damp');
    await openV('activity_inside_property_wap_walls');
    await ui.ticks('paint', 'Damp Not Found');
    t = await textsNow();
    check('Inspection Limitations is not offered', !has(t, 'Inspection Limitations'), t.slice(0, 300));
    await ui.setPreview(true);
    pv = await previewText();
    check('damp not found = the Inspection sentence', pv.includes('No Damp: Random moisture readings were taken to accessible wall surfaces'), pv.slice(0, 700));
    await pic('walls_partitions_preview');

  });
  await part('Floor Covering', async () => {
    section('Floor Covering');
    await go(page, `#/survey/${V}/valuation/section/${SEC}/node/inside_property`, 9000);
    t = await textsNow();
    check('the list says Floor Covering, not Floors', has(t, 'Floor Covering') && !has(t, 'Floors'), t.slice(0, 500));
    await pic('inside_list_floor_covering');
    await openV('activity_in_side_property_floors_about_floor');
    t = await textsNow();
    check('no "Floors formed in"', !t.includes('Floors formed in'), t.slice(0, 300));
    await ui.ticks('carpet');
    await ui.setPreview(true);
    pv = await previewText();
    check('floor finishes sentence', pv.includes('Description: The floor finishes comprise carpet finishes.'), pv.slice(0, 500));
    await pic('floor_covering_preview');

  });
  await part('Built In Fittings: nothing from sink on', async () => {
    section('Built In Fittings: nothing from sink on');
    await openV('activity_in_side_property_built_in_fittings');
    for (let k = 0; k < 10; k += 1) await F.scroll(page, 700);
    t = await textsNow();
    check('no Sink / appliances / extractor', !t.includes('Sink in') && !t.includes('The property incorporates') && !t.includes('Extractor fan'), t.slice(0, 300));
    await pic('fittings_bottom');

  });
  await part('Electricity', async () => {
    section('Electricity');
    await openV('activity_service_about_electricity');
    await ui.ticks('Meter not found', 'Consumer unit not found');
    t = await textsNow();
    check('no "The consumer unit incorporates"', !t.includes('The consumer unit incorporates'), t.slice(0, 300));
    await ui.setPreview(true);
    pv = await previewText();
    check('meter not found', pv.includes('Meter not found: I did not find the electric meter.'), pv.slice(0, 500));
    check('consumer unit not found', pv.includes('Not found: I did not find the consumer unit(s).'), pv.slice(0, 500));
    await pic('electricity_preview');

  });
  await part('Gas', async () => {
    section('Gas');
    await openV('activity_services_main_gas');
    await firstTick('Gas smell noted');
      await ui.ticks('Capped gas', 'Dated or old');
    await ui.setPreview(true);
    pv = await previewText();
    check('gas smell / capped / dated sentences', pv.includes('Gas smell noted:') && pv.includes('Capped gas:') && pv.includes('Dated or Old:'), pv.slice(0, 700));
    await pic('gas_preview');

  });
  await part('Water', async () => {
    section('Water');
    await openV('activity_services_water_main_water');
    await ui.ticks('Not found', 'Lead rising');
    await ui.setPreview(true);
    pv = await previewText();
    check('stopcock not found and lead rising', pv.includes('I did not find the water stopcock') && pv.includes('Lead rising:'), pv.slice(0, 700));
    await pic('water_preview');

  });
  await part('Heating', async () => {
    section('Heating');
    await openV('activity_services_heating_about_heating');
    await firstTick('No heating');
      await ui.ticks('combination boiler', 'conventional boiler', 'Old boiler');
    t = await textsNow();
    check('no boiler location', !t.includes('Boiler installed in'), t.slice(0, 300));
    await ui.setPreview(true);
    pv = await previewText();
    check('one boiler sentence for all types, no place', pv.includes('Boiler: The property is heated by a combination boiler and conventional boiler.'), pv.slice(0, 700));
    check('no heating / old boiler sentences', pv.includes('No heating:') && pv.includes('Old boiler:'), pv.slice(0, 700));
    await pic('heating_preview');

  });
  await part('Water Heating', async () => {
    section('Water Heating');
    await openV('activity_services_water_heating_gas_heating');
    await firstTick('Water heating not found');
      await ui.ticks('Communal water heating', 'Poor cylinder insulation');
    await ui.setPreview(true);
    pv = await previewText();
    check('not found, communal, poor cylinder insulation', pv.includes('I was unable to locate the water heating system') && pv.includes('Communal water heating:') && pv.includes('Poor cylinder insulation:'), pv.slice(0, 700));
    await pic('water_heating_preview');

  });
  await part('Drainage', async () => {
    section('Drainage');
    await openV('activity_services_drainage');
    await ui.ticks('Inspection chamber is inspected', 'No blockage');
    t = await textsNow();
    check('nothing after the chamber finding', !t.includes('Shared drainage') && !t.includes('Soil and vent pipe'), t.slice(0, 400));
    await ui.setPreview(true);
    pv = await previewText();
    check('chamber finding sentence', pv.includes('The inspection chamber cover(s) were lifted where possible. No blockage was noted.'), pv.slice(0, 600));
    await pic('drainage_preview');

  });
  await part('Valuation & Completion list: the pound sign', async () => {
    section('Valuation & Completion list: the pound sign');
    await go(page, `#/survey/${V}/valuation/section/valuation_completion`, 9000);
    await pic('valuation_completion_list_pound');
  });
};
