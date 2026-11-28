/**
 * Phrase-bank logic shared by the browser portal and the Node tests.
 *
 * A bank is either a flat {key: text} map (Home Survey / inspection) or
 * {meta, templates: {id: {screenId, text, ...}}} (valuation). Every edit is
 * token-preserving: the set of {TOKEN} placeholders must not change unless the
 * editor explicitly overrides, because the report engine substitutes them.
 */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.BankLogic = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const TOKEN_RE = /\{[A-Z0-9_]+\}/g;
  const tokens = (s) => String(s).match(TOKEN_RE) || [];
  const tokenSet = (s) => [...new Set(tokens(s))].sort();

  const isTemplatesBank = (raw) =>
    !!raw && typeof raw.templates === 'object' && raw.templates !== null && !Array.isArray(raw.templates);

  const textOfTemplate = (t) => (typeof t === 'string' ? t : String((t && t.text) || ''));

  /** A sentence whose text is empty or only spaces is not printed in the report ("hidden"). */
  const isBlank = (s) => String(s == null ? '' : s).trim() === '';

  const allowedOf = (t) => (t && Array.isArray(t.allowedTokens) ? t.allowedTokens.map(String).sort() : []);

  /** The placeholders an entry must keep: those in its text, or (while it is hidden) the ones it was made with. */
  const lockedTokens = (value, t) => (isBlank(value) ? allowedOf(t) : tokenSet(value));

  /** Editable entries of a bank, whatever its shape. */
  function entriesOf(raw) {
    if (isTemplatesBank(raw)) {
      return Object.entries(raw.templates).map(([key, t]) => {
        const value = textOfTemplate(t);
        return {
          key, value, tokens: lockedTokens(value, t), screenId: (t && t.screenId) || undefined,
          retired: !!(t && typeof t === 'object' && t.retired === true),
        };
      });
    }
    return Object.entries(raw || {}).map(([key, value]) => ({ key, value, tokens: tokenSet(value), retired: false }));
  }

  /** What the portal lists: old whole-sentence entries kept only for older phones (retired) stay out of sight. */
  const visibleEntries = (raw) => entriesOf(raw).filter((e) => !e.retired);

  /** The bank the app shipped with fills the keys a published valuation bank lacks (a published key is never touched). */
  function fillMissing(published, baseline) {
    if (!isTemplatesBank(published) || !isTemplatesBank(baseline)) return { raw: published, added: 0 };
    const templates = { ...published.templates };
    let added = 0;
    for (const [k, v] of Object.entries(baseline.templates)) {
      if (!(k in templates)) { templates[k] = v; added++; }
    }
    return { raw: { ...published, templates }, added };
  }

  function currentText(raw, key) {
    if (isTemplatesBank(raw)) return key in raw.templates ? textOfTemplate(raw.templates[key]) : undefined;
    return raw && key in raw ? raw[key] : undefined;
  }

  /** Writes the new text in place (a valuation template keeps its screenId and other fields). */
  function setText(raw, key, value) {
    if (isTemplatesBank(raw)) {
      const t = raw.templates[key];
      raw.templates[key] = typeof t === 'object' && t !== null ? { ...t, text: value } : value;
    } else {
      raw[key] = value;
    }
  }

  /** Token-preserving edit of one entry. Returns {status, body}; mutates `raw` only on success. */
  function applyEdit(raw, key, value, force = false) {
    if (!key) return { status: 400, body: { error: 'Missing key' } };
    const old = currentText(raw, key);
    if (old === undefined) return { status: 404, body: { error: 'Key not found: ' + key } };
    const holder = isTemplatesBank(raw) ? raw.templates[key] : undefined;
    // Hiding a sentence (empty text) is always allowed: the report prints nothing for it and the placeholders stay on record.
    if (isBlank(value)) {
      setText(raw, key, '');
      return { status: 200, body: { ok: true, key, tokens: lockedTokens(old, holder), hidden: true } };
    }
    const before = lockedTokens(old, holder);
    const after = tokenSet(value);
    const removed = before.filter((t) => !after.includes(t));
    const added = after.filter((t) => !before.includes(t));
    if (!force && (removed.length || added.length)) {
      return {
        status: 409,
        body: {
          error: 'placeholder_mismatch', removed, added,
          message:
            'This edit changes the {TOKEN} placeholders. Removing or adding a ' +
            'token can break the report. Fix the tokens, or re-save with ' +
            'Override if you are certain.',
        },
      };
    }
    setText(raw, key, value);
    return { status: 200, body: { ok: true, key, tokens: after } };
  }

  /** Number of editable phrases (what the server's shrink guard counts). */
  const entryCount = (raw) => (isTemplatesBank(raw) ? Object.keys(raw.templates).length : Object.keys(raw || {}).length);

  /** Bank type names used by the server API. */
  const API_TYPE = { inspection: 'inspection_phrases', valuation: 'valuation_phrases' };

  return {
    tokenSet, isTemplatesBank, textOfTemplate, entriesOf, visibleEntries, fillMissing, isBlank, currentText, setText, applyEdit,
    entryCount, API_TYPE,
  };
});
