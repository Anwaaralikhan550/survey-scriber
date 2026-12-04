const DEEP = 'E:/survey-scriber/tmp/client-edits-2026-11-04/deep/';
const L = require(DEEP + 'lib'); const F = require(DEEP + 'flut');
const { sleep } = L; const { chromium } = require('playwright');
const { spawn, execSync } = require('child_process');
const st = JSON.parse(require('fs').readFileSync('state.json','utf8'));
(async () => {
  const srv = spawn(L.PY||'C:/Users/DELL/AppData/Local/Programs/Python/Python313/python.exe', ['-m','http.server','4610','--bind','127.0.0.1'], { cwd: process.argv[2] || 'E:/sv-old/build/web', stdio: 'ignore' });
  await sleep(1500);
  const browser = await chromium.launch({ headless: true, executablePath: 'C:/Users/DELL/AppData/Local/ms-playwright/chromium-1243/chrome-win64/chrome.exe' });
  try {
    const page = await F.openApp(browser);
    await F.login(page, st.EMAIL);
    await sleep(8000);
    const id = process.argv[3] || 'activity_outside_property_main_walls_about_wall__cavity_brick_wall';
    await page.evaluate((h) => { location.hash = h; }, `#/survey/${st.V}/valuation/section/property_inspection/screen/${id}`);
    await sleep(6000); await F.enable(page);
    const ns = await F.nodes(page);
    console.log(JSON.stringify(ns.filter(n => n.y > 560).map(n => ({r:n.role,l:n.label.slice(0,90),y:Math.round(n.y),c:n.checked,s:n.selected})), null, 0));
    console.log('ALL', ns.length);
    console.log(JSON.stringify(ns.filter(n => /Good|Condition/.test(n.label)).map(n => ({r:n.role,l:n.label,y:Math.round(n.y),c:n.checked,s:n.selected}))));
  } finally { await browser.close(); try { execSync(`taskkill /PID ${srv.pid} /T /F`, {stdio:'ignore'}); } catch {} }
})();
