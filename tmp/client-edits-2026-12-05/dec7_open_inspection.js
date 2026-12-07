// Client 7 Dec 2026, item 1+2: "The inspection could not be downloaded" when a VALUATION booking is opened (inspection is fine).
// Real app (Flutter web build) + local backend. Bookings are made AFTER the sign-in, so the survey is not on the phone yet.
// Run: BASE=40 NODE_PATH=E:/relocated/roaming-npm-node-modules/@playwright/mcp/node_modules node dec7_open_inspection.js
const fs = require('fs');
const { spawn, execSync } = require('child_process');
const DEEP = 'E:/survey-scriber/tmp/client-edits-2026-11-04/deep/';
const L = require(DEEP + 'lib');
const F = require(DEEP + 'flut');
const { check, note, section, sleep, call, apiLogin, psql, finish } = L;
const { chromium } = require('playwright');

const OUT = 'E:/survey-scriber/tmp/client-edits-2026-12-05/proof_dec7/';
fs.mkdirSync(OUT, { recursive: true });
const PY = L.PY;
const EMAIL = 'e2e.field@example.com';
const BASE = Number(process.env.BASE || 40);
const STAMP = String(Date.now()).slice(-5);
let srv = null;
async function serve(dir) {
  srv = spawn(PY, ['-m', 'http.server', '4610', '--bind', '127.0.0.1'], { cwd: dir, stdio: 'ignore' });
  for (let i = 0; i < 40; i += 1) {
    try { const r = await fetch('http://localhost:4610/'); if (r.ok) return; } catch { /* not yet */ }
    await sleep(250);
  }
  throw new Error('server did not start');
}
const stop = () => { if (srv) { try { execSync(`taskkill /PID ${srv.pid} /T /F`, { stdio: 'ignore' }); } catch { /* gone */ } srv = null; } };
const shot = (page, name) => page.screenshot({ path: OUT + name + '.png' });
const onScreen = async (page, re) => (await F.text(page)).match(re) !== null;

(async () => {
  const pctx = await chromium.launchPersistentContext('E:/survey-scriber/tmp/client-edits-2026-12-05/' + (process.env.PROFILE || 'profile_dec7'), {
    headless: true,
    executablePath: 'C:/Users/DELL/AppData/Local/ms-playwright/chromium-1243/chrome-win64/chrome.exe',
    viewport: { width: 390, height: 844 },
  });
  const browser = { newContext: async () => pctx, close: async () => pctx.close() };
  try {
    await serve('E:/survey-scriber/build/web');
    const page = await F.openApp(browser);
    await sleep(3500); await F.enable(page);
    await page.evaluate(() => { location.hash = '#/live-bookings'; }); await sleep(4500); await F.enable(page);
    if (!(await onScreen(page, /Live Bookings/))) await F.login(page, EMAIL);
    await sleep(3000);

    const admin = (await apiLogin('e2e.admin@example.com')).accessToken;
    const me = psql(`select id from users where email='${EMAIL}'`);
    let n = 0;
    const make = async (type, hour) => {
      n += 1;
      const d = new Date(); d.setDate(d.getDate() + BASE + n);
      const r = await call('POST', 'scheduling/bookings', admin, {
        surveyorId: me, date: d.toISOString().slice(0, 10), startTime: `${String(hour).padStart(2, '0')}:00`, endTime: `${String(hour + 1).padStart(2, '0')}:00`,
        surveyType: type, jobRef: `D7-${type.slice(0, 3)}-${STAMP}`, clientName: 'Grace Hill', propertyAddress: '12 High Street, Leeds, LS1 4AB',
        addressLine: '12 High Street', city: 'Leeds', postcode: 'LS1 4AB',
      });
      if (r.status !== 201) throw new Error(`booking ${type}: ${r.status} ${JSON.stringify(r.data).slice(0, 200)}`);
      await call('PATCH', `scheduling/bookings/${r.data.id}/status`, admin, { status: 'CONFIRMED' });
      return r.data;
    };
    const home = await make('home_survey', 9);
    const val = await make('valuation', 11);
    note(`home booking ${home.id} survey=${home.surveyId}; valuation booking ${val.id} survey=${val.surveyId}`);
    note('survey rows on the server: ' + psql(`select id, type, title, status from surveys where id in ('${home.surveyId}','${val.surveyId}') order by type;`).replace(/\n/g, ' ; '));

    for (const [label, b] of [['home survey', home], ['valuation', val]]) {
      section(`${label}: open the booking and tap Open Inspection`);
      await page.evaluate((id) => { location.hash = `#/scheduling/bookings/${id}`; }, b.id);
      await sleep(5000); await F.enable(page);
      check(`${label}: the booking page opens`, await onScreen(page, /Booking Details/));
      const t0 = Date.now();
      await F.tap(page, 'Open Inspection', { wait: 500 });
      let result = 'timeout';
      for (let i = 0; i < 80; i += 1) {
        await sleep(500);
        const hash = await page.evaluate(() => location.hash);
        if (await onScreen(page, /could not be downloaded|could not be opened/)) { result = 'ERROR snackbar'; break; }
        if (await onScreen(page, /Valuation Details|About Inspection|Property Information/)) { result = 'opened survey page'; break; }
      }
      note(`${label}: ${result} after ${Math.round((Date.now() - t0) / 1000)}s`);
      await shot(page, `${label.replace(' ', '_')}_after_open`);
      check(`${label}: the inspection opens on the phone`, result.startsWith('opened'), result);
      note(`${label}: local survey on the phone? ${await page.evaluate(() => location.hash)}`);
    }
    note(`page errors: ${JSON.stringify(page.ss.errors).slice(0, 300)}`);
  } catch (e) {
    console.log('ERROR', e.message);
    L.results.fail += 1; L.results.failed.push('script error: ' + e.message.slice(0, 120));
  } finally {
    finish(); stop(); await browser.close(); process.exit(L.results.fail === 0 ? 0 : 1);
  }
})();
