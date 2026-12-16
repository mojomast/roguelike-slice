#!/usr/bin/env node
// Smoke test for the Web export. Serves the export directory under /play/
// (the GitHub Pages path) with no COOP/COEP headers, loads it in headless
// Chrome over the DevTools protocol, walks intro -> title -> gameplay, saves
// screenshots, and fails on any script error, exception or failed script load.
//
//   node tools/release/web_smoke.mjs [--dir build/web] [--base /play/] [--out build/web-smoke] [--port 8765]
//
// Needs Node 22+ (global WebSocket/fetch) and Chrome or Chromium.
// CHROME=/path overrides the binary search.
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';

const arg = (name, dflt) => { const i = process.argv.indexOf('--' + name); return i > 0 ? process.argv[i + 1] : dflt; };
const dir = path.resolve(arg('dir', 'build/web'));
const outDir = path.resolve(arg('out', 'build/web-smoke'));
const port = Number(arg('port', '8765'));
const base = normalizeBase(arg('base', '/play/'));
fs.mkdirSync(outDir, { recursive: true });

function normalizeBase(value) {
  let text = value || '/';
  if (!text.startsWith('/')) text = '/' + text;
  if (!text.endsWith('/')) text += '/';
  return text;
}

const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
const server = http.createServer((req, res) => {
  let urlPath = decodeURIComponent(req.url.split('?')[0]);
  if (urlPath.length > 1 && urlPath.endsWith('/')) urlPath = urlPath.slice(0, -1) + '/';
  const atRoot = urlPath === base || urlPath === base.slice(0, -1) || urlPath === base + 'index.html';
  if (!atRoot && !urlPath.startsWith(base)) { res.writeHead(404); res.end(); return; }
  const rel = atRoot ? 'index.html' : urlPath.slice(base.length);
  const file = path.normalize(path.join(dir, rel));
  const inside = file === dir || file.startsWith(dir + path.sep);
  if (!inside || !fs.existsSync(file) || !fs.statSync(file).isFile()) {
    res.writeHead(404); res.end(); return;
  }
  res.writeHead(200, { 'content-type': MIME[path.extname(file)] || 'application/octet-stream', 'content-length': fs.statSync(file).size });
  fs.createReadStream(file).pipe(res);
});
await new Promise((r) => server.listen(port, '127.0.0.1', r));

function resolveChrome() {
  if (process.env.CHROME && fs.existsSync(process.env.CHROME)) return process.env.CHROME;
  const names = ['google-chrome-stable', 'google-chrome', 'chromium-browser', 'chromium', 'chrome'];
  const dirs = ['/usr/bin', '/usr/local/bin', '/opt/google/chrome'];
  const fromPath = (process.env.PATH || '').split(path.delimiter).filter(Boolean);
  for (const folder of [...dirs, ...fromPath]) {
    for (const name of names) {
      const candidate = path.join(folder, name);
      if (fs.existsSync(candidate)) return candidate;
    }
  }
  return '';
}

const chromeBin = resolveChrome();
if (!chromeBin) {
  console.error('Chrome did not start: no binary. Set CHROME to the runner install, looked in /usr/bin, /usr/local/bin and /opt/google/chrome.');
  server.close();
  process.exit(2);
}
console.log('chrome binary', chromeBin);

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const STARTUP_MS = 40000;

function chromeArgs(debugPort, profile) {
  return [
    '--headless=new',
    '--no-sandbox',
    '--disable-gpu',
    '--disable-dev-shm-usage',
    '--remote-debugging-port=' + debugPort,
    '--user-data-dir=' + profile,
    '--use-angle=swiftshader',
    '--enable-unsafe-swiftshader',
    '--ignore-gpu-blocklist',
    '--window-size=1280,720',
    '--autoplay-policy=no-user-gesture-required',
    'about:blank',
  ];
}

async function launchChrome(attempt) {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'spp2-chrome-'));
  const debugPort = port + attempt;
  const logPath = path.join(outDir, 'chrome-' + attempt + '.log');
  const stderr = fs.createWriteStream(logPath);
  const child = spawn(chromeBin, chromeArgs(debugPort, profile), { stdio: ['ignore', 'ignore', 'pipe'] });
  child.stderr.pipe(stderr);
  child.on('error', (err) => console.error('chrome spawn error', err.message));
  const deadline = Date.now() + STARTUP_MS;
  while (Date.now() < deadline) {
    if (child.exitCode !== null) break;
    try {
      const targets = await (await fetch('http://127.0.0.1:' + debugPort + '/json')).json();
      const page = targets.find((t) => t.type === 'page');
      if (page) return { child, page, profile, debugPort };
    } catch { /* debug port not up yet */ }
    await sleep(500);
  }
  const tail = fs.existsSync(logPath) ? fs.readFileSync(logPath, 'utf8').slice(-2000) : '';
  console.error('chrome attempt', attempt, 'gave no page within', STARTUP_MS / 1000, 's', 'exit', child.exitCode);
  if (tail) console.error(tail);
  child.kill('SIGKILL');
  return null;
}

