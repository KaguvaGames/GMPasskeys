# GMPasskeys

Players sign in with a finger, a face or a PIN, for GameMaker. No password, nothing to type. Every function starts with `passkeys_`.

![The demo: a small robot opens a vault with its hand](docs/demo.jpg)

[Watch the film](docs/gmpasskeys.mp4): a robot lays its hand on a pad, and the door opens. In your game the pad is the window of Windows Hello, Face ID, Touch ID or Android. (The film uses the pretend device for tests, so nobody was asked for a finger.)

- **Two calls:** `passkeys_create` for a new account, `passkeys_sign_in` for every time after.
- **The system's own windows** on Windows, macOS, iOS, Android and in browsers. A player's phone can also sign in on their PC.
- **Nothing to steal:** your server keeps only public keys, which open nothing.
- **The JSON of the standard:** it fits any passkey library for servers. A small, tested example server for Node.js is included.
- **A pretend device for tests**, in GML: real signatures, no window, on every platform. You can build and test your whole sign-in before you own a domain.
- **Never stops your game:** the callback comes once, with the answer or with one of nine clear errors.

```gml
passkeys_sign_in(question_from_my_server, function(_r) {
    if (_r.ok) send_to_my_server(_r.json);
    else if (_r.error != "cancelled") show_message_async(_r.message);
});
```

**Start here:** [the guide](docs/GUIDE.md). All functions: [docs/API.md](docs/API.md). The server: [server/](server/README.md).

## You need a server and a domain

A passkey belongs to a web page, for example `example.com`, and only a server can check it. Without both, use another way to sign in. For Android, macOS and iOS that page must also carry a small file that names your game; the guide shows it, and the example server writes it.

## Before and now

| | A name and a password | With GMPasskeys |
|---|---|---|
| The player types | a name and a password, on a phone keyboard | nothing |
| They forget it | often: you need mails and a page to change it | nothing to forget, but give people who lose their phone another way in |
| Somebody steals your list | passwords to try on other pages | public keys, of no use |
| A false page asks for it | works, sadly | doesn't work: the passkey is only for your page |
| You write | the text fields, the mails, the storing of passwords | two calls and the server's four answers |

**Better with something else:** a game without accounts needs none of this. On Steam, or with Google Play Games and Game Center, players are signed in already.

## Platforms

| | What answers | You need |
|---|---|---|
| Windows | Windows Hello, a phone nearby, a security key | Windows 10 (1903) or later |
| macOS | Touch ID, a phone nearby, a security key | macOS 12, and an entitlement when you sign the app |
| iOS | Face ID, Touch ID | iOS 15, the capability "Associated Domains" |
| Android | the Credential Manager: Google's passwords and others | Android 9, Google Play services |
| HTML5 | the browser | https, or localhost |
| Linux | nothing: there is no such window in Linux | `passkeys_supported()` is `false`; the pretend device works |

GameMaker LTS 2026 (tested with runtime 2024.14.4). It adds 84 KB on Windows, 234 KB on macOS and 52 KB on Linux.

## Tested

Three kinds of tests, none with a real person's passkey:

1. **The self-test** on every platform: the arithmetic against published numbers (FIPS 180-4, RFC 6979), the pretend device, every error, wrong and damaged questions. Its answers then go to [SimpleWebAuthn](https://simplewebauthn.dev), a well-known library for servers, which must accept them.
2. **A whole way in the browser:** Edge with a made-up security chip, the example server, and the demo: make a passkey, sign in, the person says no, no passkey there ([tools/web/authenticator.mjs](tools/web/authenticator.mjs)).
3. **The example server:** 7 tests of its own.

| Platform | Passed | Failed |
|---|---|---|
| Windows | 187 | 0 |
| macOS (Apple M1) | 187 | 0 |
| Linux (Ubuntu, in a virtual machine) | 188 | 0 |
| HTML5 (Edge, no window) | 187 | 0 |
| Android 15 (emulator, 64-bit ARM) | 187 | 0 |
| iOS (simulator) | 187 | 0 |
| A real iPhone 13, without its passkey window | 187 | 0 |
| A real Pixel 9, without its passkey window | 187 | 0 |

On 2 January 2027 the test also opened the demo's pages on the iPhone 13, with the pretend device. All show right, the vault at 45 to 59 frames a second and the other pages at 60. Before that day the vault was black there, as phones count with fewer digits in a shader unless it asks for more.

## Never tried

**The windows of the systems with a real finger, face or PIN.** That needs a person, their account and a published domain. The code that calls Windows, macOS, iOS and Android is built and loads, and it answers when nothing can be asked, but no passkey was ever made through it. Before you publish, try on your own devices:

- **Windows:** make a passkey and sign in, with Windows Hello and with a phone.
- **Android:** a signed APK, its fingerprint in `assetlinks.json` on your domain, a phone with a lock screen.
- **iOS and macOS:** the app's name in `apple-app-site-association` on your domain, the capability in your Apple account, a signed app.

Also never tried: Safari, Firefox, Opera GX, consoles, security keys.

## Speed

The system's window takes as long as the person does. The pretend device calculates in GML, and only matters in tests:

| | Windows PC | Mac mini M1 | Edge on the same PC | iPhone 13 | Pixel 9 |
|---|---|---|---|---|---|
| Make a passkey with the pretend device | about 450 ms | 170 ms | 224 ms | 167 ms | 204 ms |
| Sign in with it | about 500 ms | 189 ms | 229 ms | 194 ms | 230 ms |
| Ask whether a question is still open (`passkeys_busy`) | under 0.001 ms | under 0.001 ms | under 0.001 ms | under 0.001 ms | under 0.001 ms |
| Ask what the device can do (`passkeys_info`) | 7 ms | 4 ms | 0.02 ms | 3 ms | 0.2 ms |

## What else there is

Checked in December 2026.

- YoYo Games has nothing for passkeys among its public repositories. Its extensions for Google and Apple sign in with an account of those companies, which is another good way.

## Support

GMPasskeys is free, also in games that you sell (see the licence). If it helps your game, you can support Kaguva
on Ko-fi: https://ko-fi.com/kaguva. Tips pay for new extensions and test devices. They are never required.

## Licence

Free for any purpose, also in games you sell, with one line in the credits:

> Uses GMPasskeys by Kaguva

See [LICENSE](LICENSE), and [LICENSE-THIRD-PARTY.txt](LICENSE-THIRD-PARTY.txt) for the parts of others.
