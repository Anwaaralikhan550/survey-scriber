// Phase B: the new build opens the survey that phase A filled on the old screens.
const fs = require('fs');

exports.run = async (c) => {
  const { browser, ctx, L, F, serve, stop, NEW, STATE, OUT, go, screenHash, labels, preview, tapLabel, tick, isTicked, shot, EMAIL } = c;
  const { check, note, section, sleep } = L;
  const st = JSON.parse(fs.readFileSync(STATE, 'utf8'));
  const V = st.V;
  const before = st.before;

  section('Phase B: the new build, same browser, same survey');
  await stop();
  await serve(NEW);
  let page = ctx ? ctx.page : null;
  if (!page) {
    page = await F.openApp(browser);
    await F.login(page, EMAIL);
    await sleep(8000);
  } else {
    // the browser keeps its database; the old build's files must not be served from its caches
    await page.evaluate(async () => {
      for (const r of await navigator.serviceWorker.getRegistrations()) await r.unregister();
      for (const k of await caches.keys()) await caches.delete(k);
    });
    await page.reload();
    await sleep(9000);
    await F.enable(page);
    const t = (await labels(page)).join(' | ');
    note('after reload: ' + t.slice(0, 200));
    if (/sign in|email address/i.test(t)) {
      await F.login(page, EMAIL);
      await sleep(8000);
    }
  }
  const build = await page.evaluate(() => (document.querySelector('script[src*="main.dart.js"]') || {}).src || '');
  note('page build: ' + build);

  const seen = async (id, wait = 6000) => { await go(page, screenHash(V, id), wait); return labels(page); };
  const hasAll = (text, sentences) => sentences.every((s) => text.some((t) => t.includes(s)));
  const sentencesOf = (...ids) => ids.flatMap((id) => before[id] || []);
  const slug = (id) => id.replace(/[^a-z0-9]+/gi, '_').slice(-40);

  // ---- the screens each hold what was saved on the screens it absorbed
  const MERGED = [
    ['activity_outside_property_main_walls', ['Construction type', 'Cavity brick', 'Cladding', 'EWS1', 'Damp', 'Movements', 'Nearby Tree', 'Wall Tie Corrosion'],
      ['activity_outside_property_main_walls_about_wall__cavity_brick_wall', 'activity_outside_property_main_walls_cladding', 'val_wall_tie_corrosion'], ['main building', 'Cavity brick', 'Good', 'timber cladding', 'Wall Tie Corrosion']],
    ['outside_property_roof_covering', ['Roof type', 'Mansard', 'Flat Roof', 'Flashings'],
      ['outside_property_about_roof_layout__mansard', 'outside_property_about_roof_layout__flat', 'val_flashings'], ['Mansard', 'main building', 'natural slate', 'mineral felt', 'Lead']],
    ['val_floor_ext', ['Damp Proof Course', 'Sub Floor Vents'],
      ['val_floor_ext', 'val_dpc', 'val_sub_floor_vents'], ['solid concrete', 'Felt', 'Adequate']],
    ['activity_outside_property_stacks', ['Condition'],
      ['activity_outside_property_stacks', 'activity_outside_property_condition'], ['brick', 'original']],
    ['activity_inside_property_about_roof_structure', ['Wood Boring', 'Timber Decay'],
      ['activity_inside_property_about_roof_structure', 'activity_inside_property_repair_timber_rot'], ['traditional cut timber', 'wet rot']],
    ['activity_inside_property_wap_walls', ['Internal Decorations', 'Damp'],
      ['activity_inside_property_wap_walls', 'val_decorations_int', 'val_damp_meter'], ['solid masonry', 'Paint', 'Damp Not Found']],
  ];
  for (const [id, headings, heldIds, ticks] of MERGED) {
    section('merged screen ' + id);
    const ls = await seen(id);
    check(`${id}: the sub headings show`, headings.every((h) => ls.includes(h)), `missing: ${headings.filter((h) => !ls.includes(h)).join(', ')} :: ${ls.slice(0, 14).join(' | ').slice(0, 220)}`);
    const state = {};
    for (const t of ticks) {
      try { await F.scrollTo(page, t, 30, 260); } catch { /* not found */ }
      state[t] = await isTicked(page, t);
    }
    note('ticks: ' + JSON.stringify(state));
    check(`${id}: what was ticked on the earlier screens is ticked here`, ticks.every((t) => state[t] && (state[t].checked === 'true' || state[t].selected === 'true')), JSON.stringify(state));
    const now = await preview(page);
    const old = sentencesOf(...heldIds);
    check(`${id}: Live Preview holds every sentence the earlier screens printed`, old.length > 0 && hasAll(now, old), `old=${old.length} now=${now.length} missing=${old.filter((s) => !now.some((t) => t.includes(s))).join(' // ').slice(0, 300)}`);
    await shot(page, 'B_' + slug(id));
  }
}
