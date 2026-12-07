// Booking "remove from list" against the real local backend and database (5 Dec 2026):
// only completed / cancelled bookings can be removed, the row stays, the list hides them only when it asks to.
const { execSync } = require('child_process');
const API = 'http://localhost:3099/api/v1';
const PASSWORD = 'E2e!portal1234X';
let failures = 0;
const check = (name, ok, extra = '') => {
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${extra ? '  ' + extra : ''}`);
  if (!ok) failures++;
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const call = async (method, p, token, body) => {
  await sleep(650); // under the server's 100 requests a minute
  const res = await fetch(`${API}/${p}`, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  let data = {};
  try { data = await res.json(); } catch {}
  return { status: res.status, data };
};
const login = async (email) => {
  await sleep(13000); // 5 sign-ins a minute
  const r = await call('POST', 'auth/login', null, { email, password: PASSWORD });
  if (r.status !== 200 && r.status !== 201) throw new Error(`login ${email} -> ${r.status}`);
  return r.data.accessToken;
};
const psql = (q) => execSync(`docker exec ss_e2e_pg psql -U ss -d ss_e2e -Atc "${q}"`).toString().trim();
const day = (() => { let n = 500 + Math.floor(Math.random() * 400); return () => { n += 1; const d = new Date(); d.setDate(d.getDate() + n); return d.toISOString().slice(0, 10); }; })();

(async () => {
  const fieldId = psql("select id from users where email='e2e.field@example.com'");
  const admin = await login('e2e.admin@example.com');
  const field = await login('e2e.field@example.com');
  const other = await login('desk.phone@example.com');

  const make = async (ref) => {
    const r = await call('POST', 'scheduling/bookings', admin, {
      surveyorId: fieldId, date: day(), startTime: '09:00', endTime: '10:00', surveyType: 'home_survey', jobRef: ref,
      clientName: 'Archive Test', propertyAddress: '1 Test Road, Leeds, LS1 4AB', addressLine: '1 Test Road', city: 'Leeds', postcode: 'LS1 4AB',
    });
    if (r.status !== 201) throw new Error(`create ${ref} -> ${r.status} ${JSON.stringify(r.data)}`);
    return r.data.id;
  };
  const status = (id, token, s) => call('PATCH', `scheduling/bookings/${id}/status`, token, { status: s });
  const mine = async (qs = '') => (await call('GET', `scheduling/bookings/my?limit=100${qs}`, field)).data.data.map((b) => b.jobRef);

  const A = await make('AR-pending');
  const B = await make('AR-completed');
  const C = await make('AR-cancelled');
  const D = await make('AR-confirmed');
  const E = await make('AR-admin-completed');
  for (const id of [B, D, E]) await status(id, admin, 'CONFIRMED');
  check('B completed by its surveyor', (await status(B, field, 'COMPLETED')).status === 200);
  check('E completed', (await status(E, admin, 'COMPLETED')).status === 200);
  check('C cancelled', (await status(C, admin, 'CANCELLED')).status === 200);

  const names = ['AR-pending', 'AR-completed', 'AR-cancelled', 'AR-confirmed', 'AR-admin-completed'];
  const has = (list) => names.filter((n) => list.includes(n));

  // before any removal everything shows, with and without the flag
  check('before: list with the flag shows all five', has(await mine('&excludeArchived=true')).length === 5);

  // the server refuses a live booking
  const aTry = await call('POST', `scheduling/bookings/${A}/archive`, field);
  check('pending booking: refused (400), cancel it first', aTry.status === 400, `${aTry.status} ${JSON.stringify(aTry.data.message)}`);
  const dTry = await call('POST', `scheduling/bookings/${D}/archive`, field);
  check('confirmed booking: refused (400)', dTry.status === 400, String(dTry.status));

  // who may remove
  check('no token: 401', (await call('POST', `scheduling/bookings/${B}/archive`, null)).status === 401);
  check("another surveyor cannot remove someone else's booking (403)", (await call('POST', `scheduling/bookings/${B}/archive`, other)).status === 403);
  check('unknown id: 404', (await call('POST', 'scheduling/bookings/00000000-0000-4000-8000-000000000000/archive', field)).status === 404);
  check('not a uuid: 400', (await call('POST', 'scheduling/bookings/nope/archive', field)).status === 400);

  // removal
  const rb = await call('POST', `scheduling/bookings/${B}/archive`, field);
  check('surveyor removes their completed booking (200)', rb.status === 200 && rb.data.status === 'COMPLETED', `${rb.status} status=${rb.data.status}`);
  const rc = await call('POST', `scheduling/bookings/${C}/archive`, field);
  check('surveyor removes their cancelled booking (200)', rc.status === 200 && rc.data.status === 'CANCELLED', `${rc.status} status=${rc.data.status}`);
  const re = await call('POST', `scheduling/bookings/${E}/archive`, admin);
  check('admin removes a completed booking of someone else (200)', re.status === 200, String(re.status));

  // the list
  const withFlag = has(await mine('&excludeArchived=true'));
  check('list with the flag: only the live ones are left', withFlag.sort().join() === ['AR-confirmed', 'AR-pending'].join(), withFlag.join());
  const without = has(await mine());
  check('list without the flag (counts, old apps, web): all five still there', without.length === 5, without.join());
  const doneFlag = has(await mine('&excludeArchived=true&status=COMPLETED'));
  check('Completed filter with the flag: empty', doneFlag.length === 0, doneFlag.join());
  const doneNoFlag = has(await mine('&status=COMPLETED'));
  check('Completed filter without the flag: both completed ones', doneNoFlag.length === 2, doneNoFlag.join());
  check('excludeArchived=false behaves like no flag', has(await mine('&excludeArchived=false')).length === 5);
  check('excludeArchived=garbage: 400', (await call('GET', 'scheduling/bookings/my?excludeArchived=garbage', field)).status === 400);
  const all = (await call('GET', 'scheduling/bookings?limit=100&excludeArchived=true', admin)).data.data.map((b) => b.jobRef);
  check('admin list with the flag hides them too', !all.includes('AR-completed') && all.includes('AR-pending'));

  // the booking is kept
  check('detail of a removed booking still opens', (await call('GET', `scheduling/bookings/${B}`, field)).data.jobRef === 'AR-completed');
  const row = psql(`select status, archived_at is not null from bookings where id='${B}'`);
  check('database: row kept, status COMPLETED, archived_at set', row === 'COMPLETED|t', row);
  const first = psql(`select archived_at from bookings where id='${B}'`);
  await sleep(1500);
  check('removing twice is fine (200)', (await call('POST', `scheduling/bookings/${B}/archive`, field)).status === 200);
  check('removing twice keeps the first time', psql(`select archived_at from bookings where id='${B}'`) === first);
  check('a live booking has no archived_at', psql(`select archived_at is null from bookings where id='${A}'`) === 't');

  // the removed booking is still terminal
  check('a completed booking still cannot be cancelled (400)', (await status(B, admin, 'CANCELLED')).status === 400);

  console.log(failures === 0 ? '\nALL PASS' : `\n${failures} FAILED`);
  process.exit(failures === 0 ? 0 : 1);
})().catch((e) => { console.error('ERROR', e.message); process.exit(2); });
