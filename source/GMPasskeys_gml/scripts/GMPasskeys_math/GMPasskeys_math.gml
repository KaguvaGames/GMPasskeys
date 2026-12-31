// What the pretend device needs to answer like a real one: base64url, SHA-256, CBOR, and signatures on the curve P-256 (ECDSA).
// Only the pretend device signs with this. Real passkeys never leave the device, and the system signs with them. This code is slow and not
// safe against somebody who measures its time, so don't use it to protect anything.

// ------------------------------------------------------------------ bytes

/// @ignore Bytes of an array as base64url, the form that all passkey messages use
function __passkeys_to_text(_bytes) {
	var _n = array_length(_bytes), _b = buffer_create(max(1, _n), buffer_fixed, 1), i, _s;
	for (i = 0; i < _n; i++) buffer_write(_b, buffer_u8, _bytes[i]);
	_s = _n > 0 ? buffer_base64_encode(_b, 0, _n) : "";
	buffer_delete(_b);
	return string_replace_all(string_replace_all(string_replace_all(_s, "+", "-"), "/", "_"), "=", "");
}

/// @ignore The bytes of a base64url (or base64) text, or undefined when it isn't one
function __passkeys_from_text(_s) {
	if (!is_string(_s)) return undefined;
	var _n = string_length(_s), _out = [], _bits = 0, _have = 0, i, _c, _v;
	while (_n > 0 && string_char_at(_s, _n) == "=") _n--;
	if (_n mod 4 == 1) return undefined;
	for (i = 1; i <= _n; i++) {
		_c = string_ord_at(_s, i);
		if (_c >= 65 && _c <= 90) _v = _c - 65;
		else if (_c >= 97 && _c <= 122) _v = _c - 71;
		else if (_c >= 48 && _c <= 57) _v = _c + 4;
		else if (_c == 45 || _c == 43) _v = 62;
		else if (_c == 95 || _c == 47) _v = 63;
		else return undefined;
		_bits = (_bits << 6) | _v;
		_have += 6;
		if (_have >= 8) {
			_have -= 8;
			array_push(_out, real((_bits >> _have) & 255));      // real(): in browsers a shifted number is of another kind
			_bits = _bits & ((1 << _have) - 1);
		}
	}
	return _out;
}

/// @ignore The bytes of a text in UTF-8
function __passkeys_utf8(_s) {
	var _n = string_byte_length(_s), _b = buffer_create(_n + 1, buffer_grow, 1), _out, i;
	buffer_write(_b, buffer_text, _s);
	_n = buffer_tell(_b);
	_out = array_create(_n, 0);
	for (i = 0; i < _n; i++) _out[i] = buffer_peek(_b, i, buffer_u8);
	buffer_delete(_b);
	return _out;
}

/// @ignore _n random bytes. Good enough for a pretend device, not for secrets
function __passkeys_random(_n) {
	static _count = 0;
	var _out = [], _h = [], i;
	for (i = 0; i < _n; i++) {
		if (i mod 32 == 0) {
			_count++;
			_h = __passkeys_sha256(__passkeys_utf8($"{date_current_datetime()} {get_timer()} {random(1)} {_count} {current_time}"));
		}
		array_push(_out, _h[i mod 32]);
	}
	return _out;
}

