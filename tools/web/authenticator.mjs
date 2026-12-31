// The whole way with a virtual device: the example server gives the HTML5 build to a headless Edge that has a made-up security chip,
// and the demo makes a passkey and signs in, in the browser's own way. Nobody is asked and nothing is kept.
//   node tools/web/authenticator.mjs <folder of the HTML5 build> <out folder> [folder with server.mjs and its packages]
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const [web, out, where = new URL('../../server', import.meta.url).pathname.replace(/^\/(\w:)/, '$1')] = process.argv.slice(2);
fs.mkdirSync(out, { recursive: true });
const { createServer, settings } = await import(pathToFileURL(path.join(where, 'server.mjs')));
const data = path.join(out, 'accounts.json');
fs.rmSync(data, { force: true });
const cfg = settings({ WEB: web, DATA: data, PORT: '8787' });
const server = createServer(cfg).listen(cfg.port, cfg.host);
const port = 9340 + Math.floor(Math.random() * 50), profile = path.resolve(out, 'profile_' + Date.now());
const edge = spawn('C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', ['--headless=new', `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`,
    '--no-first-run', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--mute-audio', '--window-size=1280,720', 'about:blank'], { stdio: 'ignore' });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const lines = [];
let target;
const end = (code, text) => {
    console.log(text);
    fs.writeFileSync(path.join(out, 'console.txt'), lines.join('\n') + '\n');
    edge.kill();
    server.close();
    process.exit(code);
};
setTimeout(() => end(1, 'FAIL: too slow'), 240000);
for (let i = 0; i < 100 && !target; i++) {
    await sleep(200);
    try { target = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((t) => t.type === 'page'); } catch { }
}
const ws = new WebSocket(target.webSocketDebuggerUrl), open = new Map();
await new Promise((r) => ws.addEventListener('open', r));
let id = 0;
ws.addEventListener('message', (m) => {
    const d = JSON.parse(m.data);
    if (d.id) { open.get(d.id)?.(d); open.delete(d.id); }
    if (d.method === 'Runtime.consoleAPICalled') lines.push(d.params.args.map((a) => a.value ?? a.description ?? '').join(' ').trim());
    if (d.method === 'Runtime.exceptionThrown') lines.push('EXCEPTION ' + (d.params.exceptionDetails.exception?.description || d.params.exceptionDetails.text));
});
const send = (method, params = {}) => new Promise((ok, no) => { open.set(++id, (d) => d.error ? no(new Error(method + ': ' + d.error.message)) : ok(d.result)); ws.send(JSON.stringify({ id, method, params })); });
const click = async (x, y) => {
    for (const type of ['mouseMoved', 'mousePressed', 'mouseReleased']) { await send('Input.dispatchMouseEvent', { type, x, y, button: 'left', clickCount: 1 }); await sleep(300); }
    await sleep(1200);      // the game has to draw a picture before the next click
};
const shot = async (name) => fs.writeFileSync(path.join(out, name + '.png'), Buffer.from((await send('Page.captureScreenshot', { format: 'png' })).data, 'base64'));
let from = 0;
const wait = async (text, seconds = 60) => {
    for (let i = 0; i < seconds * 5; i++) {
        const k = lines.findIndex((l, n) => n >= from && l.includes(text));
        if (k >= 0) { from = k + 1; return lines[k]; }
        await sleep(200);
    }
    await shot('failed');
    end(1, `FAIL: waited for "${text}"\n` + lines.slice(-12).join('\n'));
};

await send('Runtime.enable'); await send('Page.enable'); await send('WebAuthn.enable');
await send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });
const { authenticatorId } = await send('WebAuthn.addVirtualAuthenticator', { options: { protocol: 'ctap2', transport: 'internal', hasResidentKey: true, hasUserVerification: true, isUserVerified: true, automaticPresenceSimulation: true } });
await send('Page.navigate', { url: 'http://localhost:8787/index.html?page=1' });
await wait('The example server is there');
await shot('1_page');
// places of the buttons at 1280x720: Make a passkey, Sign in, Cancel, Pretend device
const B = JSON.parse(process.env.BUTTONS || '[[190,145],[190,198],[190,252],[190,305]]');
await click(...B[3]);                                   // the pretend device off: now the browser is asked
await click(...B[0]);
await wait('Hello, ');
await shot('2_made');
const keys = (await send('WebAuthn.getCredentials', { authenticatorId })).credentials;
if (keys.length !== 1 || keys[0].rpId !== 'localhost') end(1, 'FAIL: the browser keeps ' + JSON.stringify(keys.map((k) => k.rpId)));
await click(...B[1]);
const hello = await wait('Hello, ');
await shot('3_in');
// the person says no
await send('WebAuthn.setUserVerified', { authenticatorId, isUserVerified: false });
await click(...B[1]);
const no = await wait('cancelled: ', 90);
await send('WebAuthn.setUserVerified', { authenticatorId, isUserVerified: true });
// no passkey here
await send('WebAuthn.clearCredentials', { authenticatorId });
await click(...B[1]);
await wait(': ', 90);
await shot('4_none');
if (lines.some((l) => l.startsWith('EXCEPTION'))) end(1, 'FAIL: an exception in the page');
end(0, `PASS: a passkey made by the browser, checked by the server, and signed in with. ${hello.replace(/^.*demo: /, '')} | ${no.replace(/^.*demo: +/, '')}`);
