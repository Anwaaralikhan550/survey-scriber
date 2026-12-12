// Proof for the client file of 11 Dec 2026 (docs/CLIENT-EDITS-DEC11-PLAN.md): the final build driven in a real browser.
// Inspection survey I: the new ticks and dropdowns, each ticked, with the sentence the Live Preview shows.
exports.run = async (c) => {
  const { page, L, F, go, leafTexts, shot, inspHash, I } = c;
  const { check, note, section, psql } = L;
  const ui = require('./proof_ui.js').makeUi(c);
  const open = async (sec, id, wait = 9000) => { await go(page, inspHash(sec, id), wait); await ui.setPreview(false); };
  const previewText = async () => (await leafTexts(page)).filter((t) => t.length > 20).join(' // ');
  /** A tick that sits just under the title bar after the list moved: put it in the middle of the screen, tap it, read the box. */
  const centredTick = async (word) => {
    for (let attempt = 0; attempt < 6; attempt += 1) {
      const n = await c.bring(page, word);
      if (!n) throw new Error('no tick ' + word);
      if (n.y < 200 || n.y > 480) { await F.scroll(page, n.y - 330); await new Promise((r) => setTimeout(r, 700)); await F.enable(page); continue; }
      await page.mouse.click(n.x + n.w / 2, n.y + n.h / 2);
      await new Promise((r) => setTimeout(r, 1100));
      await F.enable(page);
      const all = await F.nodes(page);
      const again = all.find((x) => x.label === word);
      const box = again && all.filter((x) => x.role === 'checkbox' && x.y >= again.y - 60 && x.y <= again.y + 40)[0];
      if (process.env.PROOF_DEBUG) console.log('centred', word, attempt, JSON.stringify(all.filter((x) => again && x.y >= again.y - 60 && x.y <= again.y + 80).map((x) => [x.role, x.label, Math.round(x.y), x.checked])));
      if (box && box.checked === 'true') return;
    }
    throw new Error('tick "' + word + '" would not switch on');
  };
  /** Runs one screen: [name] is its picture; a failure is reported and the next screen still runs. */
  const screen = async (name, sec, id, steps, expectWords) => {
    section(name);
    try {
      await open(sec, id);
      await steps();
      await ui.setPreview(true);
      await new Promise((r) => setTimeout(r, 1500));
      const t = await previewText();
      for (const w of expectWords) check(`${name}: the preview says "${w.slice(0, 70)}"`, t.includes(w), t.slice(0, 260));
      await shot(page, name);
    } catch (e) {
      check(`${name}: ran`, false, String(e && e.message || e).slice(0, 300));
      try { await shot(page, name + '_FAILED'); } catch { /* no picture */ }
    }
  };

  if (process.env.DBG_SCAN) {
    await open('J', 'activity_risks_risk_to_building_');
    const seen = new Set();
    for (let k = 0; k < 26; k += 1) {
      for (const n of await F.nodes(page)) if (n.label && !seen.has(n.label)) { seen.add(n.label); console.log('NODE', n.role, '|', n.label, '|', Math.round(n.y)); }
      await F.scroll(page, 300);
    }
    return;
  }
  // ---- the booking: Open in Google Maps
  section('M01 Booking: Open in Google Maps');
  try {
    const bid = psql(`select id from bookings where survey_id='${I}'`);
    await go(page, '#/scheduling/bookings/' + bid, 8000);
    const n = await c.bring(page, 'Open in Google Maps');
    check('the booking detail has the Open in Google Maps button', !!n, (await c.labels(page)).join(' | ').slice(0, 300));
    await new Promise((r) => setTimeout(r, 600));
    await shot(page, 'M01_booking_open_in_google_maps');
  } catch (e) { check('M01 booking ran', false, String(e && e.message || e).slice(0, 300)); }

  // ---- About Property
  await screen('E01_environment_no_adverse_features', 'D', 'activity_property_local_environment',
    async () => { await ui.tick('No adverse features found'); },
    ['There are no known or apparent adverse features of the location']);
  await screen('E02_other_services_none', 'D', 'activity_other_service',
    async () => { await ui.tick('No connected services'); },
    ['There are no other services or energy sources connected to the property']);
  await screen('E03_parking_kind_only', 'D', 'activity_parking__parking',
    async () => { await ui.tick('private'); },
    ['Parking: The property comes with private parking.']);
  await screen('E04_flat_two_answers_no_tick', 'D', 'activity_property_flate',
    async () => { await ui.pick('Located on the', 'First floor'); await ui.pick('Storeys in the building', 'Three'); },
    ['The property is located on the first floor of a three']);

  // ---- Inside Property
  await screen('E05_removed_wall_locations', 'F', 'activity_in_side_property_wap_removed_wall',
    async () => {
      await ui.tick('removed');
      await ui.tick('lounge', 'Alteration location');
      await ui.tick('kitchen', 'Alteration location');
      await ui.pick('Condition', 'Defects noted');
      await ui.tick('bedroom', 'Defect location');
      await ui.tick('cracking');
    },
    ['The altered wall is in the lounge and kitchen.', 'The defect location is in the bedroom.', 'Cracking issues were noted around the altered area.']);
  await screen('E06_inside_other_property_is_a_flat', 'F', 'activity_inside_property_other_main_screen',
    async () => { await ui.tick('Property is a flat'); },
    ['You should ask the management company whether any repairs to the communal or shared areas']);

  // ---- Services
  await screen('E07_water_heating_availability', 'G', 'activity_services_water_heating_gas_heating',
    async () => {
      await ui.pick('Hot water', 'Not available');
      await ui.pick('Not available because', 'the boiler was switched off');
      await ui.tick('Service reports not inspected');
    },
    ['Hot water was not running or available during my inspection because the boiler was switched off.', 'Service reports not inspected: No current service history was available for review.']);

  // ---- Risks
  await screen('E08_risks_j1_movement_dampness', 'J', 'activity_risks_risk_to_building_',
    async () => {
      await ui.tick('No movement');
      await ui.setPreview(false);
      await ui.tick('Dampness (repair and monitor)');
    },
    ['No Movement: I did not observe any evidence of structural movement.', 'Please carry out the recommended remedial works and monitor the affected areas afterwards for any recurrence.']);
  await screen('E08b_risks_j1_decay_trees', 'J', 'activity_risks_risk_to_building_',
    async () => {
      await ui.top();
      await ui.tick('Trees close to the building');
      await ui.setPreview(false);
      await ui.top();
      await centredTick('Timber decay (investigate)');
      await ui.setPreview(false);
      await ui.tick('staircase timber', 'Decay to');
    },
    ['Trees: There are tree(s) close to the building.', 'I observed decay to the staircase timber.']);
  await screen('E09_risks_j2_grounds', 'J', 'activity_risks_risk_to_grounds_',
    async () => { await ui.tick('Contamination (radon)'); await ui.tick('Flooding'); },
    ['Contamination: Some areas of the country', 'Flooding: Your legal adviser should make further enquiries']);
  await screen('E10_risks_j3_cladding', 'J', 'activity_risks_risk_to_people_',
    async () => { await ui.tick('Confirm external wall cladding'); },
    ['Confirm External Wall Cladding: An EWS1 form may be required']);
  await screen('E11_risks_j4_noisy', 'J', 'activity_risks_other_',
    async () => { await ui.tick('Train Station'); },
    ['Noisy Location: The property is located close to a train station, and associated operations may affect']);
  note('done');
};
