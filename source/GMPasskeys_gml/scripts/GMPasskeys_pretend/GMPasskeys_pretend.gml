// The pretend device: it answers like a phone with a fingerprint sensor, with real keys and real signatures, but without any window and
// without any safety. A server that checks passkeys accepts its answers. For building and testing your game; never leave it on for players.

/// @ignore What it keeps: { on, answer, wait, keys }
function __passkeys_pretend() {
	static _p = { on: false, answer: "yes", wait: 0.6, keys: [] };
	return _p;
}

/// @ignore The message that is signed first: what happens, for which question, on which page
function __passkeys_client(_type, _challenge, _origin) {
	return __passkeys_utf8("{\"type\":\"" + _type + "\",\"challenge\":\"" + _challenge + "\",\"origin\":\"" + _origin + "\",\"crossOrigin\":false}");
}

/// @ignore 37 bytes: whose key, what the person did, how often it was used
function __passkeys_device_data(_site, _flags, _count) {
	var _d = __passkeys_sha256(__passkeys_utf8(_site));
	array_push(_d, _flags, (_count >> 24) & 255, (_count >> 16) & 255, (_count >> 8) & 255, _count & 255);
	return _d;
}

/// @ignore Finds the key of this page with this id, or undefined
function __passkeys_pretend_find(_site, _id) {
	var _k = __passkeys_pretend().keys, i;
	for (i = 0; i < array_length(_k); i++) if (_k[i].site == _site && _k[i].id == _id) return _k[i];
	return undefined;
}

/// @ignore Answers a question as a device would. Returns { response } or { error, message }
function __passkeys_pretend_answer(_kind, _ask, _origin) {
	var _p = __passkeys_pretend(), _site, _list, i, _key = undefined, _client, _data, _out, _id, _signed;
	if (_p.answer == "no") return { error: "cancelled", message: "The person closed the window (the pretend device was told to)" };
	if (_p.answer != "yes") return { error: _p.answer, message: "The pretend device was told to give this error" };
	if (_kind == "create") {
		_site = _ask.rp.id;
		_list = _ask[$ "excludeCredentials"] ?? [];
		for (i = 0; i < array_length(_list); i++) if (__passkeys_pretend_find(_site, _list[i].id) != undefined) return { error: "exists", message: "This device has a passkey for this account already" };
		var _ok = false, _point;
		for (i = 0; i < array_length(_ask.pubKeyCredParams); i++) _ok |= _ask.pubKeyCredParams[i].alg == -7;
		if (!_ok) return { error: "failed", message: "The server allows no kind of key that this device can make (it can make -7, ES256)" };
		// one person has one passkey for a page on a device: a new one takes the place of the old one
		for (i = array_length(_p.keys) - 1; i >= 0; i--) if (_p.keys[i].site == _site && _p.keys[i].user == _ask.user.id) array_delete(_p.keys, i, 1);
		_id = __passkeys_random(16);
		_key = { site: _site, id: __passkeys_to_text(_id), user: _ask.user.id, name: _ask.user.name, secret: __passkeys_to_text(__passkeys_secret()), uses: 0 };
		array_push(_p.keys, _key);
		_point = __passkeys_times(__passkeys_big(__passkeys_from_text(_key.secret)));
		_client = __passkeys_client("webauthn.create", _ask.challenge, _origin);
		// person there, person checked, may be copied, was copied, new key follows
		_data = __passkeys_device_data(_site, 0x5D, 0);
		repeat (16) array_push(_data, 0);      // which model of device: not said
		array_push(_data, 0, 16);
		array_copy(_data, array_length(_data), _id, 0, 16);
		// the public key: {1: 2, 3: -7, -1: 1, -2: x, -3: y}
		array_push(_data, 0xA5, 1, 2, 3, 0x26, 0x20, 1, 0x21);
		__passkeys_cbor_bytes(_data, 2, _point[0]);
		array_push(_data, 0x22);
		__passkeys_cbor_bytes(_data, 2, _point[1]);
		// {"fmt": "none", "attStmt": {}, "authData": ...}
		_out = [0xA3];
		__passkeys_cbor_bytes(_out, 3, __passkeys_utf8("fmt"));
		__passkeys_cbor_bytes(_out, 3, __passkeys_utf8("none"));
		__passkeys_cbor_bytes(_out, 3, __passkeys_utf8("attStmt"));
		array_push(_out, 0xA0);
		__passkeys_cbor_bytes(_out, 3, __passkeys_utf8("authData"));
		__passkeys_cbor_bytes(_out, 2, _data);
		return { response: { id: _key.id, rawId: _key.id, type: "public-key", authenticatorAttachment: "platform", clientExtensionResults: {},
			response: { clientDataJSON: __passkeys_to_text(_client), attestationObject: __passkeys_to_text(_out), transports: ["internal"] } } };
	}
	// signing in: with one of the keys that the server names, or with the newest one of this page
	_site = _ask.rpId;
	_list = _ask[$ "allowCredentials"] ?? [];
	for (i = 0; i < array_length(_list) && _key == undefined; i++) _key = __passkeys_pretend_find(_site, _list[i].id);
	if (array_length(_list) == 0) for (i = 0; i < array_length(_p.keys); i++) if (_p.keys[i].site == _site) _key = _p.keys[i];
	if (_key == undefined) return { error: "none", message: "There is no passkey for this account on this device" };
	_key.uses++;
	_client = __passkeys_client("webauthn.get", _ask.challenge, _origin);
	_data = __passkeys_device_data(_site, 0x1D, 0);
	_signed = variable_clone(_data);
	array_copy(_signed, array_length(_signed), __passkeys_sha256(_client), 0, 32);
	return { response: { id: _key.id, rawId: _key.id, type: "public-key", authenticatorAttachment: "platform", clientExtensionResults: {},
		response: { clientDataJSON: __passkeys_to_text(_client), authenticatorData: __passkeys_to_text(_data), signature: __passkeys_to_text(__passkeys_sign(__passkeys_from_text(_key.secret), _signed)), userHandle: _key.user } } };
}