/// @ignore SHA-256 of an array of bytes, as 32 bytes
function __passkeys_sha256(_bytes) {
	static _k = [
		0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
		0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
		0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
		0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
	];
	// 32-bit words are kept as two halves of 16 bits: then no platform can lose a bit, with or without 64-bit numbers
	var _len = array_length(_bytes), _m = array_create((((_len + 8) div 64) + 1) * 64, 0), _total = array_length(_m), i, t, _p, _bits = _len * 8;
	array_copy(_m, 0, _bytes, 0, _len);
	_m[_len] = 128;
	for (i = 0; i < 6; i++) {
		_m[_total - 1 - i] = _bits mod 256;
		_bits = _bits div 256;
	}
	var _hh = [0x6a09, 0xbb67, 0x3c6e, 0xa54f, 0x510e, 0x9b05, 0x1f83, 0x5be0], _hl = [0xe667, 0xae85, 0xf372, 0xf53a, 0x527f, 0x688c, 0xd9ab, 0xcd19], _wh = array_create(64, 0), _wl = array_create(64, 0), _h, _l, _sh, _sl, _th, _tl, _uh, _ul;
	for (_p = 0; _p < _total; _p += 64) {
		for (t = 0; t < 16; t++) {
			_wh[t] = _m[_p + t * 4] * 256 + _m[_p + t * 4 + 1];
			_wl[t] = _m[_p + t * 4 + 2] * 256 + _m[_p + t * 4 + 3];
		}
		for (t = 16; t < 64; t++) {
			// s0 = rotr 7 ^ rotr 18 ^ shr 3,  s1 = rotr 17 ^ rotr 19 ^ shr 10
			_h = _wh[t - 15];
			_l = _wl[t - 15];
			_sh = (((_h >> 7) | (_l << 9)) ^ ((_l >> 2) | (_h << 14)) ^ (_h >> 3)) & 0xFFFF;
			_sl = (((_l >> 7) | (_h << 9)) ^ ((_h >> 2) | (_l << 14)) ^ ((_l >> 3) | (_h << 13))) & 0xFFFF;
			_h = _wh[t - 2];
			_l = _wl[t - 2];
			_th = (((_l >> 1) | (_h << 15)) ^ ((_l >> 3) | (_h << 13)) ^ (_h >> 10)) & 0xFFFF;
			_tl = (((_h >> 1) | (_l << 15)) ^ ((_h >> 3) | (_l << 13)) ^ ((_l >> 10) | (_h << 6))) & 0xFFFF;
			_l = _wl[t - 16] + _sl + _wl[t - 7] + _tl;
			_h = _wh[t - 16] + _sh + _wh[t - 7] + _th + (_l >> 16);
			_wh[t] = _h & 0xFFFF;
			_wl[t] = _l & 0xFFFF;
		}
		var _ah = _hh[0], _al = _hl[0], _bh = _hh[1], _bl = _hl[1], _ch = _hh[2], _cl = _hl[2], _dh = _hh[3], _dl = _hl[3], _eh = _hh[4], _el = _hl[4], _fh = _hh[5], _fl = _hl[5], _gh = _hh[6], _gl = _hl[6], _ih = _hh[7], _il = _hl[7];
		for (t = 0; t < 64; t++) {
			// S1 = rotr 6 ^ 11 ^ 25 of e, ch = e&f ^ ~e&g
			_sh = (((_eh >> 6) | (_el << 10)) ^ ((_eh >> 11) | (_el << 5)) ^ ((_el >> 9) | (_eh << 7))) & 0xFFFF;
			_sl = (((_el >> 6) | (_eh << 10)) ^ ((_el >> 11) | (_eh << 5)) ^ ((_eh >> 9) | (_el << 7))) & 0xFFFF;
			_tl = _il + _sl + ((_el & _fl) ^ ((_el ^ 0xFFFF) & _gl)) + (_k[t] & 0xFFFF) + _wl[t];
			_th = _ih + _sh + ((_eh & _fh) ^ ((_eh ^ 0xFFFF) & _gh)) + ((_k[t] >> 16) & 0xFFFF) + _wh[t] + (_tl >> 16);
			_tl = _tl & 0xFFFF;
			_th = _th & 0xFFFF;
			// S0 = rotr 2 ^ 13 ^ 22 of a, maj
			_sh = (((_ah >> 2) | (_al << 14)) ^ ((_ah >> 13) | (_al << 3)) ^ ((_al >> 6) | (_ah << 10))) & 0xFFFF;
			_sl = (((_al >> 2) | (_ah << 14)) ^ ((_al >> 13) | (_ah << 3)) ^ ((_ah >> 6) | (_al << 10))) & 0xFFFF;
			_ul = _sl + ((_al & _bl) ^ (_al & _cl) ^ (_bl & _cl));
			_uh = _sh + ((_ah & _bh) ^ (_ah & _ch) ^ (_bh & _ch)) + (_ul >> 16);
			_ul = _ul & 0xFFFF;
			_ih = _gh; _il = _gl;
			_gh = _fh; _gl = _fl;
			_fh = _eh; _fl = _el;
			_el = _dl + _tl;
			_eh = (_dh + _th + (_el >> 16)) & 0xFFFF;
			_el = _el & 0xFFFF;
			_dh = _ch; _dl = _cl;
			_ch = _bh; _cl = _bl;
			_bh = _ah; _bl = _al;
			_al = _tl + _ul;
			_ah = (_th + _uh + (_al >> 16)) & 0xFFFF;
			_al = _al & 0xFFFF;
		}
		var _nh = [_ah, _bh, _ch, _dh, _eh, _fh, _gh, _ih], _nl = [_al, _bl, _cl, _dl, _el, _fl, _gl, _il];
		for (i = 0; i < 8; i++) {
			_l = _hl[i] + _nl[i];
			_hh[i] = (_hh[i] + _nh[i] + (_l >> 16)) & 0xFFFF;
			_hl[i] = _l & 0xFFFF;
		}
	}
	var _out = [];
	for (i = 0; i < 8; i++) array_push(_out, _hh[i] >> 8, _hh[i] & 255, _hl[i] >> 8, _hl[i] & 255);
	return _out;
}

