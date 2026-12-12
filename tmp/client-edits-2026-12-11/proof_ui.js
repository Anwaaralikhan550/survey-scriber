// Helpers shared by the proof stages: driving the Flutter web app through its accessibility tree.
exports.makeUi = (c) => {
  const { page, L, F, bring, leafTexts, shot, isTicked } = c;
  const { note, sleep } = L;

  // words that are leaf text of the accessibility tree (dropdown labels, headings, the options of an open sheet): place them
  const rectsOf = (words) => page.evaluate((w) => [...document.querySelectorAll('flt-semantics')]
    .filter((x) => {
      if (x.querySelector('flt-semantics')) return false;
      const t = (x.textContent || x.getAttribute('aria-label') || '').trim();
      // a dropdown that has a value reads "label", a line break, then the value
      return t === w || t.startsWith(w + String.fromCharCode(10));
    })
    .map((e) => { const r = e.getBoundingClientRect(); return { x: r.x, y: r.y, w: r.width, h: r.height }; }), words);
  const scrollTop = async () => { for (let k = 0; k < 8; k += 1) await F.scroll(page, -2500, 195, 400); await sleep(500); };
  const bringLeaf = async (words) => {
    // the list is built as it scrolls: from wherever it is, go to the top first when the words are not there
    if (!(await rectsOf(words)).length) await scrollTop();
    for (let i = 0; i < 60; i += 1) {
      const rs = await rectsOf(words);
      const r = rs[0];
      if (r && r.y > 90 && r.y < 715) return r;
      if (r) {
        // above the visible part (negative) or below it: move the words to about a third of the screen
        const dy = r.y - 300;
        await F.scroll(page, Math.abs(dy) < 60 ? (dy < 0 ? -60 : 60) : dy);
      } else await F.scroll(page, 260);
    }
    return null;
  };
  const clickRect = async (r) => { await page.mouse.click(r.x + r.w / 2, r.y + r.h / 2); };
  const clickNode = async (n) => { await page.mouse.click(n.x + n.w / 2, n.y + n.h / 2); await sleep(1200); await F.enable(page); };

  // the pinned Live Preview bar: open when its card shows "Add Note"; it covers the bottom of the screen when open
  const setPreview = async (wantOpen) => {
    const isOpen = async () => (await leafTexts(page)).includes('Add Note');
    if ((await isOpen()) === wantOpen) return;
    const bar = (await rectsOf('Live Preview'))[0];
    if (bar) { await clickRect(bar); await sleep(1400); await F.enable(page); }
    if ((await isOpen()) !== wantOpen) { await page.mouse.click(150, wantOpen ? 752 : 625); await sleep(1400); await F.enable(page); }
  };

  /** Opens the dropdown with this label and picks the option with these words (the sheet is at the bottom: the lowest match). */
  const pick = async (label, optionWords) => {
    await setPreview(false);
    const n = await bringLeaf(label);
    if (!n) throw new Error('no dropdown ' + label);
    await clickRect(n);
    await sleep(1800);
    const rs = (await rectsOf(optionWords)).sort((a, b) => b.y - a.y);
    if (!rs.length) { await shot(page, 'x_pickfail'); throw new Error(`dropdown ${label}: no option "${optionWords}"`); }
    await clickRect(rs[0]);
    await sleep(1800);
    await F.enable(page);
  };
  const openSheet = async (label) => { const n = await bringLeaf(label); await clickRect(n); await sleep(1800); };
  const closeSheet = async () => { await page.mouse.click(195, 150); await sleep(1500); await F.enable(page); };

  // The state of a tick, read twice a moment apart: the accessibility tree is a little behind the screen.
  const boxOf = async (target) => {
    const all = await F.nodes(page);
    return all.filter((x) => x.role === 'checkbox' && x.y >= target.y - 2 && x.y <= target.y + 40).sort((a, b) => a.y - b.y)[0];
  };
  const isOn = async (target) => {
    for (let k = 0; k < 2; k += 1) {
      const b = await boxOf(target);
      if (b && b.checked === 'true') return true;
      await sleep(800);
      await F.enable(page);
    }
    return false;
  };
  /**
   * A tick that is on stays on. [heading] names the group when the same words are also elsewhere on the screen (a heading of
   * the same name, a second list): the tick is the first one under that heading.
   */
  const tick = async (word, heading = null) => {
    let lastY = null;
    for (let attempt = 0; attempt < 8; attempt += 1) {
      let target;
      if (heading) {
        const h = await bringLeaf(heading);
        if (!h) throw new Error('no heading ' + heading);
        const under = (await F.nodes(page)).filter((n) => n.label === word && n.y > h.y).sort((a, b) => a.y - b.y)[0];
        if (!under) { await F.scroll(page, 200); continue; }
        target = under;
      } else {
        target = await bring(page, word);
        if (!target) throw new Error('no tick ' + word);
      }
      // an open preview covers the bottom of the screen (and the list then scrolls further): take the tick above it
      // unless the list cannot move any more
      if (target.y > 540 && (lastY === null || Math.abs(lastY - target.y) > 5)) {
        lastY = target.y;
        await F.scroll(page, target.y - 380);
        continue;
      }
      // a radio (one choice of a list) switches off when it is tapped again: tap it once, and only when it is not chosen
      if (target.role === 'radio') {
        if (target.checked !== 'true' && target.selected !== 'true') await clickNode(target);
        return;
      }
      const on = await isOn(target);
      if (process.env.PROOF_DEBUG) console.log('tick', word, 'attempt', attempt, 'y', Math.round(target.y), 'on', on);
      if (on) return;
      // the screen moves when the preview opens: whether the tap took is read at the start of the next round, from the new place
      if (attempt < 7) await clickNode(target);
      lastY = null;
    }
    await shot(page, 'x_tickfail');
    throw new Error(`tick "${word}" would not switch on`);
  };
  const ticks = async (...words) => { for (const w of words) { if (Array.isArray(w)) await tick(w[0], w[1]); else await tick(w); } await sleep(400); };
  const top = async () => { await scrollTop(); };
  /** Screenshot with [word] brought into view (the top of the screen when it is null). */
  const shotWith = async (name, word) => {
    await setPreview(false);
    await top();
    if (word) {
      let n = await bring(page, word);
      if (!n) n = await bringLeaf(word); // a heading is leaf text, not a labelled node
      if (!n) note(`${name}: "${word}" not found to bring into view`);
      // with the preview open the list is only the top of the screen: put the words about a third down
      const ys = [...(await F.nodes(page)).filter((x) => x.label === word).map((x) => x.y), ...(await rectsOf(word)).map((r) => r.y)].filter((y) => y > 0);
      if (ys.length && ys[0] > 330) { await F.scroll(page, ys[0] - 250); await sleep(600); }
    }
    await sleep(500);
    await shot(page, name);
  };
  return { rectsOf, bringLeaf, clickRect, clickNode, setPreview, pick, openSheet, closeSheet, tick, ticks, top, shotWith };
};
