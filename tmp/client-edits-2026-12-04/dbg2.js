const DEEP = 'E:/survey-scriber/tmp/client-edits-2026-11-04/deep/';
const L = require(DEEP + 'lib'); const F = require(DEEP + 'flut');
const { sleep } = L; const { chromium } = require('playwright');
const { spawn, execSync } = require('child_process');
const st = JSON.parse(require('fs').readFileSync('state.json','utf8'));
(async () => {
  const srv = spawn('C:/Users/DELL/AppData/Local/Programs/Python/Python313/python.exe', ['-m','http.server','4610','--bind','127.0.0.1'], { cwd: 'E:/sv-old/build/web', stdio: 'ignore' });
  await sleep(1500);
  const browser = await chromium.launch({ headless: true, executablePath: 'C:/Users/DELL/AppData/Local/ms-playwright/chromium-1243/chrome-win64/chrome.exe' });
  try {
    const page = await F.openApp(browser);
    await F.login(page, st.EMAIL); await sleep(8000);
    const id = 'activity_outside_property_main_walls_about_wall__cavity_brick_wall';
    await page.evaluate((h) => { location.hash = h; }, `#/survey/${st.V}/valuation/section/property_inspection/screen/${id}`);
    await sleep(6000); await F.enable(page);
    const n = await F.scrollTo(page, 'main building'); await page.mouse.click(n.x + n.w/2, n.y + n.h/2); await sleep(900); await F.enable(page);
    const g = await F.scrollTo(page, 'Good', 30, 260); console.log('Good node', JSON.stringify(g));
    await page.mouse.click(g.x + g.w/2, g.y + g.h/2); await sleep(900); await F.enable(page);
    const lt = await page.evaluate(() => [...document.querySelectorAll('flt-semantics')].filter((e) => !e.querySelector('flt-semantics')).map((e) => (e.textContent || e.getAttribute('aria-label') || '').trim()).filter(Boolean));
    console.log(JSON.stringify(lt));
    const ns = await F.nodes(page); console.log(JSON.stringify(ns.filter(x => x.role==='radio').map(x=>({l:x.label,c:x.checked,s:x.selected,y:Math.round(x.y)}))));
  } finally { await browser.close(); try { execSync(`taskkill /PID ${srv.pid} /T /F`, {stdio:'ignore'}); } catch {} }
})();
