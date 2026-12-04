// Real-app proof for the 3 Dec client file (docs/CLIENT-EDITS-DEC04-PLAN.md, D10), against the local test backend.
//  Phase A: the build before the merges (E:/sv-old, v22) fills a survey on the screens that are folded into others.
//  Phase B: the new build (E:/survey-scriber) is served on the same address, the same browser opens the same survey.
// Run: NODE_PATH=<playwright node_modules> node e2e.js [A|B|AB]   (servers: backend :3099, builds served here on :4610)
const fs = require('fs');
const path = require('path');
const { spawn, execSync } = require('child_process');
const DEEP = 'E:/survey-scriber/tmp/client-edits-2026-11-04/deep/';
const L = require(DEEP + 'lib');
const F = require(DEEP + 'flut');
const { check, note, section, sleep, call, apiLogin, psql } = L;
const { chromium } = require('playwright');

const OUT = 'E:/survey-scriber/tmp/client-edits-2026-12-04/proof/';
fs.mkdirSync(OUT, { recursive: true });
const STATE = 'E:/survey-scriber/tmp/client-edits-2026-12-04/state.json';
const OLD = 'E:/sv-old/build/web';
const NEW = 'E:/survey-scriber/build/web';
const PY = L.PY || 'C:/Users/DELL/AppData/Local/Programs/Python/Python313/python.exe';
const SEC = 'property_inspection';
const EMAIL = 'e2e.field@example.com';
const phases = (process.argv[2] || 'AB').toUpperCase();

let srv = null;
async function serve(dir) {
  await stop();
  srv = spawn(PY, ['-m', 'http.server', '4610', '--bind', '127.0.0.1'], { cwd: dir, stdio: 'ignore' });
  for (let i = 0; i < 40; i += 1) {
    try { const r = await fetch('http://localhost:4610/'); if (r.ok) return; } catch { /* not yet */ }
    await sleep(250);
  }
  throw new Error('server did not start for ' + dir);
}
async function stop() {
  if (!srv) return;
  try { execSync(`taskkill /PID ${srv.pid} /T /F`, { stdio: 'ignore' }); } catch { /* gone */ }
  srv = null;
  await sleep(800);
}

const shot = (page, name) => page.screenshot({ path: OUT + name + '.png' });
const go = async (page, hash, wait = 4500) => {
  await page.evaluate((h) => { location.hash = h; }, hash);
  await sleep(wait);
  await F.enable(page);
  await sleep(500);
};
const screenHash = (V, id) => `#/survey/${V}/valuation/section/${SEC}/screen/${id}`;
const labels = async (page) => (await F.nodes(page)).map((n) => n.label).filter(Boolean);
/** Sentences of the Live Preview: the text of the leaf accessibility nodes (the preview paragraph has no label of its own). */
const leafTexts = (page) => page.evaluate(() => [...document.querySelectorAll('flt-semantics')]
  .filter((e) => !e.querySelector('flt-semantics'))
  .map((e) => (e.textContent || e.getAttribute('aria-label') || '').trim()).filter(Boolean));
const preview = async (page) => {
  const out = [];
  for (const l of await leafTexts(page)) {
    // the preview is the generated paragraph(s): sentences that end with a full stop and are longer than a field label
    if (l.length > 45 && /[.]$/.test(l) && !out.includes(l)) out.push(l);
  }
  return out;
};
/** Scrolls until the words sit above the pinned Live Preview panel (the panel covers the bottom 200 px). */
async function bring(page, what) {
  for (let i = 0; i < 45; i += 1) {
    if (i === 24) { for (let k = 0; k < 6; k += 1) await F.scroll(page, -2500, 195, 400); }
    const nodes = await F.nodes(page);
    const all = nodes.filter((n) => (what instanceof RegExp ? what.test(n.label) : n.label === what) && n.y >= 60);
    const limit = nodes.some((x) => x.label === 'Live Preview') ? 500 : 720;
    const ok = all.find((n) => n.y >= 80 && n.y < limit);
    if (ok) return ok;
    const below = all.find((n) => n.y >= limit);
    if (below) await F.scroll(page, Math.max(120, below.y - 320));
    else await F.scroll(page, 260);
  }
  return null;
}
async function tapLabel(page, what, opts = {}) {
  const n = await bring(page, what);
  if (!n) throw new Error('not found on screen: ' + what + ' :: ' + (await labels(page)).join(' | ').slice(0, 500));
  await page.mouse.click(n.x + n.w / 2, n.y + n.h / 2);
  await sleep(opts.wait || 650);
  await F.enable(page);
}
/** A tick by its words (checkbox nodes have no label of their own: the words sit on the row, the box a little left). */
async function tick(page, words, opts = {}) {
  await tapLabel(page, words, opts);
}
async function isTicked(page, words) {
  const all = await F.nodes(page);
  const n = all.find((x) => x.label === words);
  if (!n) return null;
  if (n.role === 'radio') return { checked: n.checked, selected: n.selected, role: n.role };
  // a tick: the words are a group, its box is the checkbox node on the same row
  const box = all.filter((x) => x.role === 'checkbox' && x.y >= n.y - 2 && x.y <= n.y + 40).sort((p, q) => p.y - q.y)[0];
  return box ? { checked: box.checked, selected: box.selected, role: 'checkbox' } : { checked: n.checked, selected: n.selected, role: n.role };
}

