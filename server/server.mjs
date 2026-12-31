// A small server for GMPasskeys: accounts with a passkey instead of a password.
//
//   npm install
//   node server.mjs
//
// Settings are environment variables, all listed in README.md. It keeps the accounts in one JSON file, which is enough to learn from
// and for a small game; a bigger one wants a database. The checking itself is done by SimpleWebAuthn (MIT licence).
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { randomBytes } from 'node:crypto';
import { pathToFileURL } from 'node:url';
import { generateRegistrationOptions, verifyRegistrationResponse, generateAuthenticationOptions, verifyAuthenticationResponse } from '@simplewebauthn/server';

const list = (text) => (text || '').split(',').map((s) => s.trim()).filter(Boolean);
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png', '.webp': 'image/webp', '.ico': 'image/x-icon', '.css': 'text/css', '.ogg': 'audio/ogg', '.mp3': 'audio/mpeg' };

export function settings(env = process.env) {
    const site = env.SITE || 'localhost', port = Number(env.PORT || 8787);
    return {
        site,                                                    // the page the passkeys belong to: "example.com", without https://
        siteName: env.SITE_NAME || 'My game',                    // shown in the window of the system
        port,
        host: env.HOST || '127.0.0.1',                           // behind a web server with https; 0.0.0.0 to be reached from outside
        // who may use them. Web: the address of the page. Android: "android:apk-key-hash:..." (see README). Apple and Windows: https://<site>
        origins: list(env.ORIGINS).length ? list(env.ORIGINS) : [`https://${site}`, ...(site === 'localhost' ? [`http://localhost:${port}`] : [])],
        file: env.DATA ?? 'accounts.json',                       // "" keeps nothing after the end
        web: env.WEB || '',                                      // a folder with the web build of the game, to serve it too
        androidPackage: env.ANDROID_PACKAGE || '',               // com.company.game
        androidKeys: list(env.ANDROID_FINGERPRINTS),             // SHA-256 of the signing keys, as "AA:BB:..."
        appleApps: list(env.APPLE_APPS),                         // "TEAMID.com.company.game"
    };
}