// ------------------------------------------------------------------ CBOR, as much of it as passkeys need

/// @ignore Adds a head: _kind 0 number, 1 negative number, 2 bytes, 3 text, 4 list, 5 map
function __passkeys_cbor(_out, _kind, _n) {
	_kind = _kind * 32;
	if (_n < 24) array_push(_out, _kind + _n);
	else if (_n < 256) array_push(_out, _kind + 24, _n);
	else array_push(_out, _kind + 25, _n div 256, _n mod 256);
}

/// @ignore
function __passkeys_cbor_bytes(_out, _kind, _bytes) {
	var _n = array_length(_bytes);
	__passkeys_cbor(_out, _kind, _n);
	array_copy(_out, array_length(_out), _bytes, 0, _n);
}

// ------------------------------------------------------------------ the curve P-256
// A number of 256 bits is an array of 11 parts of 24 bits, the smallest first. Products of parts and their sums stay below 2^53, so
// that a browser's numbers hold them exactly.

/// @ignore 32 bytes, the largest first, as a number
function __passkeys_big(_bytes) {
	var _r = array_create(11, 0), i;
	for (i = 0; i < 32; i++) _r[i div 3] += _bytes[31 - i] * power(256, i mod 3);
	return _r;
}

/// @ignore And back
function __passkeys_big_bytes(_a) {
	var _r = array_create(32, 0), i, _w = [1, 256, 65536];
	for (i = 0; i < 32; i++) _r[31 - i] = (_a[i div 3] div _w[i mod 3]) mod 256;
	return _r;
}

/// @ignore
function __passkeys_big_hex(_s) {
	var _b = [], i;
	for (i = 0; i < 32; i++) array_push(_b, (string_pos(string_char_at(_s, i * 2 + 1), "0123456789abcdef") - 1) * 16 + string_pos(string_char_at(_s, i * 2 + 2), "0123456789abcdef") - 1);
	return __passkeys_big(_b);
}

/// @ignore Is a at least b?
function __passkeys_big_ge(_a, _b) {
	for (var i = 10; i >= 0; i--) if (_a[i] != _b[i]) return _a[i] > _b[i];
	return true;
}

