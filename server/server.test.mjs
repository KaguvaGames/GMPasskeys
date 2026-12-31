// node --test : the whole way with a pretend device made of Node's own crypto, and everything that must be refused
import test from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync, createHash, sign, randomBytes } from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createServer, settings } from './server.mjs';

const b64 = (b) => Buffer.from(b).toString('base64url'), sha = (b) => createHash('sha256').update(b).digest();
const head = (kind, n) => n < 24 ? Buffer.from([kind << 5 | n]) : n < 256 ? Buffer.from([kind << 5 | 24, n]) : Buffer.from([kind << 5 | 25, n >> 8, n & 255]);
const bytes = (b) => Buffer.concat([head(2, b.length), b]), text = (s) => Buffer.concat([head(3, s.length), Buffer.from(s)]);

class Device {
    constructor(origin = 'http://localhost:8787') { this.origin = origin; this.count = 0; }
    client(type, challenge) { return Buffer.from(JSON.stringify({ type, challenge, origin: this.origin, crossOrigin: false })); }
    data(site, flags) { const c = Buffer.alloc(4); c.writeUInt32BE(this.count); return Buffer.concat([sha(site), Buffer.from([flags]), c]); }
    create(q) {
        const { publicKey, privateKey } = generateKeyPairSync('ec', { namedCurve: 'P-256' }), j = publicKey.export({ format: 'jwk' });
        this.key = privateKey; this.id = randomBytes(16); this.user = q.user.id;
        const cose = Buffer.concat([Buffer.from([0xa5, 1, 2, 3, 0x26, 0x20, 1, 0x21]), bytes(Buffer.from(j.x, 'base64url')), Buffer.from([0x22]), bytes(Buffer.from(j.y, 'base64url'))]);
        const data = Buffer.concat([this.data(q.rp.id, 0x45), Buffer.alloc(16), Buffer.from([0, 16]), this.id, cose]);
        const object = Buffer.concat([Buffer.from([0xa3]), text('fmt'), text('none'), text('attStmt'), Buffer.from([0xa0]), text('authData'), bytes(data)]);
        return { id: b64(this.id), rawId: b64(this.id), type: 'public-key', clientExtensionResults: {}, response: { clientDataJSON: b64(this.client('webauthn.create', q.challenge)), attestationObject: b64(object), transports: ['internal'] } };
    }
    signIn(q) {
        this.count++;
        const client = this.client('webauthn.get', q.challenge), data = this.data(q.rpId, 5);
        return { id: b64(this.id), rawId: b64(this.id), type: 'public-key', clientExtensionResults: {}, response: { clientDataJSON: b64(client), authenticatorData: b64(data), signature: b64(sign('sha256', Buffer.concat([data, sha(client)]), this.key)), userHandle: this.user } };
    }
}

async function with_server(work, env = {}, clock) {
    const server = createServer(settings({ DATA: '', ...env }), clock);
    await new Promise((r) => server.listen(0, '127.0.0.1', r));
    const at = `http://127.0.0.1:${server.address().port}`, error = console.error;
    console.error = () => {};
    const ask = async (where, what, raw) => { const r = await fetch(at + where, { method: 'POST', body: raw ?? JSON.stringify(what ?? {}) }); return { status: r.status, ...(await r.json()) }; };
    const join = async (d, name) => { const q = await ask('/passkeys/create/question', { name }); return q.ok ? ask('/passkeys/create/answer', { ticket: q.ticket, answer: d.create(q.question) }) : q; };
    const enter = async (d) => { const q = await ask('/passkeys/sign-in/question'); return ask('/passkeys/sign-in/answer', { ticket: q.ticket, answer: d.signIn(q.question) }); };
    try { await work({ ask, join, enter, at }); } finally { console.error = error; server.close(); server.closeAllConnections(); }
}

test('a new account, signing in, signing out', () => with_server(async ({ ask, join, enter }) => {
    const d = new Device(), a = await join(d, 'Ana');
    assert.equal(a.ok, true); assert.equal(a.name, 'Ana');
    const b = await enter(d);
    assert.equal(b.name, 'Ana');
    assert.deepEqual(await ask('/me', { session: b.session }), { status: 200, ok: true, name: 'Ana', passkeys: 1 });
    await ask('/sign-out', { session: b.session });
    assert.equal((await ask('/me', { session: b.session })).status, 401);
}));

test('a second passkey needs a session', () => with_server(async ({ ask, join, enter }) => {
    const d = new Device(), two = new Device(), a = await join(d, 'Ben');
    assert.equal((await ask('/passkeys/create/question', { name: 'ben' })).status, 409);
    assert.equal((await ask('/passkeys/create/question', { session: 'nonsense' })).status, 401);
    const q = await ask('/passkeys/create/question', { session: a.session });
    assert.equal(q.question.excludeCredentials.length, 1);
    assert.equal((await ask('/passkeys/create/answer', { ticket: q.ticket, answer: two.create(q.question) })).ok, true);
    assert.equal((await ask('/me', { session: (await enter(two)).session })).passkeys, 2);
}));

test('two people want one name at the same time', () => with_server(async ({ ask }) => {
    const [p, q] = [await ask('/passkeys/create/question', { name: 'Cleo' }), await ask('/passkeys/create/question', { name: 'CLEO' })];
    assert.equal((await ask('/passkeys/create/answer', { ticket: p.ticket, answer: new Device().create(p.question) })).ok, true);
    assert.equal((await ask('/passkeys/create/answer', { ticket: q.ticket, answer: new Device().create(q.question) })).status, 409);
}));

