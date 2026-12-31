# Guide

A passkey is a pair of keys. The secret half stays in the player's phone or computer and is opened by a finger, a face or a PIN. The public
half goes to your server. To sign in, the server sends a random question, the device signs it, and the server checks the signature.
There is no password that somebody could guess, steal from your server, or type into a false page.

So you need three things: **the game**, **a server of yours**, and **a page** (a domain such as `example.com`) that the passkeys belong to.

## 1. Try it without any of them

```gml
passkeys_pretend(true);          // a device made of GML. Only for tests!
passkeys_sign_in(_question, function(_r) { show_debug_message(_r.json); });
```

The pretend device works on every platform, asks nobody, and gives answers that a real server accepts. Build your game with it, and switch
it off at the end. `passkeys_pretend(true, "no")` gives the error of a player who closes the window, `passkeys_pretend(true, "timeout")` any
other error.

## 2. The game

```gml
function sign_up(_name) {
    ask_server("passkeys/create/question", { name: _name }, function(_s) {
        ticket = _s.ticket;
        passkeys_create(_s.question, function(_r) {
            if (_r.ok) ask_server("passkeys/create/answer", { ticket: ticket, answer: _r.answer }, signed_in);
            else show_error(_r.error);
        });
    });
}

function sign_in() {
    ask_server("passkeys/sign-in/question", {}, function(_s) {
        ticket = _s.ticket;
        passkeys_sign_in(_s.question, function(_r) {
            if (_r.ok) ask_server("passkeys/sign-in/answer", { ticket: ticket, answer: _r.answer }, signed_in);
            else show_error(_r.error);
        });
    });
}
```

`ask_server` is your own function around `http_request`; the demo has one (`demo_ask`). The question and the answer have the form that all
passkey libraries for servers use (the JSON of the WebAuthn standard), so any of them fits.

The callback comes once, always later, never before the function returns. Only one window can be open; `passkeys_busy()` tells.

**Signing in needs no name.** When the question lists no passkeys, the system shows the accounts that it has for your page.

**In browsers** call the functions right after a click or a key, or Safari and Firefox may refuse. If your server takes long to answer,
get the question before the player presses the button.

### Errors

| `error` | What happened | What to do |
|---|---|---|
| `"cancelled"` | The player closed the window, or your game did. Browsers also say this when there is no passkey: they don't want to tell | nothing, let them try again |
| `"timeout"` | It took too long | offer it again |
| `"none"` | No passkey for this page on this device | offer a new account, or another way to sign in |
| `"exists"` | This device has a passkey for the account already | sign in instead |
| `"unsupported"` | The device can't do it | hide the button; ask `passkeys_supported()` before |
| `"domain"` | The game and the page don't belong together | your mistake: see 4 |
| `"question"` | The question of your server is wrong | your mistake: `message` says what |
| `"busy"` | Another window is open | wait |
| `"failed"` | Something else | `message` has the words of the system, for your log |

**Always offer a second way to sign in**, for example a code by mail. People lose phones.

## 3. The server

[server/](../server/README.md) has a small one for Node.js, tested, that you can start on your computer in a minute. It does what every server
must do: a new random question each time, each question answered once, the page and the game checked, the signature checked. It uses
[SimpleWebAuthn](https://simplewebauthn.dev) for that.

A game that checks its own passkeys proves nothing: anybody can change a game on their own computer.

## 4. The page, and who may use it

The page is `rp.id` in the question, for example `example.com`. Choose it once: passkeys can't move to another page.

| Platform | What connects the game with the page |
|---|---|
| HTML5 | The game runs on that page, or on one below it (`play.example.com`), with https. `localhost` works for tests |
| Windows | Nothing. Windows doesn't check it; the answer says `https://` and the page, or what you give as the last argument |
| Android | The file `https://example.com/.well-known/assetlinks.json` with the package name of the game and the SHA-256 fingerprint of the key that signs it |
| macOS, iOS | The file `https://example.com/.well-known/apple-app-site-association` with your team's number and the name of the app, and an "Associated Domains" entitlement in the game |
| Linux | There is no window for passkeys in Linux. `passkeys_supported()` is `false` |

The example server writes both files for you, when you tell it the names.

**Android.** The fingerprint: `keytool -list -v -keystore your.keystore`, or in the Play Console under App signing, because Google signs the
game that players get with another key: give both. In the answer Android names the game as `android:apk-key-hash:...`; add that to the
allowed places of the server. The player needs a lock screen, a Google account and Google Play services.

**iOS.** In the extension's options tick "Add the associated domain" and write your page. The App ID needs the capability "Associated
Domains" at developer.apple.com. Needs iOS 15.

**macOS.** GameMaker has no place for this entitlement. Add it when you sign the finished app:
`codesign --entitlements game.entitlements ...`, with `com.apple.developer.associated-domains` = `webcredentials:example.com`, and a
provisioning profile that allows it. Without it macOS answers with the error `"domain"`. Needs macOS 12.

**Windows.** Needs Windows 10 (1903) or later. With Windows Hello the finger, the face or the PIN is asked; without it, a phone nearby or
a security key.

## 5. What to show the player

```gml
var _i = passkeys_info();
if (_i.supported) button_text = _i.built_in ? "Sign in with a passkey" : "Sign in with your phone";
```

In browsers `built_in` is known a moment after the start, so ask when you draw the button, not in the Create event.

Say "passkey": the systems use that word in their own windows, in every language.

## Without the native part

GMPasskeys adds little: 84 KB on Windows, 234 KB on macOS, 52 KB on Linux. The pretend device is the script `GMPasskeys_pretend`. It can't
be left out, but it does nothing until you switch it on. Search your project for `passkeys_pretend(` before you publish.