/// @ignore A prime to count with, and what is worked out once for it
function __PasskeysPrime(_hex) constructor {
	m = __passkeys_big_hex(_hex);
	static add = function(_a, _b) {
		var _r = array_create(11, 0), _c = 0, i, _v;
		for (i = 0; i < 11; i++) {
			_v = _a[i] + _b[i] + _c;
			_c = _v >= 16777216 ? 1 : 0;
			_r[i] = _v - _c * 16777216;
		}
		if (__passkeys_big_ge(_r, m)) take(_r);
		return _r;
	};

	/// _r -= m
	static take = function(_r) {
		var _c = 0, i, _v;
		for (i = 0; i < 11; i++) {
			_v = _r[i] - m[i] - _c;
			_c = _v < 0 ? 1 : 0;
			_r[i] = _v + _c * 16777216;
		}
	};

	static sub = function(_a, _b) {
		var _r = array_create(11, 0), _c = 0, i, _v;
		for (i = 0; i < 11; i++) {
			_v = _a[i] - _b[i] - _c;
			_c = _v < 0 ? 1 : 0;
			_r[i] = _v + _c * 16777216;
		}
		if (_c > 0) {
			_c = 0;
			for (i = 0; i < 11; i++) {
				_v = _r[i] + m[i] + _c;
				_c = _v >= 16777216 ? 1 : 0;
				_r[i] = _v - _c * 16777216;
			}
		}
		return _r;
	};

	/// a * b / R modulo m
	static mul = function(_a, _b) {
		var _t = array_create(12, 0), i, k, _q, _v, _c, _ai, _m = m;
		for (i = 0; i < 11; i++) {
			_ai = _a[i];
			_v = _t[0] + _ai * _b[0];
			_q = __passkeys_mul24(_v mod 16777216, inv);
			// two products at a time would pass 2^53 only with parts above 25 bits
			_c = floor((_v + _q * _m[0]) / 16777216);
			for (k = 1; k < 11; k++) {
				_v = _t[k] + _ai * _b[k] + _q * _m[k] + _c;
				_c = floor(_v / 16777216);
				_t[k - 1] = _v - _c * 16777216;
			}
			_v = _t[11] + _c;
			_t[10] = _v mod 16777216;
			_t[11] = _v div 16777216;
		}
		array_resize(_t, 11);
		if (__passkeys_big_ge(_t, _m)) take(_t);
		return _t;
	};

	/// 1 / a, both in Montgomery's form
	static invert = function(_a) {
		var _r = variable_clone(one), _e = variable_clone(m), i, k, _bit;
		_e[0] -= 2;      // both primes end in an odd number above 2
		for (i = 10; i >= 0; i--) for (k = 23; k >= 0; k--) {
			_r = mul(_r, _r);
			_bit = (_e[i] >> k) & 1;
			if (_bit == 1) _r = mul(_r, _a);
		}
		return _r;
	};

	static enter = function(_a) { return mul(_a, square); };
	static leave = function(_a) {
		var _o = array_create(11, 0);
		_o[0] = 1;
		return mul(_a, _o);
	};

	// counting is done in Montgomery's way, R = 2^264: inv = -1/m modulo 2^24
	var i, _x = 1, _v;
	// Newton with small steps, all below 2^53
	for (i = 0; i < 5; i++) {
		_v = __passkeys_mul24(m[0], _x);
		_v = (16777216 + 2 - _v) mod 16777216;
		_x = __passkeys_mul24(_x, _v);
	}
	inv = (16777216 - _x) mod 16777216;
	// R and R*R modulo m, by doubling
	one = array_create(11, 0);
	one[0] = 1;
	repeat (264) one = add(one, one);
	square = variable_clone(one);
	repeat (264) square = add(square, square);
}

/// @ignore a * b modulo 2^24, without passing 2^53
function __passkeys_mul24(_a, _b) {
	var _h = _b div 4096, _l = _b mod 4096;
	return (((_a * _h) mod 4096) * 4096 + _a * _l) mod 16777216;
}

/// @ignore The curve: its prime, its order, and its point
function __passkeys_curve() {
	static _c = undefined;
	if (_c == undefined) {
		_c = { p: new __PasskeysPrime("ffffffff00000001000000000000000000000000ffffffffffffffffffffffff"), n: new __PasskeysPrime("ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551"), g: undefined };
		_c.g = [_c.p.enter(__passkeys_big_hex("6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296")), _c.p.enter(__passkeys_big_hex("4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5")), _c.p.one];
	}
	return _c;
}

/// @ignore Twice a point (x, y, z in Jacobi's form). a = -3
function __passkeys_twice(_p, _a) {
	var _d = _p.mul(_a[2], _a[2]), _g = _p.mul(_a[1], _a[1]), _b = _p.mul(_a[0], _g), _e = _p.mul(_p.sub(_a[0], _d), _p.add(_a[0], _d)), _x, _y, _z, _b4, _g2;
	_e = _p.add(_p.add(_e, _e), _e);
	_b4 = _p.add(_b, _b);
	_b4 = _p.add(_b4, _b4);
	_x = _p.sub(_p.mul(_e, _e), _p.add(_b4, _b4));
	_z = _p.mul(_p.add(_a[1], _a[1]), _a[2]);
	_g2 = _p.mul(_g, _g);
	_g2 = _p.add(_g2, _g2);
	_g2 = _p.add(_g2, _g2);
	_y = _p.sub(_p.mul(_e, _p.sub(_b4, _x)), _p.add(_g2, _g2));
	return [_x, _y, _z];
}

