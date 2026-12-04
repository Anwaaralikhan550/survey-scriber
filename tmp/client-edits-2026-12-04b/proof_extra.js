// Shots of the proof pack that show a sub heading itself (taken again after the first pass, on the same survey).
exports.run = async (c) => {
  const { page, V, L, go, shot, SEC } = c;
  const { note, section } = L;
  const ui = require('./proof_ui.js').makeUi(c);
  const open = async (sec, id) => { await go(page, `#/survey/${V}/valuation/section/${sec}/screen/${id}`, 9000); await ui.setPreview(false); };

  section('Outside Limitations: the two struck options sat around "No direct access to the rear"');
  await open(SEC, 'activity_outside_property_limitation');
  await ui.shotWith('V03_outside_limitations', 'No direct access to the rear');

  section('Roof Covering: Flashings');
  await open(SEC, 'outside_property_roof_covering');
  await ui.ticks('Pitched', 'main building', ['Lead', 'Flashings']);
  await ui.shotWith('V05c_roof_covering_flashings', 'Flashings');

  section('Floor: Damp Proof Course and Sub Floor Vents');
  await open(SEC, 'val_floor_ext');
  await ui.ticks('solid concrete', ['Felt', 'Damp Proof Course'], ['Adequate', 'Sub Floor Vents']);
  await ui.shotWith('V07b_floor_dpc', 'Damp Proof Course');
  await ui.shotWith('V07c_floor_sub_floor_vents', 'Sub Floor Vents');

  section('Roof Structure: Timber Decay');
  await open(SEC, 'activity_inside_property_about_roof_structure');
  await ui.ticks('traditional cut timber', 'wet rot');
  await ui.shotWith('V08b_roof_structure_timber_decay', 'Timber Decay');

  section('Walls and Partitions: Internal Decorations and Damp');
  await open(SEC, 'activity_inside_property_wap_walls');
  await ui.ticks('solid masonry', ['Paint', 'Internal Decorations'], 'Damp Not Found');
  await ui.shotWith('V09b_walls_and_partitions_decorations', 'Internal Decorations');
  await ui.shotWith('V09c_walls_and_partitions_damp', 'Damp');
  note('extra shots done');
};
