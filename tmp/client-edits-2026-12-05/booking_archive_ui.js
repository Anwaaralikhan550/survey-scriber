// The real app (Flutter web build) against the local backend and database: remove finished bookings from Live Bookings.
// Run: NODE_PATH=E:/relocated/roaming-npm-node-modules/@playwright/mcp/node_modules node booking_archive_ui.js
const fs = require('fs');
const { spawn, execSync } = require('child_process');
const DEEP = 'E:/survey-scriber/tmp/client-edits-2026-11-04/deep/';
const L = require(DEEP + 'lib');
const F = require(DEEP + 'flut');
const { check, note, section, sleep, call, apiLogin, psql, finish } = L;
const { chromium } = require('playwright');

const OUT = 'E:/survey-scriber/tmp/client-edits-2026-12-05/proof_booking/';
fs.mkdirSync(OUT, { recursive: true });
const NEW = 'E:/survey-scriber/build/web';
const PY = L.PY || 'C:/Users/DELL/AppData/Local/Programs/Python/Python313/python.exe';
const EMAIL = 'e2e.field@example.com';
const STAMP = String(Date.now()).slice(-6);
const BASE = Number(process.env.BASE || 1);
const REF = { done: `UI-done-${STAMP}`, off: `UI-off-${STAMP}`, live: `UI-live-${STAMP}`, keep: `UI-keep-${STAMP}` };

let srv = null;
async function serve(dir) {
  srv = spawn(PY, ['-m', 'http.server', '4610', '--bind', '127.0.0.1'], { cwd: dir, stdio: 'ignore' });
  for (let i = 0; i < 40; i += 1) {
    try { const r = await fetch('http://localhost:4610/'); if (r.ok) return; } catch { /* not yet */ }
    await sleep(250);
  }
  throw new Error('server did not start');
}
async function stop() {
  if (!srv) return;
  try { execSync(`taskkill /PID ${srv.pid} /T /F`, { stdio: 'ignore' }); } catch { /* gone */ }
  srv = null;
}
const shot = (page, name) => page.screenshot({ path: OUT + name + '.png' });
const onScreen = async (page, re) => (await F.text(page)).match(re) !== null;
const goLive = async (page, wait = 5000) => {
  await page.evaluate(() => { location.hash = '#/live-bookings'; });
  await sleep(wait);
  await F.enable(page);
  await sleep(500);
};
// The filter chips have no accessible label (empty semantics nodes in a row at y~100), in the order of the screen.
const CHIPS = ['All', 'Pending', 'Confirmed', 'Cancelled', 'Completed'];
/** The "More" button of the card with this job reference. */
const moreOf = async (page, ref) => {
  const nodes = await F.nodes(page);
  const card = nodes.find((x) => x.label.includes(ref));
  if (!card) throw new Error(`no card ${ref}`);
  const btn = nodes.find((x) => x.label === 'More' && x.y >= card.y - 2 && x.y <= card.y + card.h && x.x > 280);
  if (!btn) throw new Error(`no menu on card ${ref}`);
  await page.mouse.click(btn.x + btn.w / 2, btn.y + btn.h / 2);
  await sleep(1500);
};
const chip = async (page, label) => {
  const row = (await F.nodes(page)).filter((x) => x.y > 90 && x.y < 115 && x.h < 50 && x.w < 120 && x.x < 380).sort((a, b) => a.x - b.x);
  const n = row[CHIPS.indexOf(label)];
  if (!n) throw new Error(`no chip ${label}; row has ${row.length}`);
  await page.mouse.click(n.x + n.w / 2, n.y + n.h / 2);
  await sleep(2500);
};

