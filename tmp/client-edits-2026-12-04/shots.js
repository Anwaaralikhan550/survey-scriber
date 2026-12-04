const DEEP = 'E:/survey-scriber/tmp/client-edits-2026-11-04/deep/';
const fs = require('fs');
const L = require(DEEP + 'lib'); const F = require(DEEP + 'flut');
const { sleep } = L; const { chromium } = require('playwright');
const { spawn, execSync } = require('child_process');
const st = JSON.parse(fs.readFileSync('state.json', 'utf8'));
const OUT = 'E:/survey-scriber/tmp/client-edits-2026-12-04/proof/';
(async () => {
  const srv = spawn('C:/Users/DELL/AppData/Local/Programs/Python/Python313/python.exe', ['-m', 'http.server', '4610', '--bind', '127.0.0.1'], { cwd: 'E:/survey-scriber/build/web', stdio: 'ignore' });
  await sleep(1500);
  const pctx = await chromium.launchPersistentContext('E:/survey-scriber/tmp/client-edits-2026-12-04/profile', { headless: true, executablePath: 'C:/Users/DELL/AppData/Local/ms-playwright/chromium-1243/chrome-win64/chrome.exe', viewport: { width: 390, height: 844 } });
  const browser = { newContext: async () => pctx, close: async () => pctx.close() };
  try {
    const page = await F.openApp(browser); await sleep(5000); await F.enable(page);
    const bring = async (what) => {
      for (let i = 0; i < 60; i += 1) {
        if (i === 30) for (let k = 0; k < 8; k += 1) await F.scroll(page, -2500, 195, 400);
        const ns = await F.nodes(page);
        const lim = ns.some((x) => x.label === 'Live Preview') ? 480 : 700;
        const n = ns.find((x) => x.label === what && x.y > 250 && x.y < lim);
        if (n) return n;
        const below = ns.find((x) => x.label === what && x.y >= lim);
        await F.scroll(page, below ? Math.max(120, below.y - 340) : 240);
      }
      return null;
    };
    const jobs = [
      ['outside_property_roof_covering', 'mineral felt', 'B_roof_flat'], ['outside_property_roof_covering', 'Lead', 'B_roof_flashings'],
      ['activity_outside_property_main_walls', 'timber cladding', 'B_walls_cladding'], ['activity_outside_property_main_walls', 'Wall Tie Corrosion', 'B_walls_walltie'],
      ['activity_inside_property_about_roof_structure', 'wet rot', 'B_roofstruct_timber'], ['val_floor_ext', 'Felt', 'B_floor_dpc'], ['activity_inside_property_wap_walls', 'Paint', 'B_wap_decorations'],
    ];
    for (const [id, word, name] of jobs) {
      await page.evaluate((h) => { location.hash = h; }, `#/survey/${st.V}/valuation/section/property_inspection/screen/${id}`);
      await sleep(6500); await F.enable(page);
      const n = await bring(word);
      await sleep(600);
      await page.screenshot({ path: OUT + name + '.png' });
      console.log(name, n ? 'ok' : 'NOT FOUND');
    }
  } finally { await pctx.close(); try { execSync(`taskkill /PID ${srv.pid} /T /F`, { stdio: 'ignore' }); } catch {} }
})();
