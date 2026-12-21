/**
 * Logic of the Inspection reminders page, with no browser in it, shared with the node tests.
 *
 * The bank (bank type "completeness_prompts") is a flat map {key: text}. A key is the id of a screen or group of the
 * Home Survey tree, with an optional suffix "@LEVEL_2" or "@LEVEL_3". The text holds one reminder per line.
 * How the app reads it (lib/features/property_inspection/domain/completeness_prompts.dart):
 *   - the nearest id up the screen's groups that has an entry wins, and the ones above it are not asked;
 *   - a level entry REPLACES the plain entry of the same id for that level, it does not add to it;
 *   - an EMPTY entry means "no reminders" there, and the ids above are not asked either.
 * The server (config.service.ts validatePhraseBank / uploadPhraseBank) wants text for every key, a bank that is not
 * empty, at most 8 MB, and refuses a bank with less than half the entries of the one that is live.
 */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.RemindersLogic = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  /** Bank type name used by the server API. */
  const API_TYPE = 'completeness_prompts';
  const MAX_BYTES = 8 * 1024 * 1024;

  /** The three entries a screen or group can have. */
  const LEVELS = [
    { key: 'plain', suffix: '', label: 'All levels' },
    { key: 'L2', suffix: '@LEVEL_2', label: 'Level 2' },
    { key: 'L3', suffix: '@LEVEL_3', label: 'Level 3' },
  ];
  const levelOf = (key) => LEVELS.find((l) => l.key === key);
  const KEY_RE = /^(.+)@LEVEL_([23])$/;
  const has = (obj, key) => Object.prototype.hasOwnProperty.call(obj, key);

  /** "group_x@LEVEL_3" -> {id: 'group_x', level: 'L3'}; a key without suffix is the plain entry. */
  function splitKey(key) {
    const m = KEY_RE.exec(String(key));
    return m ? { id: m[1], level: 'L' + m[2] } : { id: String(key), level: 'plain' };
  }
  const keyOf = (id, level) => id + levelOf(level).suffix;

  // ── lines (the same rule as CompletenessPrompts.linesOf in the app) ──
  /** One reminder: a leading bullet is dropped, the ends are trimmed. */
  const cleanLine = (raw) => String(raw == null ? '' : raw).replace(/^\s*[-*•]\s*/, '').trim();
  /** The reminders of a text, one per line; empty lines are not reminders. */
  const splitLines = (text) => String(text == null ? '' : text).split(/\r?\n/).map(cleanLine).filter(Boolean);
  /** The text kept in the bank for these lines: one reminder per line, separated by a newline. */
  const joinLines = (lines) => (lines || []).map(cleanLine).filter(Boolean).join('\n');

  /** 'none' = no entry (the app looks further up), 'off' = an empty entry (no reminders), 'lines' = reminders. */
  const stateOf = (text) => (text === undefined ? 'none' : splitLines(text).length ? 'lines' : 'off');

  /** Moves line i up (-1) or down (+1); returns a new list, the same one when it cannot move. */
  function moveLine(lines, i, dir) {
    const out = lines.slice();
    const j = i + dir;
    if (i < 0 || i >= out.length || j < 0 || j >= out.length) return out;
    [out[i], out[j]] = [out[j], out[i]];
    return out;
  }

  // ── the bank ──
  /** The bank as the editor works on it. Anything that is not text cannot be published, so it is reported, not kept. */
  function parseBank(raw) {
    const bank = {};
    const skipped = [];
    if (raw && typeof raw === 'object' && !Array.isArray(raw)) {
      for (const [key, value] of Object.entries(raw)) {
        if (typeof value === 'string') bank[key] = value; else skipped.push(key);
      }
    }
    return { bank, skipped };
  }

  const clone = (bank) => ({ ...bank });

  /** Every entry of the bank, with the screen or group and the level it belongs to. */
  function entriesOf(bank) {
    return Object.keys(bank || {}).map((key) => {
      const { id, level } = splitKey(key);
      return { key, id, level, text: bank[key], lines: splitLines(bank[key]), state: stateOf(bank[key]) };
    });
  }

  /** The screens and groups that have at least one entry, in the order the bank lists them. */
  function idsOf(bank) {
    return [...new Set(Object.keys(bank || {}).map((key) => splitKey(key).id))];
  }

  /** The text of the plain, Level 2 and Level 3 entries of an id (undefined when there is none). */
  function textsOf(bank, id) {
    const out = {};
    for (const level of LEVELS) {
      const key = keyOf(id, level.key);
      out[level.key] = has(bank, key) ? bank[key] : undefined;
    }
    return out;
  }

  /**
   * Sets one entry from the lines in the editor (blank lines may be among them: the editor keeps a row while it is
   * being typed). Nothing typed yet leaves the entry as it is; clearing an entry that had reminders switches it off.
   * Returns the state of the entry afterwards. Changes `bank` in place.
   */
  function applyEdit(bank, id, level, lines) {
    const key = keyOf(id, level);
    const text = joinLines(lines);
    if (text) bank[key] = text;
    else if (has(bank, key) && splitLines(bank[key]).length) bank[key] = '';
    return stateOf(has(bank, key) ? bank[key] : undefined);
  }

  /** An empty entry: no reminders for that level on that screen or group. It is kept as empty text, never dropped. */
  function switchOff(bank, id, level) {
    bank[keyOf(id, level)] = '';
  }

  /** Takes the entry away, so the app looks further up again. */
  function removeEntry(bank, id, level) {
    delete bank[keyOf(id, level)];
  }

  /** What differs between two banks: [{key, id, level, kind: 'added' | 'edited' | 'removed', off}] */
  function changesOf(before, after) {
    const out = [];
    for (const key of Object.keys(after)) {
      const base = { key, ...splitKey(key) };
      if (!has(before, key)) out.push({ ...base, kind: 'added', off: stateOf(after[key]) === 'off' });
      else if (before[key] !== after[key]) out.push({ ...base, kind: 'edited', off: stateOf(after[key]) === 'off' });
    }
    for (const key of Object.keys(before)) {
      if (!has(after, key)) out.push({ key, ...splitKey(key), kind: 'removed', off: false });
    }
    return out;
  }

  // ── what the server accepts ──
  const byteLength = (s) => new TextEncoder().encode(s).length;

  /** Reasons the server would refuse this bank. `publishedCount` is how many entries the live bank has (0 when none). */
  function validate(bank, { publishedCount = 0 } = {}) {
    const errors = [];
    const keys = Object.keys(bank || {});
    if (keys.length === 0) errors.push('There are no reminders at all. The server does not accept an empty bank.');
    for (const key of keys) {
      if (typeof bank[key] !== 'string') errors.push('The entry "' + key + '" is not text.');
    }
    if (byteLength(JSON.stringify(bank || {})) > MAX_BYTES) errors.push('The bank is larger than 8 MB.');
    // The same rule as the server: fewer than half of the live entries is refused.
    if (publishedCount > 0 && keys.length < publishedCount * 0.5) {
      errors.push('This would leave ' + keys.length + ' entries where ' + publishedCount + ' are live. The server refuses a bank '
        + 'with less than half of the live entries. Remove fewer entries in one publish.');
    }
    return errors;
  }

  /** Things that are allowed but easy to get wrong. */
  function warningsOf(bank) {
    const entries = entriesOf(bank);
    const out = [];
    if (entries.length && entries.every((e) => e.state === 'off')) {
      out.push('Every entry is switched off. The app treats a bank with no reminders as empty and then uses the reminders '
        + 'built into the app instead.');
    }
    return out;
  }

  /** The body of POST /admin/config/phrase-bank/upload: the whole bank. */
  function buildUpload(bank) {
    return { bankType: API_TYPE, bank: { ...bank } };
  }

  /** True when the live bank is another version than the one this page started from (0 = nothing published). */
  const publishedChanged = (loadedVersion, latestVersion) => (loadedVersion || 0) !== (latestVersion || 0);

  // ── the entries the app has built in ──
  /** Keys of the bundled bank that the bank in hand does not have. */
  const missingBuiltIn = (bank, builtIn) => Object.keys(builtIn || {}).filter((key) => !has(bank, key));

  /** Adds those entries (never touches one that is there). Returns how many were added. */
  function addBuiltIn(bank, builtIn) {
    const keys = missingBuiltIn(bank, builtIn);
    for (const key of keys) bank[key] = builtIn[key];
    return keys.length;
  }

  // ── names, from the Home Survey tree ──
  /**
   * id -> {id, kind: 'group' | 'screen', title, path, order}, in the order the app lists them. `path` is where the
   * node sits (section and groups above it, not the node itself).
   */
  function nodeIndex(tree) {
    const byId = new Map();
    let order = 0;
    for (const section of (tree && tree.sections) || []) {
      const nodes = section.nodes || [];
      const ids = new Set(nodes.map((n) => n.id));
      const children = new Map();
      for (const n of nodes) {
        const parent = n.parentId && ids.has(n.parentId) ? n.parentId : null;
        if (!children.has(parent)) children.set(parent, []);
        children.get(parent).push(n);
      }
      const walk = (parent, trail) => {
        for (const n of children.get(parent) || []) {
          if (byId.has(n.id)) continue;
          byId.set(n.id, {
            id: n.id, kind: n.type === 'group' ? 'group' : 'screen', title: String(n.title || n.id),
            path: [section.title, ...trail].join(' > '), order: order++,
          });
          walk(n.id, [...trail, String(n.title || n.id)]);
        }
      };
      walk(null, []);
    }
    return byId;
  }

  /** What to call an id: its title in the tree, else the id itself. */
  function nameOf(index, id) {
    const node = index && index.get(id);
    return node ? { known: true, id, kind: node.kind, title: node.title, path: node.path }
      : { known: false, id, kind: '', title: id, path: '' };
  }

  /** The ids in tree order (the ones the tree does not know last, by id). */
  function orderIds(ids, index) {
    const rank = (id) => (index && index.has(id) ? index.get(id).order : Infinity);
    return ids.slice().sort((a, b) => {
      const ra = rank(a);
      const rb = rank(b);
      if (ra !== rb) return ra < rb ? -1 : 1;
      return a < b ? -1 : a > b ? 1 : 0;
    });
  }

  const wordsOf = (query) => String(query || '').toLowerCase().split(/\s+/).filter(Boolean);

  /** Every word of the search is found in the name, where it sits, its id or any of its reminders. */
  function matchesQuery(query, id, info, texts) {
    const hay = [id, info.title, info.path, ...(texts || [])].join('\n').toLowerCase();
    return wordsOf(query).every((w) => hay.includes(w));
  }

  /** Screens and groups of the tree for the "add" picker: by name, path or id; with no search, the groups. */
  function searchNodes(index, query, limit = 60) {
    const words = wordsOf(query);
    const all = [...index.values()];
    const found = words.length
      ? all.filter((n) => { const hay = (n.title + '\n' + n.path + '\n' + n.id).toLowerCase(); return words.every((w) => hay.includes(w)); })
      : all.filter((n) => n.kind === 'group');
    return { items: found.slice(0, limit), total: found.length };
  }

  return {
    API_TYPE, MAX_BYTES, LEVELS, levelOf, splitKey, keyOf, cleanLine, splitLines, joinLines, stateOf, moveLine,
    parseBank, clone, entriesOf, idsOf, textsOf, applyEdit, switchOff, removeEntry, changesOf,
    validate, warningsOf, buildUpload, publishedChanged, missingBuiltIn, addBuiltIn,
    nodeIndex, nameOf, orderIds, matchesQuery, searchNodes,
  };
});