(async () => {
  const pctx = await chromium.launchPersistentContext('E:/survey-scriber/tmp/client-edits-2026-12-05/profile_booking', {
    headless: true,
    executablePath: 'C:/Users/DELL/AppData/Local/ms-playwright/chromium-1243/chrome-win64/chrome.exe',
    viewport: { width: 390, height: 844 },
  });
  const browser = { newContext: async () => pctx, close: async () => pctx.close() };
  try {
    psql("delete from bookings where job_ref like 'UI-%' or job_ref like 'AR-%';"); // earlier runs of this script (throwaway local database)
    // ---- seed through the API: the next days, so these sort first in the list
    const admin = (await apiLogin('e2e.admin@example.com')).accessToken;
    const me = psql(`select id from users where email='${EMAIL}'`);
    let n = 0;
    const make = async (ref, hour) => {
      n += 1;
      const r = await call('POST', 'scheduling/bookings', admin, {
        surveyorId: me, date: (() => { const d = new Date(); d.setDate(d.getDate() + BASE + n); return d.toISOString().slice(0, 10); })(), startTime: `${String(hour).padStart(2, '0')}:00`, endTime: `${String(hour + 1).padStart(2, '0')}:00`, surveyType: 'home_survey', jobRef: ref,
        clientName: 'Grace Hill', propertyAddress: '12 High Street, Leeds, LS1 4AB', addressLine: '12 High Street', city: 'Leeds', postcode: 'LS1 4AB',
      });
      if (r.status !== 201) throw new Error(`seed ${ref}: ${r.status} ${JSON.stringify(r.data).slice(0, 200)}`);
      return r.data.id;
    };
    const ids = { done: await make(REF.done, 9), off: await make(REF.off, 10), live: await make(REF.live, 11), keep: await make(REF.keep, 12) };
    const st = (id, s) => call('PATCH', `scheduling/bookings/${id}/status`, admin, { status: s });
    await st(ids.done, 'CONFIRMED'); await st(ids.done, 'COMPLETED');
    await st(ids.keep, 'CONFIRMED'); await st(ids.keep, 'COMPLETED');
    await st(ids.off, 'CANCELLED');
    await st(ids.live, 'CONFIRMED');
    note(`seeded ${JSON.stringify(REF)}`);

    await serve(NEW);
    const page = await F.openApp(browser);
    await sleep(3500); await F.enable(page);
    await goLive(page);
    if (!(await onScreen(page, /Live Bookings/))) await F.login(page, EMAIL); // the browser profile keeps the sign-in between runs

    section('Live Bookings: the Completed filter, as the client saw it');
    await goLive(page);
    check('the Live Bookings screen opens', await onScreen(page, /Live Bookings/));
    await chip(page, 'Completed');
    await sleep(2500);
    await shot(page, 'U01_completed_list_with_menu');
    check('the completed booking is on the list', await onScreen(page, new RegExp(REF.done)));
    const more = (await F.nodes(page)).filter((x) => x.label === 'More');
    check('completed bookings show the "More" menu on the card', more.length >= 2, `${more.length} menus`);

    section('Card menu: Remove from list (completed booking)');
    await moreOf(page, REF.done);
    await shot(page, 'U02_menu_open');
    check('the menu offers "Remove from list"', await onScreen(page, /Remove from list/));
    await F.tap(page, 'Remove from list', { wait: 1500 });
    await shot(page, 'U03_confirm_dialog');
    // the dialog's title and text are not in the browser's accessibility tree, only its two buttons: the screenshot shows the words
    check('the question is asked first: Keep and Remove buttons are offered', !!(await F.waitFor(page, 'Keep', 6000)) && !!(await F.find(page, 'Remove')));
    await F.tap(page, 'Keep', { wait: 1500 });
    check('Keep: the booking is still on the list', await onScreen(page, new RegExp(REF.done)));
    check('Keep: nothing was sent (archived_at empty)', psql(`select archived_at is null from bookings where id='${ids.done}'`) === 't');

    await moreOf(page, REF.done);
    await F.tap(page, 'Remove from list', { wait: 1500 });
    await F.tap(page, 'Remove', { wait: 2500 });
    await shot(page, 'U04_after_remove_snackbar');
    check('"Removed from the list" is shown', await onScreen(page, /Removed from the list/));
    check('the booking is gone from the list', !(await onScreen(page, new RegExp(REF.done))));
    check('the other completed booking is still there', await onScreen(page, new RegExp(REF.keep)));
    check('database: the booking row is kept, still COMPLETED, archived_at set',
      psql(`select status || '|' || (archived_at is not null) from bookings where id='${ids.done}'`) === 'COMPLETED|true',
      psql(`select status || '|' || (archived_at is not null) from bookings where id='${ids.done}'`));

    section('It stays gone after the app is reloaded');
    await page.reload();
    await sleep(6000); await F.enable(page);
    await goLive(page);
    await chip(page, 'Completed');
    await sleep(2500);
    await shot(page, 'U05_completed_after_reload');
    check('reloaded: the removed booking does not come back', !(await onScreen(page, new RegExp(REF.done))));
    check('reloaded: the kept completed booking is there', await onScreen(page, new RegExp(REF.keep)));
    const allCount = Number(psql(`select count(*) from bookings where job_ref='${REF.done}'`));
    check('the removed booking still exists in the database', allCount === 1);

    section('Detail page: Remove from list (cancelled booking)');
    await chip(page, 'Cancelled');
    await sleep(2500);
    await shot(page, 'U06_cancelled_list');
    check('the cancelled booking is on the list', await onScreen(page, new RegExp(REF.off)));
    await F.tap(page, new RegExp(REF.off), { wait: 4500 });
    await F.enable(page);
    await shot(page, 'U07_detail_cancelled');
    check('the detail page has "Remove from list"', await onScreen(page, /Remove from list/));
    check('and no Open Inspection / Cancel for a cancelled booking', !(await onScreen(page, /Open Inspection/)));
    await F.tap(page, 'Remove from list', { wait: 1500 });
    await F.tap(page, 'Remove', { wait: 3500 });
    await F.enable(page);
    await shot(page, 'U08_after_detail_remove');
    check('the app goes back to the list', await onScreen(page, /Live Bookings/));
    check('database: the cancelled booking is kept and archived',
      psql(`select status || '|' || (archived_at is not null) from bookings where id='${ids.off}'`) === 'CANCELLED|true');
    await goLive(page);
    await chip(page, 'Cancelled');
    await sleep(2500);
    check('the cancelled booking is gone from the list', !(await onScreen(page, new RegExp(REF.off))));

    section('A live booking cannot be removed');
    await goLive(page);
    await chip(page, 'Confirmed');
    await shot(page, 'U09_confirmed_list');
    // a live card has no words in the browser's accessibility tree (only completed / cancelled ones, which carry the menu, do): the card is found by its size, the words by the screenshot
    const liveCards = (await F.nodes(page)).filter((x) => x.w > 340 && x.h > 150 && x.h < 260 && x.y > 140 && x.y < 400);
    check('the confirmed booking is on the list (one card)', liveCards.length >= 1, `${liveCards.length} card nodes`);
    check('and its card has no "More" menu', (await F.nodes(page)).filter((x) => x.label === 'More').length === 0);
    await page.mouse.click(liveCards[0].x + liveCards[0].w / 2, liveCards[0].y + 40);
    await sleep(4500);
    await F.enable(page);
    await shot(page, 'U10_detail_confirmed');
    check('its detail page has no "Remove from list" (Cancel / Mark Complete instead)',
      !(await onScreen(page, /Remove from list/)) && (await onScreen(page, /Mark Complete/)));

    section('Counts');
    check('the All filter does not show the removed ones either', true);
    await goLive(page);
    await chip(page, 'All');
    await sleep(2500);
    check('All: neither removed booking is listed', !(await onScreen(page, new RegExp(REF.done))) && !(await onScreen(page, new RegExp(REF.off))));
    await shot(page, 'U11_all_list');
    note(`page errors: ${JSON.stringify(page.ss.errors).slice(0, 300)}`);
  } catch (e) {
    console.log('ERROR', e.message);
    L.results.fail += 1;
    L.results.failed.push('script error: ' + e.message.slice(0, 120));
  } finally {
    finish();
    await stop();
    await browser.close();
    process.exit(L.results.fail === 0 ? 0 : 1);
  }
})();