const SCREENS_A = [
  // [screen id, ticks...]; a condition is {c: 'Good'}
  ['activity_outside_property_main_walls_about_wall__cavity_brick_wall', ['main building', { c: 'Good' }]],
  ['activity_outside_property_main_walls_cladding', ['timber cladding']],
  ['outside_property_about_roof_layout__mansard', ['main building', 'natural slate', { c: 'Fair' }]],
  ['outside_property_about_roof_layout__flat', ['mineral felt', { c: 'Poor' }]],
  ['val_flashings', ['Lead', { c: 'Good' }]],
  ['val_floor_ext', ['solid concrete', { c: 'Fair' }]],
  ['val_dpc', ['Felt', { c: 'Good' }]],
  ['val_sub_floor_vents', ['Adequate', { c: 'Reasonable' }]],
  ['activity_outside_property_stacks', ['brick', 'original']],
  ['activity_outside_property_condition', [{ c: 'Good' }]],
  ['activity_inside_property_about_roof_structure', ['traditional cut timber']],
  ['activity_inside_property_repair_timber_rot', ['wet rot']],
  ['activity_inside_property_wap_walls', ['solid masonry', { c: 'Good' }]],
  ['val_decorations_int', ['Paint', { c: 'Good' }]],
  ['val_damp_meter', ['Damp Not Found']],
  ['val_wall_tie_corrosion', ['Wall Tie Corrosion']],
];

async function phaseA(browser) {
  section('Phase A: the build before the merges, screens that are folded into others');
  await serve(OLD);
  const tok = (await apiLogin(EMAIL)).accessToken;
  const me = psql(`select id from users where email='${EMAIL}'`);
  const stamp = String(Date.now()).slice(-6);
  const day = (n) => { const d = new Date(); d.setDate(d.getDate() + n); return d.toISOString().slice(0, 10); };
  let vb = {};
  for (let attempt = 0; attempt < 8 && !vb.surveyId; attempt += 1) {
    const hour = 8 + ((Number(stamp) + attempt * 3) % 9);
    vb = (await call('POST', 'scheduling/bookings', tok, {
      surveyorId: me, date: day(Number(stamp) % 700 + 40 + attempt * 11 + Math.floor(Math.random() * 300)), startTime: `${hour}:00`, endTime: `${hour + 1}:00`, surveyType: 'valuation',
      jobRef: `D10-${stamp}-${attempt}`, clientName: 'Grace Hill', propertyAddress: '1 High St, Leeds, LS1 4AB',
      addressLine: '1 High St', city: 'Leeds', postcode: 'LS1 4AB',
    })).data;
    if (!vb.surveyId) note('booking attempt ' + attempt + ' failed: ' + JSON.stringify(vb).slice(0, 200));
  }
  check('valuation booking made', !!vb.surveyId, JSON.stringify(vb).slice(0, 120));
  if (!vb.surveyId) throw new Error('no survey: stop');
  const V = vb.surveyId;
  const page = await F.openApp(browser);
  await F.login(page, EMAIL);
  await sleep(8000);
  const before = {};
  for (const [id, steps] of SCREENS_A) {
    await go(page, screenHash(V, id), 5500);
    const heading = (await labels(page)).slice(0, 6).join(' | ');
    try {
      for (const s of steps) {
        if (typeof s === 'string') await tick(page, s);
        else await tapLabel(page, s.c);
      }
    } catch (e) {
      check(`old screen ${id} filled`, false, String(e).slice(0, 300));
      continue;
    }
    await sleep(600);
    const pv = await preview(page);
    before[id] = pv;
    check(`old screen ${id}: Live Preview has sentences`, pv.length > 0, `${heading.slice(0, 80)} -> ${pv.join(' // ').slice(0, 260)}`);
    await shot(page, 'A_' + id.replace(/[^a-z0-9]+/gi, '_').slice(-48));
    if (id.endsWith('cavity_brick_wall') || id.endsWith('layout__mansard')) {
      // completed screens must stay completed on the merged screen
      try { await F.tap(page, /^Mark Complete$/i, { wait: 2500 }); } catch (e) { note('Mark Complete: ' + String(e).slice(0, 120)); }
    } else {
      // the answers are kept when the surveyor saves
      try { await F.tap(page, /^Save Draft$/i, { wait: 2500 }); } catch (e) { check(`old screen ${id} saved`, false, String(e).slice(0, 200)); }
    }
  }
  fs.writeFileSync(STATE, JSON.stringify({ V, before, EMAIL }, null, 2));
  await sleep(4000); // let the answers sync
  note('phase A state saved: ' + STATE);
  return { page, V, before };
}

(async () => {
  // One browser profile on disk: the app's database (IndexedDB) survives between runs, so phase B can be run again alone.
  const PROFILE = 'E:/survey-scriber/tmp/client-edits-2026-12-04/profile';
  if (phases.includes('A')) fs.rmSync(PROFILE, { recursive: true, force: true });
  const pctx = await chromium.launchPersistentContext(PROFILE, {
    headless: true,
    executablePath: 'C:/Users/DELL/AppData/Local/ms-playwright/chromium-1243/chrome-win64/chrome.exe',
    viewport: { width: 390, height: 844 },
  });
  const browser = { newContext: async () => pctx, close: async () => pctx.close() };
  let ctx = null;
  try {
    if (phases.includes('A')) ctx = await phaseA(browser);
    if (phases.includes('B')) {
      const mod = require('./e2e_b.js');
      await mod.run({ browser, ctx, L, F, serve, stop, NEW, STATE, OUT, go, screenHash, labels, preview, bring, leafTexts, tapLabel, tick, isTicked, shot, EMAIL, SEC });
    }
    if (phases.includes('C')) {
      const modc = require('./e2e_c.js');
      await modc.run({ browser, page: ctx ? ctx.page : null, L, F, serve, stop, NEW, STATE, OUT, go, screenHash, labels, preview, bring, leafTexts, tapLabel, tick, isTicked, shot, EMAIL, SEC });
    }
  } catch (e) {
    console.log('FATAL ' + (e && e.stack || e));
  } finally {
    L.finish();
    await stop();
    await browser.close();
  }
})();
