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

const OUT = 'E:/survey-scriber/tmp/client-edits-2026-12-11/proof/';
fs.mkdirSync(OUT, { recursive: true });
const STATE = 'E:/survey-scriber/tmp/client-edits-2026-12-11/state.json';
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


// ===== proof pack for "Valuation Edit Dec3 (2).docx" (answers of 5 Dec 2026): the final build driven in a real browser against the local backend =====
// node proof_final.js <stage>   stage = setup | explore | valuation | inspection   (profile and bookings survive between stages)
const stage = (process.argv[2] || 'setup').toLowerCase();
const PROFILE = 'E:/survey-scriber/tmp/client-edits-2026-12-11/profile';

async function book(type, tok, me, stamp) {
  const day = (n) => { const d = new Date(); d.setDate(d.getDate() + n); return d.toISOString().slice(0, 10); };
  let b = {};
  for (let attempt = 0; attempt < 10 && !b.surveyId; attempt += 1) {
    const hour = 8 + ((Number(stamp) + attempt * 3) % 9);
    b = (await call('POST', 'scheduling/bookings', tok, {
      surveyorId: me, date: day(Number(stamp) % 700 + 60 + attempt * 13 + Math.floor(Math.random() * 300)), startTime: `${hour}:00`, endTime: `${hour + 1}:00`, surveyType: type,
      jobRef: `P-${type.slice(0, 3)}-${stamp}-${attempt}`, clientName: 'Grace Hill', propertyAddress: '12 High Street, Leeds, LS1 4AB',
      addressLine: '12 High Street', city: 'Leeds', postcode: 'LS1 4AB',
    })).data;
    if (!b.surveyId) note('booking attempt ' + attempt + ' failed: ' + JSON.stringify(b).slice(0, 160));
  }
  return b.surveyId;
}

const slug = (s) => s.replace(/[^a-z0-9]+/gi, '_').replace(/^_|_$/g, '').slice(0, 60);
const typeInto = async (page, label, value) => {
  const n = await bring(page, label);
  if (!n) throw new Error('no field ' + label);
  await page.mouse.click(n.x + n.w / 2, n.y + n.h / 2);
  await sleep(800);
  await page.keyboard.type(value, { delay: 30 });
  await sleep(700);
};
const top = async (page) => { for (let i = 0; i < 8; i += 1) await F.scroll(page, -2500, 195, 400); await sleep(400); };
/** Ticks, dropdown words and typed text, in order: 'words' | {c: 'words'} | {type: [label, text]}. */
async function fill(page, steps) {
  for (const s of steps) {
    if (typeof s === 'string') await tapLabel(page, s);
    else if (s.c) await tapLabel(page, s.c);
    else if (s.type) await typeInto(page, s.type[0], s.type[1]);
  }
  await sleep(500);
}
/** Screenshot with [word] brought into view (the top of the screen when it is null). */
async function shotWith(page, name, word) {
  await top(page);
  if (word) { const n = await bring(page, word); if (!n) note(`${name}: "${word}" not found to bring into view`); }
  await sleep(500);
  await shot(page, name);
}

(async () => {
  if (stage === 'setup') fs.rmSync(PROFILE, { recursive: true, force: true });
  const pctx = await chromium.launchPersistentContext(PROFILE, {
    headless: true,
    executablePath: 'C:/Users/DELL/AppData/Local/ms-playwright/chromium-1243/chrome-win64/chrome.exe',
    viewport: { width: 390, height: 844 },
  });
  const browser = { newContext: async () => pctx, close: async () => pctx.close() };
  try {
    await serve(NEW);
    const page = await F.openApp(browser);
    await sleep(4000); await F.enable(page);
    if (/email address|sign in/i.test((await labels(page)).join(' | '))) { await F.login(page, EMAIL); await sleep(8000); }
    let st = fs.existsSync(STATE) ? JSON.parse(fs.readFileSync(STATE, 'utf8')) : {};
    if (stage === 'setup') {
      const tok = (await apiLogin(EMAIL)).accessToken;
      const me = psql(`select id from users where email='${EMAIL}'`);
      const stamp = String(Date.now()).slice(-6);
      st = { V: await book('valuation', tok, me, stamp), I: await book('home_survey', tok, me, stamp), EMAIL };
      check('valuation and inspection bookings made', !!st.V && !!st.I, JSON.stringify(st));
      fs.writeFileSync(STATE, JSON.stringify(st, null, 2));
    }
    const V = st.V; const I = st.I;
    const inspHash = (sec, id) => `#/survey/${I}/inspection/section/${sec}/screen/${id}`;
    if (stage === 'explore') {
      const id = process.argv[3] || 'activity_outside_property_repair_flashing';
      const sec = process.argv[4] || 'E';
      await go(page, inspHash(sec, id), 7000);
      console.log('LABELS', (await labels(page)).join(' | '));
      console.log('LEAFS', (await leafTexts(page)).join(' | ').slice(0, 800));
      await shot(page, 'x_explore');
    }
    if (stage === 'debugtick') {
      const ui = require('./proof_ui.js').makeUi({ page, L, F, bring, leafTexts, shot, isTicked });
      await go(page, `#/survey/${V}/valuation/section/${SEC}/screen/activity_inside_property_about_roof_structure`, 9000);
      await ui.setPreview(false);
      await ui.ticks('traditional cut timber', 'wet rot');
      await shot(page, 'x_debugtick');
    }
    if (stage === 'dec5') await require('./proof_dec5.js').run({ page, V, I, L, F, go, labels, preview, bring, tapLabel, leafTexts, shot, fill, shotWith, top, typeInto, SEC, screenHash, isTicked, inspHash });
    if (stage === 'dec5b') await require('./proof_dec5b.js').run({ page, V, I, L, F, go, labels, preview, bring, tapLabel, leafTexts, shot, fill, shotWith, top, typeInto, SEC, screenHash, isTicked, inspHash });
    if (stage === 'dec12') await require('./proof_dec12.js').run({ page, V, I, L, F, go, labels, preview, bring, tapLabel, leafTexts, shot, fill, shotWith, top, typeInto, SEC, screenHash, isTicked, inspHash });
    if (stage === 'dec11') await require('./proof_dec11.js').run({ page, V, I, L, F, go, labels, preview, bring, tapLabel, leafTexts, shot, fill, shotWith, top, typeInto, SEC, screenHash, isTicked, inspHash });
    if (stage === 'dec7') await require('./proof_dec7.js').run({ page, V, I, L, F, go, labels, preview, bring, tapLabel, leafTexts, shot, fill, shotWith, top, typeInto, SEC, screenHash, isTicked, inspHash });
    if (stage === 'extra') await require('./proof_extra.js').run({ page, V, I, L, F, go, labels, preview, bring, tapLabel, leafTexts, shot, fill, shotWith, top, typeInto, SEC, screenHash, isTicked });
    if (stage === 'valuation') await require('./proof_valuation.js').run({ page, V, I, L, F, go, labels, preview, bring, tapLabel, leafTexts, shot, fill, shotWith, top, typeInto, SEC, screenHash, isTicked });
    if (stage === 'inspection') await require('./proof_inspection.js').run({ page, V, I, L, F, go, labels, preview, bring, tapLabel, leafTexts, shot, fill, shotWith, top, typeInto, inspHash, isTicked });
  } catch (e) {
    console.log('FATAL ' + (e && e.stack || e));
  } finally {
    L.finish();
    await stop();
    await browser.close();
  }
})();