let launched = await launchChrome(1);
if (!launched) {
  console.error('retrying chrome once');
  await sleep(1000);
  launched = await launchChrome(2);
}
if (!launched) {
  console.error('Chrome did not start');
  server.close();
  process.exit(2);
}
const chrome = launched.child;
const page = launched.page;

const ws = new WebSocket(page.webSocketDebuggerUrl);
await new Promise((r) => { ws.onopen = r; });

let nextId = 0;
const pending = new Map();
const logs = [];
ws.onmessage = (m) => {
  const d = JSON.parse(m.data);
  if (d.id && pending.has(d.id)) { pending.get(d.id)(d); pending.delete(d.id); }
  else if (d.method === 'Runtime.consoleAPICalled') logs.push(d.params.type + ': ' + d.params.args.map((a) => a.value ?? a.description ?? '').join(' '));
  else if (d.method === 'Runtime.exceptionThrown') logs.push('EXCEPTION: ' + (d.params.exceptionDetails.exception?.description || d.params.exceptionDetails.text));
  else if (d.method === 'Log.entryAdded') logs.push('log.' + d.params.entry.level + ': ' + d.params.entry.text + ' ' + (d.params.entry.url || ''));
};
const send = (method, params = {}) => new Promise((r) => { const id = ++nextId; pending.set(id, r); ws.send(JSON.stringify({ id, method, params })); });
await send('Runtime.enable'); await send('Log.enable'); await send('Page.enable');
await send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });

const t0 = Date.now();
const shot = async (name) => {
  const r = await send('Page.captureScreenshot', { format: 'png' });
  fs.writeFileSync(path.join(outDir, name + '.png'), Buffer.from(r.result.data, 'base64'));
  console.log('screenshot', name, ((Date.now() - t0) / 1000).toFixed(1) + 's');
};
const CODES = { Enter: 13, ' ': 32, ArrowUp: 38, ArrowDown: 40, ArrowLeft: 37, ArrowRight: 39 };
const keyEvent = (type, key) => send('Input.dispatchKeyEvent', {
  type, key,
  code: key === ' ' ? 'Space' : /^[0-9]$/.test(key) ? 'Digit' + key : key.startsWith('Arrow') || key === 'Enter' ? key : 'Key' + key.toUpperCase(),
  windowsVirtualKeyCode: CODES[key] || key.toUpperCase().charCodeAt(0),
});
const tap = async (key) => { await keyEvent('keyDown', key); await sleep(80); await keyEvent('keyUp', key); };
const hold = async (key, ms) => { await keyEvent('keyDown', key); await sleep(ms); await keyEvent('keyUp', key); };

const pageUrl = 'http://127.0.0.1:' + port + base;
console.log('loading', pageUrl);
await send('Page.navigate', { url: pageUrl });
await sleep(14000);               // download + engine start + intro cinematic
await shot('1-intro');
await tap('Enter'); await sleep(3000);
await shot('2-title');
await tap('Enter'); await sleep(6000);   // START RUN
await tap('1'); await tap('Enter'); await sleep(3000); // select opening gun, then equip
await keyEvent('keyDown', 'z');          // hold fire
for (let i = 0; i < 4; i++) {
  // Slow software-rendered startup may still be reaching the opening offer.
  await tap('1'); await tap('Enter');
  await hold('ArrowRight', 1500); await hold('ArrowDown', 1000); await hold('ArrowLeft', 1500); await hold('ArrowUp', 1000);
  if (i === 1) await shot('3-gameplay');
}
await shot('4-gameplay-later');
const canvas = (await send('Runtime.evaluate', { expression: "(() => { const c = document.querySelector('canvas'); return c ? c.width + 'x' + c.height : 'no canvas'; })()", returnByValue: true })).result?.result?.value;
const locationHref = (await send('Runtime.evaluate', { expression: 'location.pathname', returnByValue: true })).result?.result?.value;
const isolated = (await send('Runtime.evaluate', { expression: 'String(self.crossOriginIsolated)', returnByValue: true })).result?.result?.value;
fs.writeFileSync(path.join(outDir, 'console.log'), logs.join('\n') + '\n');

// MSAA and similar renderer notes are expected on Compatibility; anything that breaks scripts is not.
const FATAL = /SCRIPT ERROR|EXCEPTION|Failed to load script|Parse Error|Compile Error|ERROR: .*(?:load|instantiate)|log\.error: .*(?:\.js|\.wasm|\.pck)/;
const fatal = logs.filter((l) => FATAL.test(l));
const onPlayPath = typeof locationHref === 'string' && (locationHref === base.slice(0, -1) || locationHref.startsWith(base));
console.log('canvas', canvas, '| path', locationHref, '| crossOriginIsolated', isolated, '| console lines', logs.length, '| fatal', fatal.length);
fatal.slice(0, 10).forEach((l) => console.log('  ' + l));
chrome.kill(); server.close();
process.exit(canvas === 'no canvas' || !onPlayPath || fatal.length ? 1 : 0);
