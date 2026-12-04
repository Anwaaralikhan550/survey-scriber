// Inspection half of the proof pack: Recommended Action / Priority on repair screens and the singular/plural sentences.
exports.run = async (c) => {
  const { page, L, F, go, leafTexts, shot, inspHash } = c;
  const { check, note, section } = L;
  const ui = require('./proof_ui.js').makeUi(c);
  const open = async (sec, id) => { await go(page, inspHash(sec, id), 9000); await ui.setPreview(false); };
  const previewText = async () => (await leafTexts(page)).filter((t) => t.length > 20).join(' // ');
  const PRI = 'Recommended Action / Priority';

  section("Priority: the dropdown lists the client's six words, in the client's order");
  await open('E', 'activity_outside_property_repair_flashing');
  await ui.openSheet(PRI);
  const words = (await leafTexts(page)).filter((t) => ['Immediate', 'Urgent', 'Short-term', 'Planned', 'Monitor', 'Investigate'].includes(t));
  check('the sheet lists Immediate, Urgent, Short-term, Planned, Monitor, Investigate', words.join('|') === 'Immediate|Urgent|Short-term|Planned|Monitor|Investigate', words.join('|'));
  await shot(page, 'N01_priority_dropdown_options');
  await ui.closeSheet();

  section('Priority on Flashing (a Repairs screen): the chosen value prints one line');
  await ui.pick(PRI, 'Urgent');
  await ui.setPreview(true);
  let pv = await previewText();
  check('Flashing: preview has the priority line', pv.includes(`${PRI}: Urgent`), pv.slice(0, 300));
  await shot(page, 'N02_flashing_priority_urgent_preview');

  section('Priority on Repair windows, after its own sentence');
  await open('E', 'activity_outside_property_windows_repairs_repair_window');
  await ui.ticks('lounge', 'are rotten');
  await ui.pick(PRI, 'Short-term');
  await ui.setPreview(true);
  pv = await previewText();
  check('Repair windows: the window sentence, then the priority line', /Repair windows:/.test(pv) && pv.indexOf(`${PRI}: Short-term`) > pv.indexOf('Repair windows:'), pv.slice(0, 500));
  await shot(page, 'N03_repair_windows_priority_short_term');

  section('Priority on Repair Tiles, next to the old Repair Timescales dropdown');
  await open('E', 'activity_outside_property_roof_repair_tiles');
  await ui.pick('Repair Timescales', 'Repair now');
  await ui.ticks('loose');
  await ui.pick(PRI, 'Immediate');
  await ui.setPreview(true);
  pv = await previewText();
  check('Repair Tiles: the repair sentence, then the priority line', /Repair now:/.test(pv) && pv.indexOf(`${PRI}: Immediate`) > pv.indexOf('Repair now:'), pv.slice(0, 500));
  await shot(page, 'N04_repair_tiles_timescale_and_priority');

  section('No priority chosen: no line');
  await open('E', 'activity_outside_property_chimney_repair_flaunching');
  await ui.pick('Repair Timescales', 'Repaired now');
  await ui.setPreview(true);
  pv = await previewText();
  check('Flaunching without a priority: no priority line', !pv.includes(`${PRI}:`) && pv.length > 80, pv.slice(0, 400));
  await shot(page, 'N05_no_priority_no_line');

  section('Singular / plural: Chimney Stacks, Number of stacks');
  await open('E', 'activity_outside_property_stacks');
  await ui.ticks('brick');
  await ui.pick('Number of stacks', 'One');
  await ui.setPreview(true);
  pv = await previewText();
  check('One stack: "The property has one stack." and "The chimney stack is constructed of"', pv.includes('has one stack.') && pv.includes('The chimney stack is constructed of'), pv.slice(0, 500));
  await shot(page, 'N06_stacks_one');
  await ui.pick('Number of stacks', 'Two');
  await ui.setPreview(true);
  pv = await previewText();
  check('Two stacks: "has two stacks." and "The chimney stacks are constructed of"', pv.includes('has two stacks.') && pv.includes('The chimney stacks are constructed of'), pv.slice(0, 500));
  await shot(page, 'N07_stacks_two');

  section('Singular / plural: consumer unit by number of places');
  await open('G', 'activity_service_about_electricity');
  await ui.ticks(['under the stairs', 'Consumer unit installed']);
  await ui.setPreview(true);
  pv = await previewText();
  check('One place: "There is a consumer unit installed under the stairs."', pv.includes('There is a consumer unit installed under the stairs.'), pv.slice(0, 500));
  await shot(page, 'N08_consumer_unit_one_place');
  await ui.setPreview(false);
  await ui.ticks(['in the entrance hall', 'Consumer unit installed']);
  await ui.setPreview(true);
  pv = await previewText();
  check('Two places: "There are consumer units installed under the stairs and in the entrance hall."', pv.includes('There are consumer units installed under the stairs and in the entrance hall.'), pv.slice(0, 500));
  await shot(page, 'N09_consumer_unit_two_places');
  note('inspection proof done');
};
