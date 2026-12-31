// GMPasskeys: sign in with the finger, the face or the PIN of the device, instead of a password.
// https://github.com/KaguvaGames/GMPasskeys
//
// Your server asks, the device answers, your server checks. passkeys_create makes a passkey for a new account, passkeys_sign_in uses it.
// Both take the question of the server as it is, and give an answer that goes back to the server as it is.

#macro PASSKEYS_VERSION "1.0.0"

// ------------------------------------------------------------------ what this device can do

/// @func passkeys_supported()
/// @desc Can this device and this build use passkeys? False on Linux, on old systems, and in browsers on pages without https.
/// @returns {Bool}
function passkeys_supported() { return __passkeys().native.supported || __passkeys_pretend().on; }

/// @func passkeys_info()
/// @desc What there is on this device, for example to write "Use Face ID" or "Use your phone" on a button.
/// @returns {Struct} { supported, built_in, system, reason }. built_in: the device itself can keep passkeys and check the person (finger, face, PIN); system: what answers, such as "Windows Hello"; reason: why it isn't supported, or ""
function passkeys_info() {
	var _n = __passkeys_native();
	__passkeys().native = _n;
	if (__passkeys_pretend().on) return { supported: true, built_in: true, system: "pretend device", reason: "" };
	return { supported: _n.supported, built_in: _n.built_in, system: _n.system, reason: _n.reason };
}

// ------------------------------------------------------------------ passkeys

/// @func passkeys_create(question, callback, [origin])
/// @desc Makes a passkey for an account. The system shows its own window and asks the person; the game goes on meanwhile.
/// @param {Struct,String} question What your server gives, "PublicKeyCredentialCreationOptions" in its JSON form: the text, or the struct from json_parse.
/// @param {Function} callback Called once with { ok, error, message, answer, json }: json is the text for your server, answer the same as a struct. error is "" or one of the words in the guide.
/// @param {String} [origin] Only for Windows and the pretend device: the address that the answer names. "https://" and the page of the passkey when left out.
/// @returns {Bool} true when the window comes, false when something was wrong at once. The callback is called in both cases.
function passkeys_create(_question, _callback, _origin = "") { return __passkeys_start("create", _question, _callback, _origin); }

/// @func passkeys_sign_in(question, callback, [origin])
/// @desc Signs in with a passkey that was made before. If the server names no passkeys, the person picks one of those the device has for your page, so nobody has to type a name.
/// @param {Struct,String} question What your server gives, "PublicKeyCredentialRequestOptions" in its JSON form.
/// @param {Function} callback Called once, as with passkeys_create.
/// @param {String} [origin] As with passkeys_create.
/// @returns {Bool} true when the window comes
function passkeys_sign_in(_question, _callback, _origin = "") { return __passkeys_start("get", _question, _callback, _origin); }

/// @func passkeys_cancel()
/// @desc Closes the window of the system, if one is open. The callback then gets the error "cancelled".
/// @returns {Bool} was there one?
function passkeys_cancel() {
	var _p = __passkeys();
	if (_p.now == undefined) return false;
	if (_p.now.pretend) __passkeys_done({ error: "cancelled", message: "The game cancelled it" });
	else __passkeys_native_cancel();
	return true;
}

/// @func passkeys_busy()
/// @desc Is a window open, or an answer on its way? Only one at a time is possible.
/// @returns {Bool}
function passkeys_busy() { return __passkeys().now != undefined; }

// ------------------------------------------------------------------ the pretend device

/// @func passkeys_pretend(on, [answer], [wait])
/// @desc For tests: a device made of GML that answers without any window, with real keys and signatures that a server accepts. It works on every platform, also on Linux, and needs no web page. Never leave it on for players: it asks nobody.
/// @param {Bool} on Use it?
/// @param {String} [answer] "yes": the person agrees. "no": the person closes the window. Or an error that it shall give, such as "timeout".
/// @param {Real} [wait] Seconds until it answers.
/// @returns {Bool} is it on now?
function passkeys_pretend(_on, _answer = "yes", _wait = 0.6) {
	var _p = __passkeys_pretend();
	_p.on = _on ? true : false;
	_p.answer = is_string(_answer) ? _answer : "yes";
	_p.wait = is_real(_wait) ? clamp(_wait, 0, 600) : 0.6;
	return _p.on;
}

