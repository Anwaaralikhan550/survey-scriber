# Phrase Bank — SurveyScriber admin portal

A static web app for searching and safely editing the RICS L2 phrase bank (the sentence
templates the report is built from) on a proper screen instead of the phone. Saving publishes
the bank to the SurveyScriber server; every phone picks it up on its next start/resume.
No app update, no file editing, no Node process on the server.

## For the admin (client)

1. Open **http://portal.surveyscriber.com** (see "Link" below until DNS/TLS are done).
2. Click **Log in to publish** and sign in with your SurveyScriber **ADMIN** account.
   The password is never stored; the session ends when the tab closes.
3. Pick the bank (Home Survey or Valuation), search a key or sentence, edit, **Save & publish**.
   - The green status line shows the published version and time.
   - Yellow "Not published yet" means phones still use the bank built into the app;
     your first save publishes the complete bank (1,277 inspection phrases / 235 valuation sentences).

   **Valuation sentences (since 28 Nov 2026)** are bank-driven like the Home Survey ones: one sentence with the ticked
   options filled in (`{LIST}`, `{SUBJECT}` ...), keys `VB.<screen>.<SUB>`. The wording you save is what the report prints.
   - **Hide a sentence**: clear its text (or leave only spaces) and save. The list shows **Hidden in report**; the report prints
     nothing for it and leaves no gap. Its placeholders stay locked so it can be switched back on.
   - **Restore app wording** puts back the sentence built into the app.
   - Old whole-sentence entries from before the change are marked *retired*: they are kept for older phones and not listed.
   - Sentences the app adds in a later release appear in the list automatically and go live with your next save.
4. **Token lock**: every `{TOKEN}` is a parameter the report fills in. A save that removes or adds
   a token is blocked; tick **Override token lock** only for a deliberate structural change.

Without logging in the portal is read-only (it shows the published bank).

## Inspection reminders (page `reminders`, nav "Phrase banks")

The short reminders the app shows on the optional "Inspection considerations" card. They are the bank type
`completeness_prompts`: a flat map from a screen or group id to the reminders, one per line, published whole like the
phrase banks (`POST /admin/config/phrase-bank/upload`; a sub admin may publish too, as on the phrase pages).

1. Open **Inspection reminders**. The list shows every screen or group that has reminders, with its name from the Home
   Survey tree (the id when the tree does not know it). Search by name, place in the tree, id or reminder text.
2. Pick one. The **All levels**, **Level 2** and **Level 3** entries each have one editable line per reminder, with
   add, delete and up/down. **Switch off** leaves the entry empty; **Remove entry** deletes the key.
3. **Add reminders for another screen or group** picks from the survey tree, never a typed id.
4. Rules the page repeats at the top: the nearest entry up the groups wins; a level entry replaces the All levels
   entry (it does not add to it); an empty level entry switches that level off for that screen or group.
5. **Publish** lists what changed, then sends the whole bank and shows the new version. Entries you did not touch are
   sent exactly as loaded, unknown keys included. Leaving the page with unpublished changes asks first.

Starting point: the published bank; with none published, the set built into the app
(`assets/property_inspection/completeness_prompts.json`, copied to `dist/assets/banks/` by `deploy.sh`). Phones use
the published bank **instead of** the built-in set, not on top of it, so when the published bank lacks entries the
built-in set has, the page offers **Add the N built-in entries that are missing** (nothing is live until Publish).
The server refuses an empty bank, a value that is not text, more than 8 MB, and a bank with less than half of the live
entries; the page checks the same before enabling Publish. Logic and tests: `public/reminders-logic.js`, `test.js`.

## Link, DNS and HTTPS (one-time setup)

- The VPS already serves the portal: nginx vhost `portal.surveyscriber.com` ->
  `/var/www/surveyscriber-portal`, with `/api/` proxied to the backend on port 3000.
- **DNS (client, GoDaddy for surveyscriber.com):** add an A record `portal` -> `158.69.1.183`.
  Until then the link does not resolve; for a quick test add to your PC's hosts file:
  `158.69.1.183 portal.surveyscriber.com`.
- **HTTPS (server admin, root):** `certbot --nginx -d portal.surveyscriber.com`. Until TLS exists the
  login travels over plain HTTP; do not use the portal from public Wi-Fi before that.

## Deploy (developer)

```bash
bash tool/phrase_portal/deploy.sh          # test + build dist/ + upload (needs naija SSH key)
bash tool/phrase_portal/deploy.sh --build  # build only
```

The build copies `public/` plus the baseline banks from `assets/property_*/phrase_texts.json` to
`dist/assets/banks/` and uploads everything to the web root. `BUILD` holds the git commit.

## Local development

```bash
node tool/phrase_portal/server.js          # http://localhost:4599, /api/ proxied to the VPS backend
SS_API_ORIGIN=http://localhost:3000 node tool/phrase_portal/server.js   # against a local backend
node --test tool/phrase_portal/test.js     # no install, Node 18+
```

## How it works

- `public/app.js` — UI; `GET /api/v1/config/phrase-bank/:type` (public), `POST /api/v1/admin/config/phrase-bank/upload`
  (admin, whole bank), `POST /api/v1/auth/login|refresh|logout`. Access token refreshes automatically; a 401/403 is
  reported, never silent.
- `public/bank-logic.js` — bank shapes (flat map / `{meta, templates}`), token lock, in-place edit; shared with tests.
- Server side guards (backend): shape validation, idempotent publish (identical content = no new version),
  refuses a bank that lost more than half its phrases, 8 MB cap, audit log entry per publish.
