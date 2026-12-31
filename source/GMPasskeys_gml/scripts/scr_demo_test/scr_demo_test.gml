// The self-test. The maths is compared with known answers (FIPS 180-4, RFC 6979, and points of the curve worked out in Python).
// The answers of the pretend device go into the log as lines "ANSWER ...": server/check_log.mjs gives them to a real server library.

function t_ok(_ok, _text) {
	with (obj_demo_test) {
		if (_ok) passed++;
		else {
			failed++;
			t_log("FAIL " + stage_name + ": " + _text);
		}
	}
	return _ok;
}

function t_is(_got, _want, _text) {
	return t_ok(typeof(_got) == typeof(_want) || (is_numeric(_got) && is_numeric(_want)) ? (is_array(_want) ? array_equals(_got, _want) : _got == _want) : false, $"{_text}: {_got} instead of {_want}");
}

function t_log(_text) {
	show_debug_message("[GMPasskeys autotest] " + _text);
	with (obj_demo_test) lines += _text + "\n";
}

function t_post(_name, _body) {
	var _m = ds_map_create();
	_m[? "Content-Type"] = "text/plain";
	http_request("save?name=" + _name, "POST", _m, _body);
	ds_map_destroy(_m);
}

function t_hex(_bytes) {
	static _digits = "0123456789abcdef";
	var _s = "", i;
	for (i = 0; i < array_length(_bytes); i++) _s += string_char_at(_digits, (_bytes[i] >> 4) + 1) + string_char_at(_digits, (_bytes[i] & 15) + 1);
	return _s;
}

function t_unhex(_s) {
	static _digits = "0123456789abcdef";
	var _r = [], i;
	for (i = 1; i < string_length(_s); i += 2) array_push(_r, (string_pos(string_char_at(_s, i), _digits) - 1) * 16 + string_pos(string_char_at(_s, i + 1), _digits) - 1);
	return _r;
}

// ------------------------------------------------------------------ the maths

function t_bytes() {
	t_is(__passkeys_to_text([]), "", "nothing");
	t_is(__passkeys_to_text([102]), "Zg", "1 byte");
	t_is(__passkeys_to_text([102, 111]), "Zm8", "2 bytes");
	t_is(__passkeys_to_text([102, 111, 111]), "Zm9v", "3 bytes");
	t_is(__passkeys_to_text([251, 255, 254]), "-__-", "the two special letters");
	t_is(__passkeys_from_text("-__-"), [251, 255, 254], "back");
	t_is(__passkeys_from_text("+//+"), [251, 255, 254], "the older letters");
	t_is(__passkeys_from_text("Zg=="), [102], "with =");
	t_is(__passkeys_from_text(""), [], "an empty text");
	t_is(__passkeys_from_text("a"), undefined, "one letter alone");
	t_is(__passkeys_from_text("Zm 9v"), undefined, "a space");
	t_is(__passkeys_from_text("Zé"), undefined, "a letter that isn't allowed");
	t_is(__passkeys_from_text(5), undefined, "a number");
	var i, _a = [];
	for (i = 0; i < 256; i++) _a[i] = i;
	t_is(__passkeys_from_text(__passkeys_to_text(_a)), _a, "all bytes there and back");
	t_is(__passkeys_utf8("Zoë €"), [90, 111, 195, 171, 32, 226, 130, 172], "UTF-8");
	t_is(array_length(__passkeys_random(40)), 40, "random bytes");
	t_ok(!array_equals(__passkeys_random(16), __passkeys_random(16)), "random bytes differ");
	var _o = [];
	__passkeys_cbor(_o, 0, 23);
	__passkeys_cbor(_o, 0, 24);
	__passkeys_cbor(_o, 2, 300);
	t_is(_o, [23, 24, 24, 0x59, 1, 44], "CBOR numbers");
}

