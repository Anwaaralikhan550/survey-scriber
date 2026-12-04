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
    for (const id of ['activity_outside_property_condition','val_wall_tie_corrosion']) {
      await page.evaluate((h) => { location.hash = h; }, `#/survey/${st.V}/valuation/section/property_inspection/screen/${id}`);
      await sleep(6000); await F.enable(page);
      const ns = await F.nodes(page);
      console.log(id, JSON.stringify(ns.map(n => ({r:n.role,l:n.label.slice(0,40),y:Math.round(n.y),h:Math.round(n.h)}))));
    }
  } finally { await browser.close(); try { execSync(`taskkill /PID ${srv.pid} /T /F`, {stdio:'ignore'}); } catch {} }
})();
