'use strict';
/**
 * Inspection reminders: the short reminders the app shows on the optional "Inspection considerations" card of a
 * screen. One bank, published whole, like the phrase banks. Only the drawing is here; what the entries mean and what
 * the server accepts is in reminders-logic.js.
 */
(function () {
  const RL = window.RemindersLogic;
  const LEVEL_HINT = {
    plain: 'Used for a survey level that has no entry of its own below.',
    L2: 'Used for Level 2 surveys. It replaces the All levels entry for Level 2; it is not added to it.',
    L3: 'Used for Level 3 surveys. It replaces the All levels entry for Level 3; it is not added to it.',
  };
  const view = {
    box: null, bar: null, list: null, detail: null, status: null, problem: null, warning: null,
    publishBtn: null, discardBtn: null, builtInBtn: null, search: null,
    index: new Map(), treeProblem: null, skipped: [],
    published: null, publishedCount: 0, builtIn: null,
    original: {}, draft: {}, pending: new Set(), selected: null, query: '', rows: {}, cards: {}, busy: false,
  };

  const changes = () => RL.changesOf(view.original, view.draft);
  const isDirty = () => changes().length > 0;
  const textOf = (id, level) => view.draft[RL.keyOf(id, level)];
  const kindLabel = (kind) => (kind === 'group' ? 'Group' : kind === 'screen' ? 'Screen' : 'Other');
  const levelLabel = (level) => RL.levelOf(level).label;

  // ── loading ──────────────────────────────────────────────────────
  /** The tree of the Home Survey, the same one the Survey Tree page works on. Returns an error message or null. */
  async function loadTree() {
    const store = SS.treeData.store;
    const keep = store.type;
    const error = await SS.treeData.load('inspection');
    // The tree pages open on the type they last showed, and reload it themselves.
    store.type = keep;
    view.index = error ? new Map() : RL.nodeIndex(store.tree);
    return error;
  }

  /** The reminders built into the app: what phones use until a bank is published. Null when they cannot be read. */
  async function loadBuiltIn() {
    try {
      const r = await fetch('assets/banks/completeness_prompts.json', { cache: 'no-store' });
      return r.ok ? RL.parseBank(await r.json()).bank : null;
    } catch (e) { return null; }
  }

  async function load() {
    view.box.replaceChildren(SS.loadingBox('Loading the reminders…'));
    const [live, builtIn, treeProblem] = await Promise.all([
      SS.apiJson('/config/phrase-bank/' + RL.API_TYPE), loadBuiltIn(), loadTree(),
    ]);
    let raw;
    if (live.status === 200 && live.body && live.body.bank) {
      raw = live.body.bank;
      view.published = { version: live.body.version, publishedAt: live.body.publishedAt, checksum: live.body.checksum };
      view.publishedCount = Object.keys(raw).length;
    } else if (live.status === 404) {
      // Nothing published yet: start from the reminders built into the app, so the first publish sends the whole bank.
      if (!builtIn) {
        view.box.replaceChildren(SS.errorBox('The reminders built into the app could not be read.', load));
        return;
      }
      raw = builtIn;
      view.published = null;
      view.publishedCount = 0;
    } else {
      view.box.replaceChildren(SS.errorBox(SS.messageOf(live, 'The reminders could not be loaded.'), load));
      return;
    }
    const parsed = RL.parseBank(raw);
    view.skipped = parsed.skipped;
    view.original = parsed.bank;
    view.draft = RL.clone(parsed.bank);
    view.builtIn = builtIn;
    view.treeProblem = treeProblem;
    view.pending = new Set();
    view.selected = null;
    view.query = '';
    view.rows = {};
    build();
  }

  // ── page ─────────────────────────────────────────────────────────
  function rulesCard() {
    return SS.el('div', 'card rem-rules', [
      SS.el('h3', '', 'How the app picks the reminders for a screen'),
      SS.el('ol', '', [
        SS.el('li', '', 'The screen\'s own entry is used. With none, the group it is in, then the group above that: the nearest entry wins and the ones above it are ignored. A group stands for every screen under it.'),
        SS.el('li', '', 'A Level 2 or Level 3 entry replaces the All levels entry for that level. It is not added to it, so write the whole list in it.'),
        SS.el('li', '', 'An empty Level 2 or Level 3 entry switches the reminders off for that level on that screen or group. The groups above are not asked.'),
      ]),
      SS.el('p', 'muted tiny', 'One reminder per line. The surveyor sees them only when Inspection Reminders is on in the app settings. Nothing here goes into the answers or the report.'),
    ]);
  }

  function build() {
    view.status = SS.el('span', 'muted tree-status');
    view.builtInBtn = SS.button('', addBuiltIn);
    view.builtInBtn.title = 'Phones use the published bank instead of the one built into the app, so a screen missing here shows nothing. '
      + 'This adds every built-in entry the bank does not have. Entries already here are not touched.';
    view.discardBtn = SS.button('Discard changes', discard);
    view.publishBtn = SS.button('Publish', publish, 'primary');
    view.problem = SS.el('div', 'alert err');
    view.problem.setAttribute('role', 'alert');
    view.warning = SS.el('div', 'alert warn');

    view.bar = SS.el('div', 'toolbar tree-bar', [view.status, SS.el('span', 'spacer'), view.builtInBtn, view.discardBtn, view.publishBtn]);
    view.list = SS.el('div', 'tree-nodes');
    view.detail = SS.el('div', 'tree-detail');
    view.search = SS.searchBox('Search a screen, group or reminder', view.query, (q) => {
      view.query = q;
      renderList();
    });
    const add = SS.button('Add reminders for another screen or group', pickNode);
    add.disabled = !view.index.size;

    const notes = [];
    if (view.treeProblem) {
      notes.push(SS.el('div', 'alert warn', 'The survey tree could not be loaded (' + view.treeProblem + '), so screens show by their id '
        + 'and another screen or group cannot be added. Reload this page to try again.'));
    }
    if (view.skipped.length) {
      notes.push(SS.el('div', 'alert warn', 'These entries of the live bank are not text, so the app ignores them and the server would refuse them. '
        + 'They are left out of the next publish: ' + view.skipped.join(', ')));
    }

    view.box.replaceChildren(
      view.bar, view.problem, view.warning, ...notes, rulesCard(),
      SS.el('div', 'tree-layout', [
        SS.el('div', 'tree-nav', [view.search, add, SS.el('div', 'muted tiny', 'Screens and groups that have reminders. Marked ones have changes that are not published.'), view.list]),
        view.detail,
      ]),
    );
    refreshBar();
    renderList();
    renderDetail();
  }

  /** Status line, buttons and problems: everything that depends on the bank as a whole. */
  function refreshBar() {
    const items = changes();
    const errors = RL.validate(view.draft, { publishedCount: view.publishedCount });
    const live = view.published
      ? 'Live: version ' + view.published.version + ', published ' + SS.fmtDate(view.published.publishedAt)
      : 'Nothing published yet: phones use the reminders built into the app. Your first publish sends the whole bank.';
    view.status.textContent = live + (items.length ? ' · ' + items.length + (items.length === 1 ? ' change' : ' changes') + ' not published' : '');
    view.problem.hidden = !(items.length && errors.length);
    view.problem.textContent = errors.join(' ');
    const warnings = items.length ? RL.warningsOf(view.draft) : [];
    view.warning.hidden = !warnings.length;
    view.warning.textContent = warnings.join(' ');
    view.publishBtn.disabled = view.busy || !items.length || errors.length > 0;
    view.discardBtn.disabled = view.busy || !items.length;
    const missing = view.builtIn ? RL.missingBuiltIn(view.draft, view.builtIn).length : 0;
    view.builtInBtn.hidden = !missing;
    view.builtInBtn.textContent = 'Add the ' + missing + ' built-in ' + (missing === 1 ? 'entry' : 'entries') + ' that ' + (missing === 1 ? 'is' : 'are') + ' missing';
  }

  // ── the list on the left ─────────────────────────────────────────
  function shownIds() {
    const ids = new Set([...RL.idsOf(view.draft), ...RL.idsOf(view.original), ...view.pending]);
    if (view.selected) ids.add(view.selected);
    return RL.orderIds([...ids], view.index).filter((id) => {
      if (!view.query) return true;
      const texts = RL.LEVELS.map((l) => textOf(id, l.key)).filter((t) => typeof t === 'string');
      return RL.matchesQuery(view.query, id, RL.nameOf(view.index, id), texts);
    });
  }

  /** "All · L2 · L3 off": which entries the id has. */
  function summaryOf(id) {
    const parts = [];
    for (const level of RL.LEVELS) {
      const text = textOf(id, level.key);
      if (text === undefined) continue;
      const name = level.key === 'plain' ? 'All' : level.key;
      parts.push(RL.stateOf(text) === 'off' ? name + ' off' : name);
    }
    return parts.join(' · ');
  }

  function listItem(id, changed) {
    const info = RL.nameOf(view.index, id);
    const dot = changed ? SS.el('span', 'rem-dot') : null;
    if (dot) dot.title = 'Changed, not published';
    const b = SS.el('button', 'tree-node' + (id === view.selected ? ' active' : ''), [
      SS.el('span', 'kind', kindLabel(info.kind)),
      SS.el('span', 'name', [SS.el('span', '', info.title), SS.el('small', '', info.known ? info.path : id)]),
      dot,
      SS.el('span', 'count', summaryOf(id)),
    ]);
    b.type = 'button';
    b.title = info.known ? info.title + ' (' + id + ')' : id;
    b.addEventListener('click', () => select(id));
    return b;
  }

  function renderList() {
    const changed = new Set(changes().map((c) => c.id));
    const ids = shownIds();
    view.list.replaceChildren(...(ids.length
      ? ids.map((id) => listItem(id, changed.has(id)))
      : [SS.el('p', 'muted', view.query ? 'Nothing matches. Try another word.' : 'No reminders yet. Add a screen or group.')]));
  }

  function select(id) {
    view.selected = id;
    view.rows = {};
    for (const level of RL.LEVELS) view.rows[level.key] = RL.splitLines(textOf(id, level.key));
    renderList();
    renderDetail();
  }

  // ── the entries of the chosen screen or group ────────────────────
  function renderDetail() {
    const id = view.selected;
    view.cards = {};
    if (!id) {
      view.detail.replaceChildren(SS.emptyBox('Choose a screen or group', 'Pick one on the left to change its reminders, or add another screen or group.'));
      return;
    }
    const info = RL.nameOf(view.index, id);
    const unknown = !info.known && view.index.size > 0;
    view.detail.replaceChildren(
      SS.el('div', 'card', [
        SS.el('span', 'muted', info.known ? kindLabel(info.kind) + ' in ' + info.path : 'Not found in the survey tree'),
        SS.el('h3', '', info.title),
        SS.el('div', 'id', id),
        unknown ? SS.el('div', 'alert warn', 'No screen or group of the survey tree has this id, so the app never shows these reminders. They are kept as they are.') : null,
      ]),
      ...RL.LEVELS.map((level) => buildCard(level.key).el),
    );
  }

  /** One entry: its reminders as editable lines, and what the entry does now. */
  function buildCard(level) {
    const key = RL.keyOf(view.selected, level);
    const pills = SS.el('div', 'rem-pills');
    const note = SS.el('div', '');
    const lines = SS.el('div', 'rem-lines');

    // Always the lines of the moment: moving or clearing swaps the list for a new one.
    function drawRows(focus) {
      lines.replaceChildren(...view.rows[level].map((value, i) => lineRow(level, i)));
      if (focus !== undefined && lines.children[focus]) lines.children[focus].querySelector('input').focus();
    }

    const add = SS.button('Add reminder', () => { view.rows[level].push(''); drawRows(view.rows[level].length - 1); });
    const off = SS.button('Switch off', () => switchOff(level));
    off.setAttribute('aria-label', 'Switch off ' + levelLabel(level));
    off.title = 'Leave the entry empty: no reminders for ' + (level === 'plain' ? 'a level without its own entry' : levelLabel(level)) + ' here';
    const remove = SS.button('Remove entry', () => removeEntry(level));
    remove.setAttribute('aria-label', 'Remove the ' + levelLabel(level) + ' entry');
    remove.title = 'Delete the entry: the app looks further up instead';
    const card = SS.el('div', 'card rem-entry', [
      SS.el('div', 'detail-head', [
        SS.el('div', '', [SS.el('h3', '', levelLabel(level)), SS.el('div', 'id', key)]),
        pills,
      ]),
      SS.el('p', 'muted tiny', LEVEL_HINT[level]),
      note, lines,
      SS.el('div', 'rem-actions', [add, off, remove]),
    ]);

    const ref = { el: card, drawRows, pills, note, off, remove };
    view.cards[level] = ref;
    drawRows();
    updateCard(level);
    return ref;
  }

  /** Pills, note and buttons of one card: what depends on the entry's state, without touching the lines being typed. */
  function updateCard(level) {
    const ref = view.cards[level];
    if (!ref) return;
    const key = RL.keyOf(view.selected, level);
    const text = view.draft[key];
    const state = RL.stateOf(text);
    const count = RL.splitLines(text).length;
    const was = Object.prototype.hasOwnProperty.call(view.original, key) ? view.original[key] : undefined;
    const bits = [];
    if (state === 'lines') bits.push(SS.el('span', 'pill ok', count + (count === 1 ? ' reminder' : ' reminders')));
    else if (state === 'off') bits.push(SS.el('span', 'pill off', 'Switched off'));
    else bits.push(SS.el('span', 'pill idle', 'Not set'));
    if (was !== text) bits.push(SS.el('span', 'pill warn', 'Changed'));
    ref.pills.replaceChildren(...bits);

    const where = level === 'plain' ? 'a level without its own entry' : levelLabel(level);
    if (state === 'off') {
      ref.note.className = 'option-note';
      ref.note.textContent = 'Switched off: no reminders are shown on this screen or group for ' + where + ', and the groups above are not asked.';
    } else if (state === 'none') {
      ref.note.className = 'muted tiny';
      ref.note.textContent = level === 'plain'
        ? 'Not set. With no entry here the app looks at the group above.'
        : 'Not set. ' + levelLabel(level) + ' surveys use the All levels entry of this screen or group; with none, the group above.';
    } else {
      ref.note.className = '';
      ref.note.textContent = '';
    }
    ref.note.hidden = state === 'lines';
    ref.off.hidden = state === 'off';
    ref.remove.hidden = state === 'none';
  }

  /** Something in the bank changed: the card, the list and the bar follow. */
  function changed(level) {
    updateCard(level);
    refreshBar();
    renderList();
  }

  function commit(level) {
    RL.applyEdit(view.draft, view.selected, level, view.rows[level]);
    changed(level);
  }

  function lineRow(level, i) {
    const rows = view.rows[level];
    const input = SS.el('input', 'option-input');
    input.type = 'text';
    input.value = rows[i];
    input.spellcheck = true;
    input.setAttribute('aria-label', levelLabel(level) + ' reminder ' + (i + 1));
    input.addEventListener('input', () => { rows[i] = input.value; commit(level); });
    // Leaving the box shows what is kept: no bullet, no spaces at the ends.
    input.addEventListener('change', () => {
      const clean = RL.cleanLine(input.value);
      if (clean !== input.value) { input.value = clean; rows[i] = clean; }
    });
    input.addEventListener('keydown', (ev) => {
      if (ev.key !== 'Enter') return;
      ev.preventDefault();
      rows.splice(i + 1, 0, '');
      view.cards[level].drawRows(i + 1);
    });

    const up = SS.button('↑', () => moveRow(level, i, -1));
    up.setAttribute('aria-label', 'Move reminder ' + (i + 1) + ' up');
    up.disabled = i === 0;
    const down = SS.button('↓', () => moveRow(level, i, 1));
    down.setAttribute('aria-label', 'Move reminder ' + (i + 1) + ' down');
    down.disabled = i === rows.length - 1;
    const del = SS.button('Delete', () => deleteRow(level, i));
    del.setAttribute('aria-label', 'Delete reminder ' + (i + 1));
    return SS.el('div', 'rem-line', [input, up, down, del]);
  }

  function moveRow(level, i, dir) {
    view.rows[level] = RL.moveLine(view.rows[level], i, dir);
    commit(level);
    view.cards[level].drawRows(i + dir);
  }

  function deleteRow(level, i) {
    view.rows[level].splice(i, 1);
    commit(level);
    view.cards[level].drawRows(Math.min(i, view.rows[level].length - 1));
  }

  async function switchOff(level) {
    const has = RL.splitLines(textOf(view.selected, level)).length > 0;
    if (has && !(await SS.confirmBox({
      title: 'Switch off ' + levelLabel(level) + '?',
      body: 'The reminders of this entry are removed and the entry is left empty, so none are shown. Nothing is live until you publish.',
      okText: 'Switch off',
      danger: true,
    }))) return;
    view.rows[level] = [];
    RL.switchOff(view.draft, view.selected, level);
    view.cards[level].drawRows();
    changed(level);
  }

  async function removeEntry(level) {
    const has = RL.splitLines(textOf(view.selected, level)).length > 0;
    if (has && !(await SS.confirmBox({
      title: 'Remove the ' + levelLabel(level) + ' entry?',
      body: 'Its reminders are deleted and the app looks further up instead. Nothing is live until you publish.',
      okText: 'Remove entry',
      danger: true,
    }))) return;
    view.rows[level] = [];
    RL.removeEntry(view.draft, view.selected, level);
    view.cards[level].drawRows();
    changed(level);
  }

  // ── adding a screen or group, from the tree ──────────────────────
  function pickNode() {
    const results = SS.el('div', 'tree-nodes rem-picks');
    const count = SS.el('p', 'muted tiny');
    let dialog;
    const have = new Set(RL.idsOf(view.draft));
    const draw = (query) => {
      const found = RL.searchNodes(view.index, query);
      results.replaceChildren(...(found.items.length ? found.items.map((n) => {
        const has = have.has(n.id);
        const b = SS.el('button', 'tree-node', [
          SS.el('span', 'kind', kindLabel(n.kind)),
          SS.el('span', 'name', [SS.el('span', '', n.title), SS.el('small', '', n.path)]),
          has ? SS.el('span', 'count', 'Has reminders') : null,
        ]);
        b.type = 'button';
        b.title = n.id;
        b.addEventListener('click', () => { dialog.close(); choose(n.id); });
        return b;
      }) : [SS.el('p', 'muted', 'Nothing matches. Try another word.')]));
      count.textContent = found.total > found.items.length
        ? 'Showing ' + found.items.length + ' of ' + found.total + '. Type more of the name to narrow it.'
        : (query ? found.total + ' found' : 'Groups of the survey. Type to find a screen.');
    };
    const search = SS.searchBox('Search by name or id', '', draw);
    const cancel = SS.button('Cancel', () => dialog.close());
    dialog = SS.openDialog([
      SS.el('h3', '', 'Add reminders for a screen or group'),
      SS.el('p', 'muted', 'Pick it from the survey. A group stands for every screen under it.'),
      search, count, results,
      SS.el('div', 'dialog-actions', [cancel]),
    ]);
    dialog.classList.add('wide');
    draw('');
    search.focus();
  }

  function choose(id) {
    if (!RL.idsOf(view.draft).includes(id)) view.pending.add(id);
    view.query = '';
    view.search.value = '';
    select(id);
  }

  // ── the bank as a whole ──────────────────────────────────────────
  function addBuiltIn() {
    const n = RL.addBuiltIn(view.draft, view.builtIn);
    SS.toast(n + ' built-in ' + (n === 1 ? 'entry' : 'entries') + ' added. Nothing is live until you publish.', 'ok');
    if (view.selected) select(view.selected); else renderList();
    refreshBar();
  }

  async function discard() {
    const yes = await SS.confirmBox({
      title: 'Discard your changes?',
      body: 'The bank goes back to what was loaded. Nothing has been published.',
      okText: 'Discard',
      danger: true,
    });
    if (!yes) return;
    view.draft = RL.clone(view.original);
    view.pending = new Set();
    if (view.selected) select(view.selected); else renderList();
    refreshBar();
  }

  /** What is about to go live, in plain words. Resolves true on Publish. */
  function confirmPublish(items) {
    const nameOfChange = (c) => RL.nameOf(view.index, c.id).title + ', ' + levelLabel(c.level);
    const verb = (c) => (c.kind === 'removed' ? 'Removed' : c.off ? 'Switched off' : c.kind === 'added' ? 'Added' : 'Changed');
    const list = SS.el('ul', 'review-list', items.slice(0, 40).map((c) => SS.el('li', '', [
      SS.el('b', '', verb(c) + ': ' + nameOfChange(c)),
      SS.el('span', 'muted', c.key),
    ])));
    const more = items.length > 40 ? SS.el('p', 'muted', 'And ' + (items.length - 40) + ' more.') : null;
    const whole = Object.keys(view.draft).length;
    return new Promise((resolve) => {
      let go = false;
      const cancel = SS.button('Cancel', () => dialog.close());
      const ok = SS.button('Publish', () => { go = true; dialog.close(); }, 'primary');
      const dialog = SS.openDialog([
        SS.el('h3', '', 'Publish to all phones?'),
        SS.el('p', 'muted', 'The whole bank (' + whole + ' entries) is published, so every entry not listed here stays as it is. '
          + 'Phones pick it up the next time the app is opened with internet.'),
        list, more,
        SS.el('div', 'dialog-actions', [cancel, ok]),
      ], () => resolve(go));
      dialog.classList.add('wide');
      cancel.focus();
    });
  }

  async function publish() {
    const items = changes();
    const errors = RL.validate(view.draft, { publishedCount: view.publishedCount });
    if (!items.length || errors.length) return;
    if (!(await confirmPublish(items))) return;

    view.busy = true;
    refreshBar();
    view.publishBtn.textContent = 'Publishing…';
    try {
      // The bank is published whole, so another publish since this page opened would be replaced.
      const latest = await SS.apiJson('/config/phrase-bank/' + RL.API_TYPE);
      if (latest.status !== 200 && latest.status !== 404) {
        SS.toast('NOT published: ' + SS.messageOf(latest, 'the live version could not be checked.'), 'err');
        return;
      }
      const liveVersion = latest.status === 200 && latest.body ? latest.body.version : 0;
      if (RL.publishedChanged(view.published ? view.published.version : 0, liveVersion)) {
        const anyway = await SS.confirmBox({
          title: 'Someone published since you opened this page',
          body: 'Version ' + liveVersion + ' is live now, and you started from ' + (view.published ? 'version ' + view.published.version : 'the built-in reminders')
            + '. Publishing replaces it with the bank on your screen. To see their changes first, cancel and reload the page: the changes you have not published are lost then.',
          okText: 'Publish anyway',
          danger: true,
        });
        if (!anyway) return;
      }
      const r = await SS.apiJson('/admin/config/phrase-bank/upload', { method: 'POST', auth: true, body: RL.buildUpload(view.draft) });
      if (r.status === 201 || r.status === 200) {
        view.original = RL.clone(view.draft);
        view.published = { version: r.body.version, publishedAt: r.body.publishedAt, checksum: r.body.checksum };
        view.publishedCount = Object.keys(view.draft).length;
        view.pending = new Set();
        SS.toast(r.body.unchanged ? 'Already live, nothing changed.' : 'Published: version ' + r.body.version + '. Phones pick it up the next time the app is opened with internet.', 'ok');
        if (view.selected) select(view.selected); else renderList();
        return;
      }
      if (r.status === 401) { await SS.signOut('Your session expired. Please sign in again.'); return; }
      if (r.status === 403) { SS.toast('This account cannot publish reminders.', 'err'); return; }
      SS.toast('NOT published: ' + SS.messageOf(r, 'server error ' + r.status), 'err');
    } finally {
      view.busy = false;
      view.publishBtn.textContent = 'Publish';
      refreshBar();
    }
  }

  window.SSPages.reminders = {
    render(box) {
      view.box = box;
      view.original = {};
      view.draft = {};
      load();
    },
    unsaved: () => isDirty(),
  };
})();
