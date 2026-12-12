// Proof for the second client file of 12 Dec 2026 ("Surveyscriber Edit 11 Dec (1).docx"), final build in a real browser.
// 1. About Property ends with Road, Noisy Area, Facilities, Local Environment. 2. Local Environment no longer has the six ticks Noisy Area has.
exports.run = async (c) => {
  const { page, L, F, go, shot, inspHash, I, leafTexts } = c;
  const { check, section, sleep } = L;
  const REMOVED = ['Railway line', 'Busy road', 'Commercial premises', 'Industrial premises', 'Public house', 'School'];

  /** Every label the list shows while it is scrolled from the top to the bottom, with the first place each was seen. */
  const scan = async (steps, dy) => {
    const seen = [];
    for (let k = 0; k < steps; k += 1) {
      for (const n of await F.nodes(page)) if (n.label && !seen.includes(n.label)) seen.push(n.label);
      for (const t of await leafTexts(page)) if (t && !seen.includes(t)) seen.push(t);
      await F.scroll(page, dy);
      await sleep(500);
    }
    return seen;
  };
  const top = async () => { for (let k = 0; k < 8; k += 1) await F.scroll(page, -2500, 195, 400); await sleep(500); };

  section('N01 About Property: the order of the screens');
  try {
    await go(page, `#/survey/${I}/inspection/section/D`, 12000);
    await F.enable(page);
    await sleep(5000);
    await F.enable(page);
    if (process.env.PROOF_DEBUG) console.log('LIST', JSON.stringify((await F.nodes(page)).map((n) => [n.role, n.label, Math.round(n.y)])).slice(0, 1500));
    await top();
    const seen = await scan(14, 300);
    const names = ['Property Location density', 'Road', 'Noisy Area', 'Facilities', 'Local Environment'];
    const pos = names.map((w) => seen.findIndex((l) => l === w || l.startsWith(w + '\n') || l.includes(w)));
    check('the list shows Location, Road, Noisy Area, Facilities, Local Environment in that order (last four at the bottom)',
      pos.every((p) => p >= 0) && pos.every((p, i) => i === 0 || p > pos[i - 1]), JSON.stringify(pos) + ' ' + seen.join(' | ').slice(0, 600));
    for (let k = 0; k < 8; k += 1) await F.scroll(page, 600);
    await sleep(800);
    await shot(page, 'N01_about_property_list_bottom');
  } catch (e) {
    check('N01 ran', false, String(e && e.message || e).slice(0, 300));
  }

  section('N02 Local Environment: the six ticks are gone');
  try {
    await go(page, inspHash('D', 'activity_property_local_environment'), 9000);
    await F.enable(page);
    await top();
    const seen = await scan(6, 300);
    const text = seen.join(' | ');
    for (const w of REMOVED) check(`Local Environment has no "${w}"`, !seen.some((l) => l === w || l.startsWith(w + '\n')), text.slice(0, 400));
    for (const w of ['No adverse features found', 'Susceptible to flooding', 'Electricity substation', 'Overhead power lines', 'Pylons', 'Airport flight path']) {
      check(`Local Environment still has "${w}"`, seen.some((l) => l === w || l.startsWith(w + '\n')), text.slice(0, 400));
    }
    await top();
    await shot(page, 'N02_local_environment_without_the_six');
  } catch (e) {
    check('N02 ran', false, String(e && e.message || e).slice(0, 300));
  }

  section('N03 Noisy Area still has what the client said it has');
  try {
    await go(page, inspHash('D', 'activity_property_is_noisy_area'), 9000);
    await F.enable(page);
    await top();
    const seen = await scan(5, 300);
    for (const w of ['train lines or a station', 'major roads', 'commercial premises', 'industrial premises', 'schools']) {
      check(`Noisy Area has "${w}"`, seen.some((l) => l === w || l.startsWith(w + '\n')), seen.join(' | ').slice(0, 400));
    }
    await top();
    await shot(page, 'N03_noisy_area');
  } catch (e) {
    check('N03 ran', false, String(e && e.message || e).slice(0, 300));
  }
};