function t_sha() {
	t_is(t_hex(__passkeys_sha256([])), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855", "nothing");
	t_is(t_hex(__passkeys_sha256(__passkeys_utf8("abc"))), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", "abc");
	t_is(t_hex(__passkeys_sha256(array_create(1000, 97))), "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3", "1000 a");
	t_is(t_hex(__passkeys_sha256(array_create(55, 98))), "eb2c86e932179f4ba13fe8715a26124b77d6bad290b9b4c1cc140cf633300c19", "55 b");
	t_is(t_hex(__passkeys_sha256(array_create(56, 98))), "a5fc6e203a4c2b657d0d153885932414b2ffc6a93f0f8bf8b3183315e5a7212c", "56 b");
	t_is(t_hex(__passkeys_sha256(array_create(64, 98))), "a0fab1377f49a759b57f63318262ebe89fabfc990e8e93ceac2984561482b9d4", "64 b");
}

function t_point(_k, _x, _y, _text) {
	var _p = __passkeys_times(__passkeys_big(t_unhex(_k)));
	t_is(t_hex(_p[0]), _x, _text + ", x");
	t_is(t_hex(_p[1]), _y, _text + ", y");
}

function t_curve() {
	static _zero = "000000000000000000000000000000000000000000000000000000000000";
	t_point(_zero + "0001", "6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296", "4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5", "1");
	t_point(_zero + "0002", "7cf27b188d034f7e8a52380304b51ac3c08969e277f21b35a60b48fc47669978", "07775510db8ed040293d9ac69f7430dbba7dade63ce982299e04b79d227873d1", "2");
	t_point(_zero + "0003", "5ecbe4d1a6330a44c8f7ef951d4bf165e6c6b721efada985fb41661bc6e7fd6c", "8734640c4998ff7e374b06ce1a64a2ecd82ab036384fb83d9a79b127a27d5032", "3");
	t_point(_zero + "000f", "f0454dc6971abae7adfb378999888265ae03af92de3a0ef163668c63e59b9d5f", "b5b93ee3592e2d1f4e6594e51f9643e62a3b21ce75b5fa3f47e59cde0d034f36", "15");
	t_point(_zero + "0010", "76a94d138a6b41858b821c629836315fcd28392eff6ca038a5eb4787e1277c6e", "a985fe61341f260e6cb0a1b5e11e87208599a0040fc78baa0e9ddd724b8c5110", "16");
	t_point(_zero + "0011", "47776904c0f1cc3a9c0984b66f75301a5fa68678f0d64af8ba1abce34738a73e", "aa005ee6b5b957286231856577648e8381b2804428d5733f32f787ff71f1fcdc", "17");
	t_point("ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632550", "6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296", "b01cbd1c01e58065711814b583f061e9d431cca994cea1313449bf97c840ae0a", "the largest");
	t_point("8000000000000000000000000000000000000000000000000000000000000000", "77b20a912e6b23135066e911891524bc4efe3560e3e92350b52dec8f375f2b54", "a3dc291825cea3f7f7b10bfcdd038a72df623da1e850e0f1caa801fcd6cc67ff", "2 to the 255");
	t_point("c9afa9d845ba75166b5c215767b1d6934e50c3db36e89b127b8a622b120f6721", "60fed4ba255a9d31c961eb74c6356d68c049b8923b61fa6ce669622e60f29fb6", "7903fe1008b8bc99a41ae9e95628bc64f2f1b20c2d7e9f5177a3c294d4462299", "the key of RFC 6979");
}

function t_signs() {
	var _key = t_unhex("c9afa9d845ba75166b5c215767b1d6934e50c3db36e89b127b8a622b120f6721");
	t_is(t_hex(__passkeys_sign(_key, __passkeys_utf8("sample"), t_unhex("a6e3c57dd01abe90086538398355dd4c3b17aa873382b0f24d6129493d8aad60"))),
		"3046022100efd48b2aacb6a8fd1140dd9cd45e81d69d2c877b56aaf991c34d0ea84eaf3716022100f7cb1c942d657c41d436c7a1b6e29f65f3e900dbb9aff4064dc4ab2f843acda8", "RFC 6979, sample");
	t_is(t_hex(__passkeys_sign(_key, __passkeys_utf8("test"), t_unhex("d16b6ae827f17175e040871a1c7ec3500192c4c92677336ec2537acaee0008e0"))),
		"3045022100f1abb023518351cd71d881567b1ea663ed3efcf6c5132b354f28d3b0b7d383670220019f4113742a2b14bd25926b49c649155f267e60d3814b4c0cc84250e46f0083", "RFC 6979, test");
}

// ------------------------------------------------------------------ the device of the machine

function t_device() {
	passkeys_pretend(false);
	var _i = passkeys_info(), _web = os_browser != browser_not_a_browser;
	t_ok(is_bool(_i.supported) && is_bool(_i.built_in) && is_string(_i.system) && is_string(_i.reason), "what passkeys_info gives");
	t_is(passkeys_supported(), _i.supported, "passkeys_supported");
	t_ok(_i.supported ? _i.reason == "" : _i.reason != "", "a reason when there is nothing: " + _i.reason);
	if (os_type == os_linux && !_web) t_ok(!_i.supported, "Linux has none");
	t_log($"this device: supported {_i.supported}, built in {_i.built_in}, system \"{_i.system}\", reason \"{_i.reason}\"");
	t_ok(!passkeys_busy() && !passkeys_cancel(), "nothing is open");
}

// ------------------------------------------------------------------ the pretend device

function t_question(_kind) {
	return _kind == "create" ? demo_question("create", "Zoë") : demo_question("get");
}

/// Starts something once, and waits for its answer. Returns the answer, or undefined while it isn't there
function t_wait(_start) {
	with (obj_demo_test) {
		if (wait == undefined) {
			wait = { got: undefined, began: current_time, calls: 0 };
			_start(method(wait, function(_r) {
				got = _r;
				calls++;
			}));
			t_ok(wait.got == undefined, "the callback comes later, not at once");
		}
		if (wait.got == undefined) {
			if (current_time - wait.began < 20000) return undefined;
			wait.got = { ok: false, error: "nothing came", message: "", answer: undefined, json: "" };
		}
		var _r = wait.got;
		wait = undefined;
		return _r;
	}
}

function t_create() {
	if (obj_demo_test.question == undefined) {
		passkeys_pretend_keys("");
		t_ok(passkeys_pretend(true, "yes", 0.05), "the pretend device is on");
		t_ok(passkeys_supported() && passkeys_info().built_in, "now there is a device everywhere");
		obj_demo_test.question = t_question("create");
	}
	var _r = t_wait(function(_then) {
		t_ok(passkeys_create(obj_demo_test.question, _then), "passkeys_create starts");
		t_ok(passkeys_busy(), "busy now");
	});
	if (_r == undefined) return true;
	t_ok(_r.ok && _r.error == "" && !passkeys_busy(), "the answer: " + _r.error + " " + _r.message);
	if (!_r.ok) return;
	var _a = _r.answer, _c = json_parse(t_text(_a.response.clientDataJSON)), _o = __passkeys_from_text(_a.response.attestationObject);
	t_is(_a.type, "public-key", "type");
	t_is(_a.id, _a.rawId, "id and rawId");
	t_is(array_length(__passkeys_from_text(_a.id)), 16, "16 bytes of id");
	t_is(_c.type, "webauthn.create", "what was signed for");
	t_is(_c.challenge, obj_demo_test.question.challenge, "the challenge of the server");
	t_is(_c.origin, "https://example.com", "the page");
	t_is(json_parse(_r.json).id, _a.id, "the text for the server");
	t_is(array_length(_o), 178, "length of the attestation");
	obj_demo_test.first = _a.id;
	t_log("ANSWER " + json_stringify({ kind: "create", challenge: obj_demo_test.question.challenge, answer: _a }));
	obj_demo_test.question = undefined;
}

function t_text(_s) {
	var _b = __passkeys_from_text(_s), _n = array_length(_b), _u = buffer_create(_n + 1, buffer_fixed, 1), i, _r;
	for (i = 0; i < _n; i++) buffer_write(_u, buffer_u8, _b[i]);
	buffer_write(_u, buffer_u8, 0);
	buffer_seek(_u, buffer_seek_start, 0);
	_r = buffer_read(_u, buffer_string);
	buffer_delete(_u);
	return _r;
}

function t_sign_in() {
	if (obj_demo_test.question == undefined) {
		obj_demo_test.question = t_question("get");
		if (obj_demo_test.turn == 1) obj_demo_test.question.allowCredentials = [{ id: "AAAA", type: "public-key" }, { id: obj_demo_test.first, type: "public-key" }];
	}
	var _r = t_wait(function(_then) { t_ok(passkeys_sign_in(obj_demo_test.turn == 2 ? json_stringify({ publicKey: obj_demo_test.question }) : obj_demo_test.question, _then, obj_demo_test.turn == 2 ? "android:apk-key-hash:abc" : ""), "passkeys_sign_in starts"); });
	if (_r == undefined) return true;
	if (t_ok(_r.ok, "the answer: " + _r.error + " " + _r.message)) {
		var _a = _r.answer, _c = json_parse(t_text(_a.response.clientDataJSON));
		t_is(_a.id, obj_demo_test.first, "the same passkey");
		t_is(_c.type, "webauthn.get", "what was signed for");
		t_is(_c.challenge, obj_demo_test.question.challenge, "the challenge");
		t_is(_c.origin, obj_demo_test.turn == 2 ? "android:apk-key-hash:abc" : "https://example.com", "the page or the app");
		t_is(array_length(__passkeys_from_text(_a.response.authenticatorData)), 37, "37 bytes about the device");
		t_is(t_text(_a.response.userHandle), "Zoë", "whose passkey");
		if (obj_demo_test.turn < 2) t_log("ANSWER " + json_stringify({ kind: "get", challenge: obj_demo_test.question.challenge, answer: _a }));
	}
	obj_demo_test.question = undefined;
	obj_demo_test.turn++;
	return obj_demo_test.turn < 3;
}

function t_errors() {
	static _want = ["cancelled", "timeout", "exists", "none", "cancelled", "failed", "busy"];
	var _r = t_wait(function(_then) {
		var _q = t_question(obj_demo_test.turn == 2 || obj_demo_test.turn == 5 ? "create" : "get");
		passkeys_pretend(true, obj_demo_test.turn == 0 ? "no" : (obj_demo_test.turn == 1 ? "timeout" : "yes"), 0.05);
		if (obj_demo_test.turn == 2) _q.excludeCredentials = [{ id: obj_demo_test.first, type: "public-key" }];
		if (obj_demo_test.turn == 3) _q.rpId = "other.example";
		if (obj_demo_test.turn == 5) _q.pubKeyCredParams = [{ type: "public-key", alg: -257 }];
		if (obj_demo_test.turn == 6) {
			// a second question while the first one is open
			passkeys_pretend(true, "yes", 0.3);
			passkeys_sign_in(_q, function(_r) { obj_demo_test.second = _r.ok; });
			t_ok(!passkeys_sign_in(_q, _then), "the second one doesn't start");
			return;
		}
		if (obj_demo_test.turn == 4) passkeys_pretend(true, "yes", 5);      // long enough to be cancelled
		if (obj_demo_test.turn == 2 || obj_demo_test.turn == 5) passkeys_create(_q, _then);
		else passkeys_sign_in(_q, _then);
		if (obj_demo_test.turn == 4) call_later(1, time_source_units_frames, function() { t_ok(passkeys_cancel(), "passkeys_cancel"); });
	});
	if (_r == undefined) return true;
	t_ok(!_r.ok && _r.json == "" && _r.answer == undefined && _r.message != "", $"error {obj_demo_test.turn} is empty and has a message");
	t_is(_r.error, _want[obj_demo_test.turn], $"error {obj_demo_test.turn}");
	obj_demo_test.turn++;
	return obj_demo_test.turn < 7;
}

function t_wrong() {
	var _k;
	if (obj_demo_test.bad == undefined && passkeys_busy()) return true;      // the first of the two questions before
	if (obj_demo_test.bad == undefined) {
		t_ok(obj_demo_test.second == undefined || obj_demo_test.second == true, "the first of two questions was answered");
		t_ok(!passkeys_sign_in(t_question("get"), undefined) && !passkeys_create(t_question("create"), "no function"), "no callback");
		passkeys_pretend(true, "yes", 0);
		obj_demo_test.bad = [["get", undefined], ["get", 5], ["get", ""], ["get", "{not json"], ["get", {}], ["get", { challenge: "AAAA" }], ["get", { challenge: "", rpId: "x" }], ["get", { challenge: "a*", rpId: "x" }], ["get", { challenge: 4, rpId: "x" }], ["get", { challenge: "AAAA", rpId: "" }],
			["get", { challenge: "AAAA", rpId: "x", allowCredentials: 4 }], ["get", { challenge: "AAAA", rpId: "x", allowCredentials: [{}] }], ["get", { challenge: "AAAA", rpId: "x", allowCredentials: [{ id: "***" }] }], ["get", [1, 2]]];
		var _drop = ["challenge", "rp", "user", "pubKeyCredParams"], _q, i;
		for (i = 0; i < 4; i++) {
			_q = t_question("create");
			struct_remove(_q, _drop[i]);
			array_push(obj_demo_test.bad, ["create", _q]);
		}
		_q = t_question("create");
		_q.user.id = "";
		array_push(obj_demo_test.bad, ["create", _q]);
		_q = t_question("create");
		_q.user.id = __passkeys_to_text(array_create(65, 1));
		array_push(obj_demo_test.bad, ["create", _q]);
		_q = t_question("create");
		_q.pubKeyCredParams = [{ type: "public-key" }];
		array_push(obj_demo_test.bad, ["create", _q]);
		_q = t_question("create");
		_q.excludeCredentials = [7];
		array_push(obj_demo_test.bad, ["create", _q]);
	}
	var _r = t_wait(function(_then) { t_ok(!(obj_demo_test.bad[obj_demo_test.turn][0] == "create" ? passkeys_create(obj_demo_test.bad[obj_demo_test.turn][1], _then) : passkeys_sign_in(obj_demo_test.bad[obj_demo_test.turn][1], _then)), $"wrong question {obj_demo_test.turn} doesn't start"); });
	if (_r == undefined) return true;
	t_ok(!_r.ok && _r.error == "question" && _r.message != "", $"wrong question {obj_demo_test.turn}: {_r.error}");
	obj_demo_test.turn++;
	return obj_demo_test.turn < array_length(obj_demo_test.bad);
}

function t_keys() {
	static _saved = "";
	static _turn = 0;
	if (_turn == 0) {
		_saved = passkeys_pretend_keys();
		_turn = 1;
		t_is(array_length(json_parse(_saved)), 1, "one passkey is kept");
		t_is(passkeys_pretend_keys("rubbish"), "[]", "rubbish");
		t_is(passkeys_pretend_keys("[1,{},{\"site\":\"x\",\"id\":\"a\",\"user\":\"b\",\"secret\":\"AAAA\"}]"), "[]", "damaged keys");
		t_is(passkeys_pretend_keys("{}"), "[]", "a struct");
		passkeys_pretend_keys(_saved);
	}
	var _r = t_wait(function(_then) { passkeys_sign_in(t_question("get"), _then); });
	if (_r == undefined) return true;
	t_ok(_r.ok && _r.answer.id == obj_demo_test.first, "the passkey works again");
	passkeys_pretend_keys("");
	passkeys_pretend(false);
}

function t_speed() {
	var _t = get_timer(), i;
	for (i = 0; i < 5; i++) __passkeys_pretend_answer("create", t_question("create"), "https://example.com");
	t_log($"speed: making a passkey with the pretend device {string_format((get_timer() - _t) / 5000, 0, 1)} ms");
	_t = get_timer();
	for (i = 0; i < 5; i++) __passkeys_pretend_answer("get", t_question("get"), "https://example.com");
	t_log($"speed: signing in with it {string_format((get_timer() - _t) / 5000, 0, 1)} ms");
	_t = get_timer();
	for (i = 0; i < 1000; i++) passkeys_busy();
	t_log($"speed: 1000 times passkeys_busy {string_format((get_timer() - _t) / 1000, 0, 2)} ms");
	_t = get_timer();
	for (i = 0; i < 20; i++) passkeys_info();
	t_log($"speed: passkeys_info {string_format((get_timer() - _t) / 20000, 0, 3)} ms");
	passkeys_pretend_keys("");
	t_ok(true, "speed");
}
