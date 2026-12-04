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

const OUT = 'E:/survey-scriber/tmp/client-edits-2026-12-04b/proof/';
fs.mkdirSync(OUT, { recursive: true });
const STATE = 'E:/survey-scriber/tmp/client-edits-2026-12-04b/state.json';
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