/// @func passkeys_pretend_keys([keys])
/// @desc The passkeys of the pretend device, to keep them between two starts of your game, or to begin with none.
/// @param {String} [keys] A text that this function gave before; "" forgets all. Leave it out to only read.
/// @returns {String} all passkeys as a text. The secret parts are in it: for tests only
function passkeys_pretend_keys(_keys = undefined) {
	var _p = __passkeys_pretend(), _new, i, _k;
	if (is_string(_keys)) {
		_new = [];
		if (_keys != "") {
			try { _new = json_parse(_keys); } catch (_e) { _new = []; }
		}
		_p.keys = [];
		if (is_array(_new)) for (i = 0; i < array_length(_new); i++) {
			_k = _new[i];
			if (is_struct(_k) && is_string(_k[$ "site"]) && is_string(_k[$ "id"]) && is_string(_k[$ "user"]) && is_string(_k[$ "secret"]) && array_length(__passkeys_from_text(_k.secret) ?? []) == 32) array_push(_p.keys, { site: _k.site, id: _k.id, user: _k.user, name: is_string(_k[$ "name"]) ? _k.name : "", secret: _k.secret, uses: 0 });
		}
	}
	return json_stringify(_p.keys);
}

// ------------------------------------------------------------------ inside

/// @ignore The state: { native, now }
function __passkeys() {
	static _p = undefined;
	if (_p == undefined) _p = { native: __passkeys_native(), now: undefined, timer: undefined };
	return _p;
}

/// @ignore Asks the system. In a browser "built_in" is known only a moment after the start, and Windows Hello can be set up while the game runs
function __passkeys_native() {
	var _s = __passkeys_native_info(), _n = undefined;
	if (is_string(_s) && _s != "") {
		try { _n = json_parse(_s); } catch (_e) { _n = undefined; }
	}
	if (!is_struct(_n)) _n = { supported: false, built_in: false, system: "", reason: "GMPasskeys has nothing for this platform" };
	_n.supported = bool(_n.supported);
	_n.built_in = bool(_n.built_in);
	return _n;
}

/// @ignore Says what is wrong with the question of a server, or ""
function __passkeys_wrong(_kind, _q) {
	if (!is_struct(_q)) return "The question isn't a struct or a JSON text";
	if (!is_string(_q[$ "challenge"]) || array_length(__passkeys_from_text(_q.challenge) ?? []) == 0) return "The question has no \"challenge\" in base64url";
	var _list, i;
	if (_kind == "create") {
		if (!is_struct(_q[$ "rp"]) || !is_string(_q.rp[$ "id"]) || _q.rp.id == "") return "The question has no \"rp\" with an \"id\", the page of the passkey";
		if (!is_struct(_q[$ "user"]) || !is_string(_q.user[$ "id"]) || !is_string(_q.user[$ "name"])) return "The question has no \"user\" with \"id\" and \"name\"";
		i = array_length(__passkeys_from_text(_q.user.id) ?? []);
		if (i < 1 || i > 64) return "The \"id\" of the user must be 1 to 64 bytes in base64url";
		if (!is_array(_q[$ "pubKeyCredParams"]) || array_length(_q.pubKeyCredParams) == 0) return "The question has no \"pubKeyCredParams\"";
		for (i = 0; i < array_length(_q.pubKeyCredParams); i++) if (!is_struct(_q.pubKeyCredParams[i]) || !is_numeric(_q.pubKeyCredParams[i][$ "alg"])) return "A kind of key in \"pubKeyCredParams\" has no \"alg\"";
	} else if (!is_string(_q[$ "rpId"]) || _q.rpId == "") return "The question has no \"rpId\", the page of the passkey";
	_list = _q[$ (_kind == "create" ? "excludeCredentials" : "allowCredentials")];
	if (_list != undefined) {
		if (!is_array(_list)) return "The list of passkeys isn't a list";
		for (i = 0; i < array_length(_list); i++) if (!is_struct(_list[i]) || !is_string(_list[i][$ "id"]) || __passkeys_from_text(_list[i].id) == undefined) return "A passkey in the list has no \"id\" in base64url";
	}
	return "";
}

