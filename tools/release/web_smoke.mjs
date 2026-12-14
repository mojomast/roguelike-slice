#!/usr/bin/env node
// Smoke test for the Web export: serves build/web (no COOP/COEP headers, like GitHub Pages),
// loads it in headless Chrome over the DevTools protocol, walks intro -> title -> gameplay,
// saves screenshots and fails on any script error, exception or failed script load.
//
//   node tools/release/web_smoke.mjs [--dir build/web] [--out build/web-smoke] [--port 8765]
//
// Needs Node 22+ (global WebSocket/fetch) and Chrome or Chromium (CHROME=/path to override).
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';

const arg = (name, dflt) => { const i = process.argv.indexOf('--' + name); return i > 0 ? process.argv[i + 1] : dflt; };
const dir = path.resolve(arg('dir', 'build/web'));
const outDir = path.resolve(arg('out', 'build/web-smoke'));
const port = Number(arg('port', '8765'));
const debugPort = port + 1;
fs.mkdirSync(outDir, { recursive: true });

const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
const server = http.createServer((req, res) => {
  let p = decodeURIComponent(req.url.split('?')[0]);
  if (p === '/') p = '/index.html';
  const file = path.join(dir, p);
  if (!file.startsWith(dir) || !fs.existsSync(file)) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'content-type': MIME[path.extname(file)] || 'application/octet-stream', 'content-length': fs.statSync(file).size });
  fs.createReadStream(file).pipe(res);
});
await new Promise((r) => server.listen(port, '127.0.0.1', r));

const profile = fs.mkdtempSync('/tmp/spp2-chrome-');
const chrome = spawn(process.env.CHROME || 'google-chrome', [
  '--headless=new', '--no-sandbox', '--disable-dev-shm-usage', '--remote-debugging-port=' + debugPort,
  '--user-data-dir=' + profile, '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist',
  '--window-size=1280,720', '--autoplay-policy=no-user-gesture-required', 'about:blank',
], { stdio: 'ignore' });

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let targets = [];
for (let i = 0; i < 75 && !targets.some((t) => t.type === 'page'); i++) {
  try { targets = await (await fetch('http://127.0.0.1:' + debugPort + '/json')).json(); } catch { await sleep(200); }
}
const page = targets.find((t) => t.type === 'page');
if (!page) { console.error('Chrome did not start'); chrome.kill(); process.exit(2); }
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
  code: key === ' ' ? 'Space' : key.startsWith('Arrow') || key === 'Enter' ? key : 'Key' + key.toUpperCase(),
  windowsVirtualKeyCode: CODES[key] || key.toUpperCase().charCodeAt(0),
});
const tap = async (key) => { await keyEvent('keyDown', key); await sleep(80); await keyEvent('keyUp', key); };
const hold = async (key, ms) => { await keyEvent('keyDown', key); await sleep(ms); await keyEvent('keyUp', key); };

await send('Page.navigate', { url: 'http://127.0.0.1:' + port + '/index.html' });
await sleep(14000);               // download + engine start + intro cinematic
await shot('1-intro');
await tap('Enter'); await sleep(3000);
await shot('2-title');
await tap('Enter'); await sleep(6000);   // START RUN
await keyEvent('keyDown', 'z');          // hold fire
for (let i = 0; i < 4; i++) {
  await hold('ArrowRight', 1500); await hold('ArrowDown', 1000); await hold('ArrowLeft', 1500); await hold('ArrowUp', 1000);
  if (i === 1) await shot('3-gameplay');
}
await shot('4-gameplay-later');
const canvas = (await send('Runtime.evaluate', { expression: "(() => { const c = document.querySelector('canvas'); return c ? c.width + 'x' + c.height : 'no canvas'; })()", returnByValue: true })).result?.result?.value;
const isolated = (await send('Runtime.evaluate', { expression: 'String(self.crossOriginIsolated)', returnByValue: true })).result?.result?.value;
fs.writeFileSync(path.join(outDir, 'console.log'), logs.join('\n') + '\n');

// MSAA and similar renderer notes are expected on Compatibility; anything that breaks scripts is not.
const FATAL = /SCRIPT ERROR|EXCEPTION|Failed to load script|Parse Error|Compile Error|ERROR: .*(?:load|instantiate)|log\.error: .*(?:\.js|\.wasm|\.pck)/;
const fatal = logs.filter((l) => FATAL.test(l));
console.log('canvas', canvas, '| crossOriginIsolated', isolated, '| console lines', logs.length, '| fatal', fatal.length);
fatal.slice(0, 10).forEach((l) => console.log('  ' + l));
chrome.kill(); server.close();
process.exit(canvas === 'no canvas' || fatal.length ? 1 : 0);
