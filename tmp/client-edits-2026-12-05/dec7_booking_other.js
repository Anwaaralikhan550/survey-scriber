// Client 7 Dec 2026: creating a booking, property type Other has a text box. Real app (Flutter web) against the local backend.
const fs = require('fs');
const { spawn, execSync } = require('child_process');
const DEEP = 'E:/survey-scriber/tmp/client-edits-2026-11-04/deep/';
const L = require(DEEP + 'lib');
const F = require(DEEP + 'flut');
const { check, note, section, sleep, finish } = L;
const { chromium } = require('playwright');
const OUT = 'E:/survey-scriber/tmp/client-edits-2026-12-05/proof_dec7/';
fs.mkdirSync(OUT, { recursive: true });
let srv = null;
(async () => {
  srv = spawn(L.PY, ['-m', 'http.server', '4610', '--bind', '127.0.0.1'], { cwd: 'E:/survey-scriber/build/web', stdio: 'ignore' });
  await sleep(2500);
  const pctx = await chromium.launchPersistentContext('E:/survey-scriber/tmp/client-edits-2026-12-05/profile_dec7', { headless: true, executablePath: 'C:/Users/DELL/AppData/Local/ms-playwright/chromium-1243/chrome-win64/chrome.exe', viewport: { width: 390, height: 844 } });
  try {
    const page = await F.openApp({ newContext: async () => pctx });
    await sleep(3500); await F.enable(page);
    await page.evaluate(() => { location.hash = '#/scheduling/book'; }); await sleep(5000); await F.enable(page);
    section('Create booking: Property Type');
    const text0 = await F.text(page);
    check('the booking form opens', /Property Type|Create Booking/i.test(text0), text0.slice(0, 200));
    let dd = null;
    for (let i = 0; i < 25 && !dd; i += 1) { dd = (await F.nodes(page)).find((n) => /Property Type/i.test(n.label)); if (!dd) await F.scroll(page, 300); }
    check('Property Type dropdown found', !!dd);
    await page.mouse.click(dd.x + dd.w / 2, dd.y + dd.h / 2); await sleep(1500); await F.enable(page);
    await page.screenshot({ path: OUT + 'B01_property_type_menu.png' });
    const other = (await F.nodes(page)).filter((n) => n.label === 'Other').sort((a, b) => b.y - a.y)[0];
    check('Other is offered', !!other);
    await page.mouse.click(other.x + other.w / 2, other.y + other.h / 2); await sleep(1500); await F.enable(page);
    let box = null;
    for (let i = 0; i < 8 && !box; i += 1) { box = (await F.nodes(page)).find((n) => /Other property type/i.test(n.label)); if (!box) await F.scroll(page, 120); }
    check('the "Other property type" text box shows', !!box, (await F.text(page)).slice(0, 300));
    await page.screenshot({ path: OUT + 'B02_other_text_box.png' });
    if (box) { await page.mouse.click(box.x + box.w / 2, box.y + box.h / 2); await sleep(800); await page.keyboard.type('Maisonette', { delay: 40 }); await sleep(600); await page.screenshot({ path: OUT + 'B03_other_typed.png' }); }
    note('page errors: ' + JSON.stringify(page.ss.errors).slice(0, 200));
  } catch (e) { console.log('ERROR', e.message); L.results.fail += 1; }
  finally { finish(); try { execSync(`taskkill /PID ${srv.pid} /T /F`, { stdio: 'ignore' }); } catch {} await pctx.close(); process.exit(L.results.fail === 0 ? 0 : 1); }
})();