/// @ignore Two different points
function __passkeys_plus(_p, _a, _b) {
	var _z1 = _p.mul(_a[2], _a[2]), _z2 = _p.mul(_b[2], _b[2]), _u1 = _p.mul(_a[0], _z2), _u2 = _p.mul(_b[0], _z1), _s1 = _p.mul(_p.mul(_a[1], _b[2]), _z2), _s2 = _p.mul(_p.mul(_b[1], _a[2]), _z1);
	var _h = _p.sub(_u2, _u1), _r = _p.sub(_s2, _s1), _hh = _p.mul(_h, _h), _hhh = _p.mul(_h, _hh), _v = _p.mul(_u1, _hh), _x = _p.sub(_p.sub(_p.mul(_r, _r), _hhh), _p.add(_v, _v));
	return [_x, _p.sub(_p.mul(_r, _p.sub(_v, _x)), _p.mul(_s1, _hhh)), _p.mul(_p.mul(_a[2], _b[2]), _h)];
}

/// @ignore The point of the curve times _k, as [x, y], two numbers of 32 bytes
function __passkeys_times(_k) {
	var _c = __passkeys_curve(), _p = _c.p, _r = undefined, i, k, _zi, _z2;
	// 4 bits at a time, with 15 points made once
	static _table = undefined;
	if (_table == undefined) {
		_table = [undefined, _c.g, __passkeys_twice(_p, _c.g)];
		for (i = 3; i < 16; i++) array_push(_table, __passkeys_plus(_p, _table[i - 1], _c.g));
	}
	for (i = 10; i >= 0; i--) for (k = 20; k >= 0; k -= 4) {
		if (_r != undefined) repeat (4) _r = __passkeys_twice(_p, _r);
		_zi = (_k[i] >> k) & 15;
		if (_zi > 0) _r = _r == undefined ? _table[_zi] : __passkeys_plus(_p, _r, _table[_zi]);
	}
	_zi = _p.invert(_r[2]);
	_z2 = _p.mul(_zi, _zi);
	return [__passkeys_big_bytes(_p.leave(_p.mul(_r[0], _z2))), __passkeys_big_bytes(_p.leave(_p.mul(_r[1], _p.mul(_z2, _zi))))];
}

/// @ignore 32 random bytes that are a good secret number
function __passkeys_secret() {
	var _n = __passkeys_curve().n, _b, _v;
	repeat (100) {
		_b = __passkeys_random(32);
		_v = __passkeys_big(_b);
		if (!__passkeys_big_ge(_v, _n.m) && _b[31] != 0) return _b;
	}
	return array_create(32, 7);
}

/// @ignore The signature of a message as passkeys give it (ASN.1). _once: the random number, only for tests
function __passkeys_sign(_secret, _message, _once = __passkeys_secret()) {
	var _n = __passkeys_curve().n, _k = __passkeys_big(_once), _r = __passkeys_big(__passkeys_times(_k)[0]), _z = __passkeys_big(__passkeys_sha256(_message)), _s, _out = [], i, _b, _body = [];
	if (__passkeys_big_ge(_r, _n.m)) _n.take(_r);
	if (__passkeys_big_ge(_z, _n.m)) _n.take(_z);
	// s = (z + r * secret) / k
	_s = _n.add(_n.enter(_z), _n.mul(_n.enter(_r), _n.enter(__passkeys_big(_secret))));
	_s = _n.leave(_n.mul(_s, _n.invert(_n.enter(_k))));
	var _two = [__passkeys_big_bytes(_r), __passkeys_big_bytes(_s)];
	for (i = 0; i < 2; i++) {
		_b = _two[i];
		while (array_length(_b) > 1 && _b[0] == 0) array_delete(_b, 0, 1);
		if (_b[0] >= 128) array_insert(_b, 0, 0);
		array_push(_body, 2, array_length(_b));
		array_copy(_body, array_length(_body), _b, 0, array_length(_b));
	}
	array_push(_out, 0x30, array_length(_body));
	array_copy(_out, 2, _body, 0, array_length(_body));
	return _out;
}