export function createServer(cfg = settings(), clock = Date.now) {
    // accounts: { [name in small letters]: { name, user, keys: [{ id, publicKey, counter, transports }] } }
    let accounts = Object.create(null);
    if (cfg.file && fs.existsSync(cfg.file)) accounts = Object.assign(Object.create(null), JSON.parse(fs.readFileSync(cfg.file, 'utf8')));
    const tickets = new Map(), sessions = new Map();             // questions that wait for an answer, and people who are signed in
    const MINUTE = 60000;

    function keep() {
        if (!cfg.file) return;
        fs.writeFileSync(cfg.file + '.new', JSON.stringify(accounts, null, 1));
        fs.renameSync(cfg.file + '.new', cfg.file);              // never half a file
    }
    function sweep() {
        const now = clock();
        for (const m of [tickets, sessions]) for (const [k, v] of m) if (v.until < now) m.delete(k);
        while (tickets.size > 10000) tickets.delete(tickets.keys().next().value);
    }
    function ticket(what) {
        sweep();
        const id = randomBytes(18).toString('base64url');
        tickets.set(id, { ...what, until: clock() + 5 * MINUTE });
        return id;
    }
    // each question can be answered once
    function redeem(id, kind) {
        sweep();
        const t = typeof id === 'string' ? tickets.get(id) : undefined;
        if (!t || t.kind !== kind) throw new Refused(400, 'This question is too old, or it was answered already');
        tickets.delete(id);
        return t;
    }
    function signIn(name) {
        const token = randomBytes(24).toString('base64url');
        sessions.set(token, { name, until: clock() + 24 * 60 * MINUTE });
        return token;
    }
    function who(token) {
        sweep();
        const s = typeof token === 'string' ? sessions.get(token) : undefined;
        return s ? accounts[s.name] : undefined;
    }

    const routes = {
        // A new account, or, with a session, one more passkey for the account of the session
        async '/passkeys/create/question'(ask) {
            const mine = ask.session ? who(ask.session) : undefined;
            if (ask.session && !mine) throw new Refused(401, 'Sign in first');
            const name = mine ? mine.name : String(ask.name ?? '').trim();
            if (!/^[\p{L}\p{N} _.-]{2,24}$/u.test(name)) throw new Refused(400, 'A name has 2 to 24 letters or numbers');
            // without this, anybody could add a passkey to the account of somebody else
            if (!mine && accounts[name.toLowerCase()]) throw new Refused(409, 'This name is taken');
            const user = mine ? mine.user : randomBytes(16).toString('base64url');
            const question = await generateRegistrationOptions({
                rpName: cfg.siteName, rpID: cfg.site, userName: name, userDisplayName: name, userID: new Uint8Array(Buffer.from(user, 'base64url')), attestationType: 'none',
                excludeCredentials: mine ? mine.keys.map((k) => ({ id: k.id, transports: k.transports })) : [],
                authenticatorSelection: { residentKey: 'required', userVerification: 'preferred' },      // "required": the device knows the name, so nobody types it
                supportedAlgorithmIDs: [-7, -257],
            });
            return { ticket: ticket({ kind: 'create', challenge: question.challenge, name, user }), question };
        },
        async '/passkeys/create/answer'(ask) {
            const t = redeem(ask.ticket, 'create'), slot = t.name.toLowerCase();
            const { verified, registrationInfo } = await checked(() => verifyRegistrationResponse({ response: ask.answer, expectedChallenge: t.challenge, expectedOrigin: cfg.origins, expectedRPID: cfg.site, requireUserVerification: false }));
            if (!verified) throw new Refused(400, 'The passkey is not right');
            const c = registrationInfo.credential, old = accounts[slot];
            if (old && old.user !== t.user) throw new Refused(409, 'This name is taken');               // somebody was faster
            if (Object.values(accounts).some((a) => a.keys.some((k) => k.id === c.id))) throw new Refused(409, 'This passkey is known already');
            const account = old || (accounts[slot] = { name: t.name, user: t.user, keys: [] });
            account.keys.push({ id: c.id, publicKey: Buffer.from(c.publicKey).toString('base64url'), counter: c.counter, transports: c.transports || [] });
            keep();
            return { name: account.name, session: signIn(slot) };
        },
        // Without a name: the device shows the accounts it knows
        async '/passkeys/sign-in/question'() {
            const question = await generateAuthenticationOptions({ rpID: cfg.site, userVerification: 'preferred' });
            return { ticket: ticket({ kind: 'sign-in', challenge: question.challenge }), question };
        },
        async '/passkeys/sign-in/answer'(ask) {
            const t = redeem(ask.ticket, 'sign-in'), id = ask.answer && ask.answer.id;
            const found = Object.entries(accounts).find(([, a]) => a.keys.some((k) => k.id === id));
            if (!found) throw new Refused(404, 'Nobody here has this passkey');
            const [slot, account] = found, key = account.keys.find((k) => k.id === id);
            const { verified, authenticationInfo } = await checked(() => verifyAuthenticationResponse({
                response: ask.answer, expectedChallenge: t.challenge, expectedOrigin: cfg.origins, expectedRPID: cfg.site, requireUserVerification: false,
                credential: { id: key.id, publicKey: new Uint8Array(Buffer.from(key.publicKey, 'base64url')), counter: key.counter, transports: key.transports },
            }));
            if (!verified) throw new Refused(400, 'The signature is not right');
            key.counter = authenticationInfo.newCounter;
            keep();
            return { name: account.name, session: signIn(slot) };
        },
        // An example of something only a signed-in player may ask
        async '/me'(ask) {
            const a = who(ask.session);
            if (!a) throw new Refused(401, 'Sign in first');
            return { name: a.name, passkeys: a.keys.length };
        },
        async '/sign-out'(ask) {
            if (typeof ask.session === 'string') sessions.delete(ask.session);
            return {};
        },
    };

    // The two files that say which apps belong to the site
    const files = {
        '/.well-known/assetlinks.json': () => cfg.androidPackage && cfg.androidKeys.length ? [{
            relation: ['delegate_permission/common.handle_all_urls', 'delegate_permission/common.get_login_creds'],
            target: { namespace: 'android_app', package_name: cfg.androidPackage, sha256_cert_fingerprints: cfg.androidKeys },
        }] : undefined,
        '/.well-known/apple-app-site-association': () => cfg.appleApps.length ? { webcredentials: { apps: cfg.appleApps } } : undefined,
    };

    return http.createServer(async (req, res) => {
        const url = new URL(req.url, 'http://x'), from = req.headers.origin;
        const headers = { 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' };
        if (from && cfg.origins.includes(from)) Object.assign(headers, { 'Access-Control-Allow-Origin': from, 'Access-Control-Allow-Headers': 'Content-Type', Vary: 'Origin' });
        const give = (status, body) => { res.writeHead(status, { ...headers, 'Content-Type': 'application/json' }); res.end(JSON.stringify(body)); };
        try {
            if (req.method === 'OPTIONS') { res.writeHead(204, headers); return res.end(); }
            if (req.method === 'POST' && Object.hasOwn(routes, url.pathname)) return give(200, { ok: true, ...(await routes[url.pathname](await body(req))) });
            if (req.method === 'GET' && Object.hasOwn(files, url.pathname)) {
                const f = files[url.pathname]();
                return f ? give(200, f) : give(404, { ok: false, message: 'Not set up' });
            }
            if (req.method === 'GET' && cfg.web) return page(cfg.web, url.pathname, res, headers) || give(404, { ok: false, message: 'Not here' });
            give(404, { ok: false, message: 'Not here' });
        } catch (e) {
            if (!(e instanceof Refused)) console.error(e);
            give(e instanceof Refused ? e.status : 500, { ok: false, message: e instanceof Refused ? e.message : 'The server made a mistake' });
        }
    });
}

class Refused extends Error {
    constructor(status, message) { super(message); this.status = status; }
}
// SimpleWebAuthn throws for everything that isn't right: the reason goes to the log, the player gets a short text
async function checked(work) {
    try { return await work(); } catch (e) {
        console.error('refused:', e.message);
        throw new Refused(400, 'The answer of the device was refused');
    }
}
async function body(req) {
    const parts = [];
    let size = 0;
    for await (const p of req) {
        size += p.length;
        if (size > 2000000) return req.destroy(), {};
        if (size <= 100000) parts.push(p);
    }
    if (size > 100000) throw new Refused(413, 'Too long');
    let v;
    try { v = JSON.parse(Buffer.concat(parts).toString('utf8') || '{}'); } catch { throw new Refused(400, 'Not JSON'); }
    if (!v || typeof v !== 'object' || Array.isArray(v)) throw new Refused(400, 'Not JSON');
    return v;
}
function page(folder, name, res, headers) {
    const root = path.resolve(folder);
    let file;
    try { file = path.resolve(root, '.' + decodeURIComponent(name === '/' ? '/index.html' : name)); } catch { return false; }
    if (!file.startsWith(root + path.sep) || !fs.existsSync(file) || !fs.statSync(file).isFile()) return false;
    res.writeHead(200, { ...headers, 'Content-Type': TYPES[path.extname(file).toLowerCase()] || 'application/octet-stream' });
    fs.createReadStream(file).pipe(res);
    return true;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
    const cfg = settings();
    createServer(cfg).listen(cfg.port, cfg.host, () => console.log(`GMPasskeys example server for ${cfg.site}: http://${cfg.host}:${cfg.port}\nmay be used from: ${cfg.origins.join(', ')}`));
}
