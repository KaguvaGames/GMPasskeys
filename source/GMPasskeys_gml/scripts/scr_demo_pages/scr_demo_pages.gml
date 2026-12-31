// The pages of the demo, one for each thing that GMPasskeys does

function demo_pages() {
	return [
		{ name: "The vault", about: "A robot opens a vault with a touch. The showcase", make: function() { return new DemoVault(); } },
		{ name: "An account", about: "Make a passkey and sign in with it, step by step, with the example server", make: function() { return new DemoAccount(); } },
		{ name: "This device", about: "What it can do, and what to write on your button", make: function() { return new DemoDevice(); } },
		{ name: "When it goes wrong", about: "Every error, and what a game says then", make: function() { return new DemoErrors(); } },
	];
}

/// Buttons under each other. Returns the one that was tapped, or -1
function demo_list(_x, _y, _w, _size, _names, _on = []) {
	var _r = -1;
	for (var i = 0; i < array_length(_names); i++) if (demo_button(_x, _y + i * _size * 2.5, _w, _size * 2.1, _names[i], _size, undefined, i < array_length(_on) ? _on[i] : true)) _r = i;
	return _r;
}

// ------------------------------------------------------------------ an account

/// Talks with server/server.mjs. The answer comes to _then as a struct with ok, or with message
function demo_ask(_page, _body, _then) {
	static _waits = {};
	static _made = false;
	if (!_made) {
		_made = true;
		instance_create_depth(0, 0, 0, obj_demo_http).waits = _waits;
	}
	var _m = ds_map_create(), _n, _base = demo_switch("server");
	if (_base == "") _base = os_browser == browser_not_a_browser ? "http://localhost:8787" : "";
	_m[? "Content-Type"] = "application/json";
	_n = http_request((_base == "" ? "" : _base + "/") + _page, "POST", _m, json_stringify(_body));
	ds_map_destroy(_m);
	_waits[$ $"r{_n}"] = _then;
}

