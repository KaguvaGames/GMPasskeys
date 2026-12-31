// GMPasskeys in the browser: navigator.credentials. It needs https (or localhost), and most browsers want a click or a key just before.
(function () {
    'use strict';
    var answer = '', open = false, stop = null, built_in = false, turn = 0;

    function has() { return typeof window.PublicKeyCredential === 'function' && !!(navigator.credentials && navigator.credentials.create) && window.isSecureContext !== false; }
    try { if (has()) window.PublicKeyCredential.isUserVerifyingPlatformAuthenticatorAvailable().then(function (v) { built_in = !!v; }, function () {}); } catch (e) {}

    function to_text(b) {
        var u = new Uint8Array(b), s = '', i;
        for (i = 0; i < u.length; i++) s += String.fromCharCode(u[i]);
        return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
    }
    function from_text(t) {
        var s = atob(String(t).replace(/-/g, '+').replace(/_/g, '/').replace(/=+$/, '')), u = new Uint8Array(s.length), i;
        for (i = 0; i < s.length; i++) u[i] = s.charCodeAt(i);
        return u;
    }
    function keys(list) { return (list || []).map(function (k) { var o = Object.assign({}, k); o.id = from_text(k.id); return o; }); }
    function failure(word, message) { return JSON.stringify({ error: word, message: String(message || '') }); }

    function told(e, creating) {
        var name = e && e.name || '', message = (e && e.message || String(e)) + ' (' + name + ')';
        var word = { NotAllowedError: 'cancelled', AbortError: 'cancelled', InvalidStateError: creating ? 'exists' : 'none', SecurityError: 'domain', NotSupportedError: 'unsupported',
            TimeoutError: 'timeout', TypeError: 'question', ConstraintError: 'unsupported', OperationError: 'busy' }[name] || 'failed';
        return failure(word, message);
    }
    function packed(c) {
        var r = c.response, out = { id: c.id, rawId: to_text(c.rawId), type: c.type, clientExtensionResults: {}, response: { clientDataJSON: to_text(r.clientDataJSON) } };
        if (c.authenticatorAttachment) out.authenticatorAttachment = c.authenticatorAttachment;
        if (r.attestationObject) {
            out.response.attestationObject = to_text(r.attestationObject);
            if (r.getTransports) out.response.transports = r.getTransports();
        } else {
            out.response.authenticatorData = to_text(r.authenticatorData);
            out.response.signature = to_text(r.signature);
            if (r.userHandle && r.userHandle.byteLength) out.response.userHandle = to_text(r.userHandle);
        }
        return JSON.stringify({ response: out });
    }

    var api = {
        info: function () {
            var ok = has();
            return JSON.stringify({ supported: ok, built_in: ok && built_in, system: 'Browser', reason: ok ? '' : window.isSecureContext === false ? 'Passkeys need a page with https' : 'This browser has no passkeys' });
        },
        start: function (kind, question) {
            if (open) return 0;
            answer = '';
            if (!has()) { answer = failure('unsupported', 'This browser has no passkeys, or the page has no https'); return 1; }
            var creating = kind === 'create', mine = ++turn, q, work;
            try {
                q = JSON.parse(question);
                q.challenge = from_text(q.challenge);
                delete q.hints; delete q.extensions; delete q.attestationFormats;
                if (creating) { q.user = Object.assign({}, q.user, { id: from_text(q.user.id) }); q.excludeCredentials = keys(q.excludeCredentials); }
                else q.allowCredentials = keys(q.allowCredentials);
                stop = typeof AbortController === 'function' ? new AbortController() : null;
                work = navigator.credentials[creating ? 'create' : 'get']({ publicKey: q, signal: stop ? stop.signal : undefined });
            } catch (e) { answer = told(e, creating); return 1; }
            open = true;
            function give(text) { if (mine !== turn) return; answer = text; open = false; stop = null; }
            work.then(function (c) { give(c ? packed(c) : failure('cancelled', 'The browser gave no answer')); }).catch(function (e) { give(told(e, creating)); });
            return 1;
        },
        look: function () { var a = answer; answer = ''; return a; },
        cancel: function () {
            if (open) { turn++; open = false; answer = failure('cancelled', 'The game closed the question'); if (stop) stop.abort(); stop = null; }
            return 1;
        }
    };
    // No JavaScript error may stop the game
    window.GMPasskeys_web = function (name, args) {
        try { return api[name].apply(api, args); }
        catch (e) { console.error('GMPasskeys: ' + name + ': ' + (e && e.message || e)); return name === 'info' || name === 'look' ? '' : 0; }
    };
})();

function __EXT_NATIVE____passkeys_native_info() { return GMPasskeys_web('info', arguments); }
function __EXT_NATIVE____passkeys_native_start() { return GMPasskeys_web('start', arguments); }
function __EXT_NATIVE____passkeys_native_look() { return GMPasskeys_web('look', arguments); }
function __EXT_NATIVE____passkeys_native_cancel() { return GMPasskeys_web('cancel', arguments); }
function __EXT_NATIVE____passkeys_native_end() { return GMPasskeys_web('cancel', arguments); }