/// @ignore The question as lines "word=value", for the systems that don't read JSON
function __passkeys_lines(_kind, _q, _origin) {
	var _s = "", i, _list, _pick = _q[$ "authenticatorSelection"] ?? {}, _clean = function(_v) { return string_replace_all(string_replace_all(string(_v), "\n", " "), "\r", " "); };
	_s += $"site={_clean(_kind == "create" ? _q.rp.id : _q.rpId)}\norigin={_clean(_origin)}\nchallenge={_q.challenge}\n";
	_s += $"client={__passkeys_to_text(__passkeys_client(_kind == "create" ? "webauthn.create" : "webauthn.get", _q.challenge, _origin))}\n";
	if (is_numeric(_q[$ "timeout"])) _s += $"timeout={round(clamp(_q.timeout, 1000, 3600000))}\n";
	if (_kind == "create") {
		_s += $"site_name={_clean(_q.rp[$ "name"] ?? _q.rp.id)}\nuser={_q.user.id}\nuser_name={_clean(_q.user.name)}\nuser_shown={_clean(_q.user[$ "displayName"] ?? _q.user.name)}\nattestation={_clean(_q[$ "attestation"] ?? "none")}\n";
		_s += $"check={_clean(_pick[$ "userVerification"] ?? "preferred")}\nresident={_clean(_pick[$ "residentKey"] ?? ((_pick[$ "requireResidentKey"] ?? false) ? "required" : "discouraged"))}\nplace={_clean(_pick[$ "authenticatorAttachment"] ?? "")}\n";
		for (i = 0; i < array_length(_q.pubKeyCredParams); i++) _s += $"kind={round(_q.pubKeyCredParams[i].alg)}\n";
		_list = _q[$ "excludeCredentials"] ?? [];
	} else {
		_s += $"check={_clean(_q[$ "userVerification"] ?? "preferred")}\n";
		_list = _q[$ "allowCredentials"] ?? [];
	}
	for (i = 0; i < array_length(_list); i++) _s += $"key={_list[i].id}\n";
	return _s;
}

/// @ignore
function __passkeys_start(_kind, _question, _callback, _origin) {
	var _p = __passkeys(), _q = _question, _wrong, _json, _error = "", _message = "", _site;
	if (!is_method(_callback) && !(is_numeric(_callback) && script_exists(_callback))) {
		show_debug_message("GMPasskeys: the callback isn't a function");
		return false;
	}
	if (is_string(_q)) {
		try { _q = json_parse(_q); } catch (_e) { _q = undefined; }
	}
	// some servers wrap the question
	if (is_struct(_q) && is_struct(_q[$ "publicKey"])) _q = _q.publicKey;
	if (_p.now != undefined) {
		_error = "busy";
		_message = "Another window is still open";
	} else {
		_message = __passkeys_wrong(_kind, _q);
		if (_message != "") _error = "question";
		else if (!passkeys_supported()) {
			_error = "unsupported";
			_message = _p.native.reason;
		}
	}
	if (_error != "") {
		// also a mistake is answered later, never before this function returns
		var _wait = { callback: _callback, result: __passkeys_result({ error: _error, message: _message }) };
		call_later(1, time_source_units_frames, method(_wait, function() { callback(result); }));
		return false;
	}
	_site = _kind == "create" ? _q.rp.id : _q.rpId;
	if (!is_string(_origin) || _origin == "") _origin = "https://" + _site;
	_p.now = { kind: _kind, callback: _callback, pretend: __passkeys_pretend().on, question: _q, origin: _origin, began: current_time };
	if (!_p.now.pretend) __passkeys_native_start(_kind, json_stringify(_q), __passkeys_lines(_kind, _q, _origin));
	if (_p.timer == undefined) _p.timer = time_source_create(time_source_global, 1, time_source_units_frames, __passkeys_look, [], -1);
	time_source_start(_p.timer);
	return true;
}

/// @ignore Is the answer there? Runs once in each frame while a window is open
function __passkeys_look() {
	var _p = __passkeys(), _now = _p.now, _s, _r = undefined;
	if (_now == undefined) {
		time_source_stop(_p.timer);
		return;
	}
	if (_now.pretend) {
		if (current_time - _now.began >= __passkeys_pretend().wait * 1000) __passkeys_done(__passkeys_pretend_answer(_now.kind, _now.question, _now.origin));
		return;
	}
	_s = __passkeys_native_look();
	if (!is_string(_s) || _s == "") return;
	try { _r = json_parse(_s); } catch (_e) { _r = undefined; }
	__passkeys_done(is_struct(_r) ? _r : { error: "failed", message: "The system gave an answer that can't be read" });
}

/// @ignore
function __passkeys_result(_r) {
	var _answer = _r[$ "response"];
	if (is_struct(_answer)) return { ok: true, error: "", message: "", answer: _answer, json: json_stringify(_answer) };
	return { ok: false, error: _r[$ "error"] ?? "failed", message: _r[$ "message"] ?? "", answer: undefined, json: "" };
}

/// @ignore
function __passkeys_done(_r) {
	var _p = __passkeys(), _callback = _p.now.callback;
	_p.now = undefined;
	time_source_stop(_p.timer);
	_callback(__passkeys_result(_r));
}