function DemoAccount() constructor {
	static names = ["Bolt", "Mila", "Captain Biscuit", "Zoë", "Fennel"];
	who = 0;
	number = irandom(8999) + 1000;
	pretend = true;
	server = undefined;       // is the example server there? undefined: not known yet
	session = "";
	ticket = "";
	kind = "";
	lines = [];
	was = __passkeys_pretend().on;
	passkeys_pretend(true, "yes", 0.8);

	static finish = function() {
		passkeys_cancel();
		passkeys_pretend(was);
	};
	static say = function(_text, _colour = #a9bccb) {
		array_push(lines, [_text, _colour]);
		show_debug_message("GMPasskeys demo: " + _text);
	};
	static name = function() { return $"{names[who]} {number}"; };
	static step = function(_dt) {};
	static show = function(_k) {
		if (_k == 5) press(1);
		if (_k == 70) lines = array_length(lines) > 0 ? lines : [["", 0]];
	};

	demo_ask("me", {}, method(self, function(_r) {
		server = _r[$ "message"] == "Sign in first";
		say(server ? "The example server is there: it asks and checks." : "The example server isn't running, so the question is made here and nobody checks the answer. Start it: node server.mjs", server ? #9fe0a8 : #ffd479);
	}));

	/// 1. the question
	static start = function(_kind) {
		kind = _kind;
		lines = [];
		if (server != true) {
			say("1. The question (in your game it comes from the server)");
			question(demo_question(kind == "create" ? "create" : "get", name()));
			return;
		}
		say("1. Asking the server");
		demo_ask($"passkeys/{kind}/question", kind == "create" ? { name: name() } : {}, method(self, function(_r) {
			if (_r[$ "ok"] != true) return say("The server says: " + (_r[$ "message"] ?? "nothing"), #ff9a8a);
			ticket = _r.ticket;
			question(_r.question);
		}));
	};

	/// 2. the device
	static question = function(_q) {
		say("    challenge " + string_copy(_q.challenge, 1, 24) + "...", #71889b);
		say("2. The device asks the person");
		var _then = method(self, answer), _origin = server == true && demo_switch("server") == "" ? "http://localhost:8787" : "";
		if (kind == "create") passkeys_create(_q, _then, _origin);
		else passkeys_sign_in(_q, _then, _origin);
	};

	/// 3. the answer
	static answer = function(_r) {
		if (!_r.ok) return say($"    {_r.error}: {_r.message}", #ff9a8a);
		say($"    passkey {string_copy(_r.answer.id, 1, 22)}, {string_length(_r.json)} letters of answer", #71889b);
		if (server != true) return say(kind == "create" ? "3. Now the server would keep the public key" : "3. Now the server would check the signature", #9fe0a8);
		say("3. The server checks");
		demo_ask($"passkeys/{kind}/answer", { ticket: ticket, answer: _r.answer }, method(self, function(_a) {
			if (_a[$ "ok"] != true) return say("The server says: " + (_a[$ "message"] ?? "nothing"), #ff9a8a);
			session = _a.session;
			say($"Hello, {_a.name}! You are signed in.", #9fe0a8);
		}));
	};

	static press = function(_r) {
		if (_r == 0) {
			who = (who + 1) mod array_length(names);
			number = irandom(8999) + 1000;
		}
		if (_r == 1) start("create");
		if (_r == 2) start("sign-in");
		if (_r == 3) passkeys_cancel();
		if (_r == 4) {
			pretend = !pretend;
			passkeys_pretend(pretend, "yes", 0.8);
			if (!pretend && !passkeys_supported()) say(passkeys_info().reason, #ffd479);
		}
	};

	static draw = function(_x, _y, _w, _h, _size) {
		var _tall = _h > _w, _cw = _tall ? _w : _size * 16, _busy = passkeys_busy(), _tx = _tall ? _x : _x + _cw + _size, _ty = _tall ? _y + _size * 13.2 : _y, _tw = _tall ? _w : _w - _cw - _size, _th = _y + _h - _ty, _at, i;
		press(demo_list(_x, _y, _cw, _size, ["Name: " + name(), "Make a passkey", "Sign in", "Cancel", pretend ? "Pretend device: on" : "Pretend device: off"], [!_busy, !_busy, !_busy, _busy, !_busy]));
		demo_plate(_tx, _ty, _tw, _th);
		_at = _ty + _size;
		for (i = 0; i < array_length(lines) && _at < _ty + _th - _size * 1.5; i++) _at += demo_text(_tx + _size, _at, lines[i][0], _tw - _size * 2, _size * 0.95, lines[i][1]) + _size * 0.25;
		if (!_tall) demo_text(_x, _y + _size * 13.4, pretend ? "The pretend device answers without a window, with real signatures. Good for tests, never for players." : "Your own device is asked. The page of the passkey must fit: see the guide.", _cw, _size * 0.85, #a9bccb);
	};
}

// ------------------------------------------------------------------ this device

function DemoDevice() constructor {
	was = __passkeys_pretend().on;
	passkeys_pretend(false);
	static finish = function() { passkeys_pretend(was); };
	static step = function(_dt) {};
	static show = function(_k) {};

	/// The words for the button of a game
	static words = function(_i) {
		if (!_i.supported) return "";
		if (!_i.built_in) return "Sign in with your phone or a key";
		if (os_type == os_ios) return "Sign in with Face ID or Touch ID";
		if (os_type == os_windows && os_browser == browser_not_a_browser) return "Sign in with Windows Hello";
		return "Sign in with a passkey";
	};

	static draw = function(_x, _y, _w, _h, _size) {
		var _i = passkeys_info(), _at = _y + _size * 0.6, _big = _size * 1.2, _t = words(_i);
		demo_plate(_x, _y, _w, _h);
		var _rows = [["supported", _i.supported ? "yes" : "no"], ["built_in", _i.built_in ? "yes: finger, face or PIN of this device" : "no: a phone nearby or a security key"], ["system", _i.system == "" ? "-" : _i.system], ["reason", _i.reason == "" ? "-" : _i.reason]];
		for (var i = 0; i < 4; i++) {
			demo_text(_x + _size, _at, _rows[i][0], _w, _big, #ffd479);
			_at += max(_big * 1.3, demo_text(_x + _size * 8.5, _at, _rows[i][1], _w - _size * 9.5, _big, c_white)) + _size * 0.5;
		}
		_at += _size;
		_at += demo_text(_x + _size, _at, _t == "" ? "Here your game shows no button for passkeys, only its other ways to sign in." : "A button for your game on this device:", _w - _size * 2, _size, #a9bccb) + _size * 0.6;
		if (_t != "") demo_plate(_x + _size, _at, min(_w - _size * 2, _size * 20), _size * 2.6, #2f6fb8, 1);
		if (_t != "") demo_text(_x + _size * 2, _at + _size * 0.65, _t, _w * 2, min(_size, (_w - _size * 4) * 44 / string_width(_t)));
	};
}

// ------------------------------------------------------------------ errors

function DemoErrors() constructor {
	static kinds = [["cancelled", "Never mind. Try again when you like."], ["timeout", "That took too long. Once more?"], ["none", "No passkey for this game here. Make an account, or use the device where you made it."], ["exists", "This device has your passkey already: just sign in."],
		["unsupported", "This device has no passkeys. Sign in another way."], ["domain", "For you, not for the player: the page of the passkey and the app don't belong together."], ["busy", "One window at a time."], ["failed", "It didn't work. Try again."]];
	was = __passkeys_pretend().on;
	now = -1;
	got = undefined;
	static finish = function() {
		passkeys_cancel();
		passkeys_pretend(was);
	};
	static step = function(_dt) {};
	static show = function(_k) { if (_k == 5) press(2); };
	static press = function(_i) {
		if (_i < 0 || passkeys_busy()) return;
		now = _i;
		got = undefined;
		passkeys_pretend(true, kinds[_i][0], 0.4);
		passkeys_sign_in(demo_question("get"), function(_r) { got = _r; });
	};
	static draw = function(_x, _y, _w, _h, _size) {
		var _tall = _h > _w, _cw = _tall ? _w : _size * 12, _names = [], i, _tx = _tall ? _x : _x + _cw + _size, _ty = _tall ? _y + _size * 20.6 : _y, _tw = _tall ? _w : _w - _cw - _size, _at;
		for (i = 0; i < 8; i++) _names[i] = kinds[i][0];
		press(demo_list(_x, _y, _cw, _size, _names));
		demo_plate(_tx, _ty, _tw, _y + _h - _ty);
		_at = _ty + _size;
		if (now < 0) demo_text(_tx + _size, _at, "Pick an error. The pretend device gives it, as a real one would.", _tw - _size * 2, _size, #a9bccb);
		else if (got == undefined) demo_text(_tx + _size, _at, "...", _tw, _size);
		else {
			_at += demo_text(_tx + _size, _at, $"error: \"{got.error}\"", _tw - _size * 2, _size * 1.2, #ffd479) + _size * 0.6;
			_at += demo_text(_tx + _size, _at, "message, for your log: " + got.message, _tw - _size * 2, _size * 0.85, #a9bccb) + _size;
			demo_text(_tx + _size, _at, kinds[now][1], _tw - _size * 2, _size * 1.2);
		}
	};
}
