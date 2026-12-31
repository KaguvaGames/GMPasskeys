# Every function

Written from the comments in the source by `tools/gen_api.py`. `name = value` is what you get when you leave that argument out.
The [guide](GUIDE.md) shows how they work together.

A wrong call never stops the game. The callback gets `error` and `message`; the guide has the list of errors.

## What this device can do

### `passkeys_supported()`

Can this device and this build use passkeys? False on Linux, on old systems, and in browsers on pages without https.

Returns `Bool`

### `passkeys_info()`

What there is on this device, for example to write "Use Face ID" or "Use your phone" on a button.

Returns `Struct`: { supported, built_in, system, reason }. built_in: the device itself can keep passkeys and check the person (finger, face, PIN); system: what answers, such as "Windows Hello"; reason: why it isn't supported, or ""

## Passkeys

### `passkeys_create(question, callback, origin = "")`

Makes a passkey for an account. The system shows its own window and asks the person; the game goes on meanwhile.

- `question`: What your server gives, "PublicKeyCredentialCreationOptions" in its JSON form: the text, or the struct from json_parse.
- `callback`: Called once with { ok, error, message, answer, json }: json is the text for your server, answer the same as a struct. error is "" or one of the words in the guide.
- `origin`: Only for Windows and the pretend device: the address that the answer names. "https://" and the page of the passkey when left out.

Returns `Bool`: true when the window comes, false when something was wrong at once. The callback is called in both cases.

### `passkeys_sign_in(question, callback, origin = "")`

Signs in with a passkey that was made before. If the server names no passkeys, the person picks one of those the device has for your page, so nobody has to type a name.

- `question`: What your server gives, "PublicKeyCredentialRequestOptions" in its JSON form.
- `callback`: Called once, as with passkeys_create.
- `origin`: As with passkeys_create.

Returns `Bool`: true when the window comes

### `passkeys_cancel()`

Closes the window of the system, if one is open. The callback then gets the error "cancelled".

Returns `Bool`: was there one?

### `passkeys_busy()`

Is a window open, or an answer on its way? Only one at a time is possible.

Returns `Bool`

## The pretend device

### `passkeys_pretend(on, answer = "yes", wait = 0.6)`

For tests: a device made of GML that answers without any window, with real keys and signatures that a server accepts. It works on every platform, also on Linux, and needs no web page. Never leave it on for players: it asks nobody.

- `on`: Use it?
- `answer`: "yes": the person agrees. "no": the person closes the window. Or an error that it shall give, such as "timeout".
- `wait`: Seconds until it answers.

Returns `Bool`: is it on now?

### `passkeys_pretend_keys(keys = undefined)`

The passkeys of the pretend device, to keep them between two starts of your game, or to begin with none.

- `keys`: A text that this function gave before; "" forgets all. Leave it out to only read.

Returns `String`: all passkeys as a text. The secret parts are in it: for tests only
