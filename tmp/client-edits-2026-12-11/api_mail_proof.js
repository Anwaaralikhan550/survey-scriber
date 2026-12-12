// Real backend (local test server) proof for the client file of 11 Dec 2026, e-mail part:
// the Word report is stored next to the PDF; the report e-mail carries the PDF, the Word file or both; the answer is honest.
// A small SMTP sink on 127.0.0.1:2525 stands in for the mail server and keeps what it receives.
// Run: NODE_PATH=E:/school/node_modules node tmp/client-edits-2026-12-11/api_mail_proof.js
const fs = require('fs');
const net = require('net');
const L = require('E:/survey-scriber/tmp/client-edits-2026-11-04/deep/lib');
const { check, section, sleep, apiLogin, psql } = L;

const API = 'http://localhost:3099/api/v1';
const OUT = 'E:/survey-scriber/tmp/client-edits-2026-12-11/mail/';
fs.mkdirSync(OUT, { recursive: true });
const state = JSON.parse(fs.readFileSync('E:/survey-scriber/tmp/client-edits-2026-12-11/state.json', 'utf8'));
const received = [];

function startSink() {
  const server = net.createServer((sock) => {
    let data = '';
    let inData = false;
    let authStep = 0;
    const send = (line) => sock.write(line + '\r\n');
    send('220 sink ESMTP');
    let buf = '';
    sock.on('data', (chunk) => {
      buf += chunk.toString('latin1');
      let i;
      while ((i = buf.indexOf('\r\n')) >= 0) {
        const line = buf.slice(0, i);
        buf = buf.slice(i + 2);
        if (inData) {
          if (line === '.') { inData = false; received.push(data); data = ''; send('250 queued'); } else data += (line.startsWith('..') ? line.slice(1) : line) + '\n';
          continue;
        }
        const up = line.toUpperCase();
        if (authStep === 1) { authStep = 2; send('334 UGFzc3dvcmQ6'); continue; }
        if (authStep === 2) { authStep = 0; send('235 ok'); continue; }
        if (up.startsWith('EHLO') || up.startsWith('HELO')) { sock.write('250-sink\r\n250-AUTH PLAIN LOGIN\r\n250 8BITMIME\r\n'); continue; }
        if (up.startsWith('AUTH PLAIN')) { send('235 ok'); continue; }
        if (up.startsWith('AUTH LOGIN')) { authStep = 1; send('334 VXNlcm5hbWU6'); continue; }
        if (up.startsWith('MAIL FROM') || up.startsWith('RCPT TO')) { send('250 ok'); continue; }
        if (up === 'DATA') { inData = true; send('354 go'); continue; }
        if (up === 'QUIT') { send('221 bye'); sock.end(); continue; }
        send('250 ok');
      }
    });
    sock.on('error', () => {});
  });
  return new Promise((resolve) => server.listen(2525, '127.0.0.1', () => resolve(server)));
}

async function api(method, p, token, body, form) {
  const res = await fetch(`${API}/${p}`, {
    method,
    headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}), ...(body ? { 'Content-Type': 'application/json' } : {}) },
    body: form || (body ? JSON.stringify(body) : undefined),
  });
  let json = null;
  try { json = await res.json(); } catch { /* no body */ }
  return { status: res.status, json };
}

(async () => {
  const sink = await startSink();
  try {
    section('Setup: the survey of the test account is a completed one');
    const tok = (await apiLogin(state.EMAIL)).accessToken;
    psql(`update surveys set status='COMPLETED' where id='${state.I}'`);
    const pdf = Buffer.from('%PDF-1.4\n1 0 obj\n<<>>\nendobj\ntrailer\n<<>>\n%%EOF\n');
    const docx = fs.readFileSync('E:/survey-scriber/tmp/client-edits-2026-12-11/report/inspection.docx');
    const formOf = (name, type, buf) => { const f = new FormData(); f.append('file', new Blob([buf], { type }), name); return f; };

    section('Upload: the PDF as before, the Word file new, a wrong file refused');
    let r = await api('POST', `surveys/${state.I}/report-pdf`, tok, null, formOf('report.pdf', 'application/pdf', pdf));
    check('PDF upload 201', r.status === 201, JSON.stringify(r.json));
    r = await api('POST', `surveys/${state.I}/report-docx`, tok, null, formOf('report.docx', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', docx));
    check('Word upload 201', r.status === 201 && /reports\//.test((r.json || {}).storagePath || ''), JSON.stringify(r.json));
    r = await api('POST', `surveys/${state.I}/report-docx`, tok, null, formOf('report.docx', 'application/octet-stream', Buffer.from('not a word file')));
    check('a file that is not a .docx is refused (400)', r.status === 400, JSON.stringify(r.json));
    check('the survey holds both paths', psql(`select (report_pdf_path is not null and report_docx_path is not null) from surveys where id='${state.I}'`) === 't');

    section('Send: the e-mail carries what was asked');
    for (const [format, wantPdf, wantDocx] of [[undefined, true, false], ['docx', false, true], ['both', true, true]]) {
      received.length = 0;
      r = await api('POST', `surveys/${state.I}/send-report`, tok, { email: 'client@example.com', ...(format ? { format } : {}) });
      await sleep(900);
      const raw = received[0] || '';
      const hasPdf = /filename="?[^"\n]*\.pdf/i.test(raw);
      const hasDocx = /filename="?[^"\n]*\.docx/i.test(raw);
      check(`format ${format || '(none)'}: answered 200 with the files sent`, r.status === 200 && JSON.stringify((r.json || {}).sent) === JSON.stringify([...(wantPdf ? ['pdf'] : []), ...(wantDocx ? ['docx'] : [])]), JSON.stringify(r.json));
      check(`format ${format || '(none)'}: the mail the server received has ${wantPdf ? 'the PDF' : 'no PDF'} and ${wantDocx ? 'the Word file' : 'no Word file'}`, hasPdf === wantPdf && hasDocx === wantDocx, `pdf ${hasPdf} docx ${hasDocx} mails ${received.length}`);
      if (format === 'both') fs.writeFileSync(OUT + 'received_both.eml', raw);
    }

    section('Send: honest when the mail cannot go');
    sink.close();
    for (const s of []) s.destroy();
    await sleep(500);
    r = await api('POST', `surveys/${state.I}/send-report`, tok, { email: 'client@example.com', format: 'both' });
    check('no mail server: the answer is an error, not "sent"', r.status >= 400, JSON.stringify(r.json));
    psql(`update surveys set report_docx_path=null where id='${state.I}'`);
    r = await api('POST', `surveys/${state.I}/send-report`, tok, { email: 'client@example.com', format: 'docx' });
    check('Word asked but never stored: 400 with the reason', r.status === 400 && /Word/.test(JSON.stringify(r.json)), JSON.stringify(r.json));
  } catch (e) {
    check('ran to the end', false, String(e && e.stack || e).slice(0, 400));
  } finally {
    try { sink.close(); } catch { /* closed */ }
    L.finish();
    process.exit(0);
  }
})();