test('answers that are not right are refused', () => with_server(async ({ ask, join }) => {
    const d = new Device();
    await join(d, 'Dora');
    const wrong = async (change) => {
        const q = await ask('/passkeys/sign-in/question'), a = d.signIn(q.question);
        return (await ask('/passkeys/sign-in/answer', change(a, q) ?? { ticket: q.ticket, answer: a })).status;
    };
    const flip = (s) => { const b = Buffer.from(s, 'base64url'); b[b.length - 1] ^= 1; return b64(b); };
    assert.equal(await wrong(() => undefined), 200);
    assert.equal(await wrong((a) => { a.response.signature = flip(a.response.signature); }), 400);
    assert.equal(await wrong((a) => { a.response.authenticatorData = flip(a.response.authenticatorData); }), 400);
    assert.equal(await wrong((a) => { a.response.clientDataJSON = b64(Buffer.from(Buffer.from(a.response.clientDataJSON, 'base64url').toString().replace('8787', '8788'))); }), 400);
    assert.equal(await wrong((a) => { a.id = a.rawId = b64(randomBytes(16)); }), 404);
    assert.equal(await wrong((a, q) => ({ ticket: q.ticket })), 404);
    assert.equal(await wrong((a) => ({ ticket: 'x', answer: a })), 400);
    // an old answer again, for a new question
    const q1 = await ask('/passkeys/sign-in/question'), a1 = d.signIn(q1.question);
    assert.equal((await ask('/passkeys/sign-in/answer', { ticket: q1.ticket, answer: a1 })).status, 200);
    assert.equal((await ask('/passkeys/sign-in/answer', { ticket: q1.ticket, answer: a1 })).status, 400);
    const q2 = await ask('/passkeys/sign-in/question');
    assert.equal((await ask('/passkeys/sign-in/answer', { ticket: q2.ticket, answer: a1 })).status, 400);
    // from another page, and from another device with the same id
    const thief = new Device('https://evil.example');
    Object.assign(thief, { key: d.key, id: d.id, user: d.user, count: 50 });
    const q3 = await ask('/passkeys/sign-in/question');
    assert.equal((await ask('/passkeys/sign-in/answer', { ticket: q3.ticket, answer: thief.signIn(q3.question) })).status, 400);
    const copy = new Device();
    copy.create({ user: { id: d.user }, rp: { id: 'localhost' }, challenge: 'x' });
    copy.id = d.id; copy.count = 60;
    const q4 = await ask('/passkeys/sign-in/question');
    assert.equal((await ask('/passkeys/sign-in/answer', { ticket: q4.ticket, answer: copy.signIn(q4.question) })).status, 400);
}));

test('a question for signing in is no question for a new account, and it gets old', async () => {
    let now = 1e12;
    await with_server(async ({ ask }) => {
        const d = new Device(), q = await ask('/passkeys/create/question', { name: 'Eve' });
        assert.equal((await ask('/passkeys/sign-in/answer', { ticket: q.ticket, answer: {} })).status, 400);
        now += 6 * 60000;
        assert.equal((await ask('/passkeys/create/answer', { ticket: q.ticket, answer: d.create(q.question) })).status, 400);
    }, {}, () => now);
});

test('nonsense', () => with_server(async ({ ask, at }) => {
    for (const name of ['', 'x', 'a'.repeat(25), '<b>bold</b>', undefined, 7]) assert.equal((await ask('/passkeys/create/question', { name })).status, 400);
    assert.equal((await ask('/passkeys/create/question', { name: '__proto__' })).ok, true);
    assert.equal((await ask('/me', undefined, '{')).status, 400);
    assert.equal((await ask('/me', undefined, '[]')).status, 400);
    assert.equal((await ask('/me', undefined, '"' + 'x'.repeat(200000) + '"')).status, 413);
    assert.equal((await ask('/nothing')).status, 404);
    assert.equal((await ask('/constructor')).status, 404);
    assert.equal((await fetch(at + '/.well-known/assetlinks.json')).status, 404);
}));

test('accounts are kept in the file; the files for the apps; the web build', async () => {
    const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'gmpasskeys-')), DATA = path.join(folder, 'accounts.json'), d = new Device();
    fs.mkdirSync(path.join(folder, 'web'));
    fs.writeFileSync(path.join(folder, 'web', 'index.html'), 'game');
    const env = { DATA, WEB: path.join(folder, 'web'), ANDROID_PACKAGE: 'com.x.y', ANDROID_FINGERPRINTS: 'AA:BB, CC:DD', APPLE_APPS: 'TEAM.com.x.y' };
    await with_server(async ({ join }) => { await join(d, 'Fay'); }, env);
    await with_server(async ({ enter, at }) => {
        assert.equal((await enter(d)).name, 'Fay');
        const links = await (await fetch(at + '/.well-known/assetlinks.json')).json();
        assert.deepEqual(links[0].target.sha256_cert_fingerprints, ['AA:BB', 'CC:DD']);
        assert.deepEqual(await (await fetch(at + '/.well-known/apple-app-site-association')).json(), { webcredentials: { apps: ['TEAM.com.x.y'] } });
        assert.equal(await (await fetch(at + '/')).text(), 'game');
        assert.equal((await fetch(at + '/%2e%2e%2faccounts.json')).status, 404);
        assert.equal((await fetch(at + '/%ff')).status, 404);
    }, env);
    fs.rmSync(folder, { recursive: true });
});
