# The example server

Accounts with a passkey instead of a password, in one file: [server.mjs](server.mjs). It needs [Node.js](https://nodejs.org) 22 or later.

```
npm install
node server.mjs
```

Now `http://localhost:8787` answers. Start the demo of GMPasskeys, page "An account". On HTML5 let the server give the game to the browser too,
so that both have the same address:

```
WEB=folder/of/the/html5/export node server.mjs
```

On Windows, in PowerShell: `$env:WEB = 'folder'; node server.mjs`

## Settings

All are environment variables.

| Name | Without it | |
|---|---|---|
| `SITE` | `localhost` | the page of the passkeys, without `https://`. Never change it later: the old passkeys would be lost |
| `SITE_NAME` | `My game` | shown in the window of the system |
| `PORT`, `HOST` | `8787`, `127.0.0.1` | put a web server with https in front of it |
| `ORIGINS` | `https://` and `SITE` | who may ask, with commas between: `https://play.example.com,android:apk-key-hash:...` |
| `DATA` | `accounts.json` | the file with the accounts |
| `WEB` | | a folder whose files it gives out |
| `ANDROID_PACKAGE`, `ANDROID_FINGERPRINTS` | | `com.company.game`, `AA:BB:...`: then it writes `/.well-known/assetlinks.json` |
| `APPLE_APPS` | | `TEAMID.com.company.game`: then it writes `/.well-known/apple-app-site-association` |

## What it answers

Everything is a POST with JSON. The answers have `ok`, or `ok: false` and a `message`.

| Path | You give | You get |
|---|---|---|
| `/passkeys/create/question` | `name`, or `session` for one more passkey of the same player | `ticket`, `question` |
| `/passkeys/create/answer` | `ticket`, `answer` | `name`, `session` |
| `/passkeys/sign-in/question` | | `ticket`, `question` |
| `/passkeys/sign-in/answer` | `ticket`, `answer` | `name`, `session` |
| `/me` | `session` | `name`, `passkeys` |
| `/sign-out` | `session` | |

`session` is the proof that the player is signed in, for one day. Keep it out of files and out of web addresses.

## Before real players come

- It keeps all accounts in one JSON file, and sessions in memory. For more than a small game use a database.
- It doesn't limit how often somebody asks. Let the web server in front do that.
- It has no second way to sign in. Add one for people who lose their phone.

## Tests

`npm test`: 7 tests with keys made in Node. They try the right way, and answers that are too old, given twice, for another page, with a wrong
signature, for the name of somebody else. `node check_log.mjs <log>` checks the answers of the pretend device in a log of the demo's self-test.

SimpleWebAuthn, which does the checking, has the MIT licence. `npm install` fetches it; it isn't part of this folder.
