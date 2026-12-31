// The showcase: a robot in front of a vault. The pad asks for his passkey, the device answers, the door opens.
// It uses the pretend device, so it runs everywhere and makes no passkey on your own device.

/// A question as a server would make it. In your game it comes from your server: a question that was made in the game proves nothing
function demo_question(_kind, _name = "Bolt") {
	var _challenge = __passkeys_to_text(__passkeys_random(32));
	if (_kind == "create") return {
		challenge: _challenge, rp: { id: "example.com", name: "The vault" }, user: { id: __passkeys_to_text(__passkeys_utf8(_name)), name: _name, displayName: _name },
		pubKeyCredParams: [{ type: "public-key", alg: -7 }, { type: "public-key", alg: -257 }], authenticatorSelection: { residentKey: "required", userVerification: "preferred" }, timeout: 60000
	};
	return { challenge: _challenge, rpId: "example.com", userVerification: "preferred", timeout: 60000 };
}

function DemoVault() constructor {
	picture = -1;
	clock = 0;
	at = 0;                 // the time of the film
	total = 26;
	run = 0;                // the time since he reached for the pad. 0: he waits
	right = false;          // was the answer right?
	asked = false;
	sharp = obj_demo.film >= 0 ? 1.5 : 0;
	scale = os_type == os_android || os_type == os_ios || os_browser != browser_not_a_browser ? 0.5 : 0.75;
	slow = 0;
	from = [0, 0, 0];
	to = [0, 0, 0];
	zoom = 2;
	was = [passkeys_pretend_keys(), __passkeys_pretend().on];
	static uniforms = {
		u_size: shader_get_uniform(sh_vault, "u_size"), u_from: shader_get_uniform(sh_vault, "u_from"), u_at: shader_get_uniform(sh_vault, "u_at"), u_zoom: shader_get_uniform(sh_vault, "u_zoom"),
		u_clock: shader_get_uniform(sh_vault, "u_clock"), u_door: shader_get_uniform(sh_vault, "u_door"), u_bot: shader_get_uniform(sh_vault, "u_bot")
	};
	passkeys_pretend(true, "yes", 0.2);
	passkeys_create(demo_question("create"), function(_r) {});

	static finish = function() {
		if (surface_exists(picture)) surface_free(picture);
		passkeys_cancel();
		passkeys_pretend_keys(was[0]);
		passkeys_pretend(was[1]);
	};

	static ease = function(_t) {
		_t = clamp(_t, 0, 1);
		return _t * _t * (3 - 2 * _t);
	};

	static touch = function() {
		if (run == 0) run = 0.001;
	};

	/// For the pictures of the pages
	static show = function(_k) {
		touch();
		if (_k == 60) {
			right = true;
			run = 12;
		}
	};

	static again = function() {
		run = 0;
		right = false;
		asked = false;
	};

	static step = function(_dt) {
		clock += _dt;
		at += _dt;
		if (obj_demo.film >= 0 && at > 5.0) touch();
		if (run <= 0) return;
		// the hand is on the pad: ask for the passkey, and wait for the answer
		if (run > 0.9 && !asked) {
			asked = true;
			passkeys_pretend(true, "yes", 1.5);
			passkeys_sign_in(demo_question("get"), function(_r) { right = _r.ok; });
		}
		run += _dt;
		if (!right) run = min(run, 1);
		if (run > 30) run = 30;
	};

	static camera = function() {
		var _tall = display_get_gui_height() > display_get_gui_width(), _k, _t = at, i;
		//            from                  at                      zoom
		static _shots = [
			[0,    -1.15, 1.00, 5.00,   0.00, 1.26, -1.2,   2.25],   // the vault and the robot
			[3.4,  -0.80, 1.10, 4.20,  -0.08, 1.20, -1.2,   2.30],
			[3.41,  0.55, 0.92, 1.95,  -1.02, 0.68,  0.10,  2.15],   // he reaches for the pad
			[6.2,   0.38, 0.98, 1.65,  -1.00, 0.68,  0.12,  2.35],
			[6.21, -0.10, 1.22, 1.32,  -0.86, 0.70,  0.20,  2.35],   // the pad
			[8.3,  -0.18, 1.16, 1.16,  -0.86, 0.68,  0.20,  2.40],
			[8.31, -1.75, 0.80, 2.10,   0.20, 0.95, -1.9,   1.95],   // the light runs
			[11.2, -1.05, 1.00, 1.90,   0.40, 1.35, -2.0,   1.85],
			[11.21, 0.05, 1.75, 0.10,   0.62, 1.60, -2.0,   1.75],   // the wheel and the bolts
			[14.2,  0.20, 1.60, 0.35,   0.62, 1.58, -2.0,   1.70],
			[14.21,-2.05, 1.20, 3.10,   0.25, 1.30, -1.7,   2.25],   // the door
			[18.4, -1.45, 1.35, 3.60,   0.45, 1.30, -1.7,   2.05],
			[18.41, 0.10, 1.42, 1.20,   0.62, 1.40, -2.6,   1.60],   // what is inside
			[21.2,  0.42, 1.36, -0.60,  0.60, 1.30, -3.0,   1.60],
			[21.21,-0.90, 1.05, 3.60,  -0.10, 1.22, -1.2,   1.90],   // he is glad
			[26.0, -1.05, 1.10, 4.30,   0.10, 1.28, -1.2,   1.90]
		];
		var _a = _shots[0], _b = _a;
		if (obj_demo.film < 0) {
			// somebody plays: one view that moves a little with the mouse, and closer as the door opens
			var _mx = clamp(device_mouse_x_to_gui(0) / display_get_gui_width() - 0.5, -0.5, 0.5), _my = clamp(device_mouse_y_to_gui(0) / display_get_gui_height() - 0.5, -0.5, 0.5);
			_k = ease((run - 8) / 4);
			var _f = [lerp(-0.75, -1.30, _k) + _mx * 1.4, 1.30 - _my * 0.6, 4.3], _o = [0.10, 1.22, -1.2];
			for (i = 0; i < 3; i++) {
				from[i] = at < 0.05 ? _f[i] : lerp(from[i], _f[i], 0.08);
				to[i] = _o[i];
			}
			zoom = _tall ? 0.92 : 1.95;
			return;
		}
		for (i = 0; i < array_length(_shots) - 1; i++) if (_t >= _shots[i][0]) {
			_a = _shots[i];
			_b = _shots[i + 1];
		}
		_k = _b[0] > _a[0] ? clamp((_t - _a[0]) / (_b[0] - _a[0]), 0, 1) : 0;
		for (i = 0; i < 3; i++) {
			from[i] = lerp(_a[1 + i], _b[1 + i], _k);
			to[i] = lerp(_a[4 + i], _b[4 + i], _k);
		}
		zoom = lerp(_a[7], _b[7], _k);
	};

	static paint = function(_w, _h, _parts) {
		if (surface_exists(picture) && (surface_get_width(picture) != _w || surface_get_height(picture) != _h)) surface_free(picture);
		if (!surface_exists(picture)) picture = surface_create(_w, _h);
		var _r = run, _hand = ease(_r / 0.85) * (1 - ease((_r - 2.2) / 0.8)), _green = right ? ease((_r - 1) / 0.25) : 0, _open = ease((_r - 7.4) / 3.6), _joy = ease((_r - 11.2) / 0.6), _blink = (clock mod 3.1) < 0.12 ? 0 : 1;
		var _look = 0.12 * sin(clock * 0.9) * (1 - ease(_r)) - 0.10 * _hand + 0.30 * ease((_r - 2) / 1.2) - 0.30 * _joy, _nod = 0.16 * _hand - 0.12 * ease((_r - 2) / 1.2) * (1 - _joy);
		surface_set_target(picture);
		shader_set(sh_vault);
		shader_set_uniform_f(uniforms.u_size, _w, _h);
		shader_set_uniform_f(uniforms.u_from, from[0], from[1], from[2]);
		shader_set_uniform_f(uniforms.u_at, to[0], to[1], to[2]);
		shader_set_uniform_f(uniforms.u_zoom, zoom);
		shader_set_uniform_f(uniforms.u_clock, clock, _blink, _joy, _green);
		shader_set_uniform_f(uniforms.u_door, 0.62 + 0.22 * sin(clock * 3) * (1 - ease(_r)) + 0.38 * ease(_r), right ? clamp((_r - 1.2) / 2.7, 0, 1) : 0, ease((_r - 4.3) / 2.4), _open);
		shader_set_uniform_f(uniforms.u_bot, _hand, _look, _nod, 0);
		// a large picture is drawn in strips: one draw that takes seconds would make the system reset the graphics card
		for (var i = 0; i < _parts; i++) {
			draw_primitive_begin_texture(pr_trianglestrip, -1);
			draw_vertex_texture(0, _h * i / _parts, 0, i / _parts);
			draw_vertex_texture(_w, _h * i / _parts, 1, i / _parts);
			draw_vertex_texture(0, _h * (i + 1) / _parts, 0, (i + 1) / _parts);
			draw_vertex_texture(_w, _h * (i + 1) / _parts, 1, (i + 1) / _parts);
			draw_primitive_end();
			if (_parts > 1) draw_flush();
		}
		shader_reset();
		surface_reset_target();
	};

	static draw = function(_x, _y, _w, _h, _size) {
		var _gw = display_get_gui_width(), _gh = display_get_gui_height(), _k = sharp > 0 ? sharp : scale, _bw = _size * 12, _words;
		// not as sharp when the machine is slow
		if (sharp == 0 && clock > 1) {
			slow = lerp(slow, delta_time / 1000, 0.05);
			if (slow > 24 && scale > 0.25) {
				scale *= 0.85;
				slow = 12;
			}
		}
		camera();
		paint(max(16, round(_gw * _k)), max(16, round(_gh * _k)), sharp > 1 ? 24 : 1);
		gpu_set_texfilter(true);
		gpu_set_blendenable(false);
		draw_surface_stretched(picture, 0, 0, _gw, _gh);
		gpu_set_blendenable(true);
		if (obj_demo.film >= 0) return;
		_words = run == 0 ? "No password. Bolt only touches the pad." : (!right ? "passkeys_sign_in(question, callback);" : (run < 11 ? "The answer is right." : "Welcome back, Bolt!"));
		demo_plate(_x, _y + _h - _size * 4.9, min(_w, string_width(_words) * _size / 44 + _size * 1.4), _size * 1.9, #0b141d, 0.7);
		demo_text(_x + _size * 0.7, _y + _h - _size * 4.6, _words, _w * 2, _size, #ffe2a8);
		if (run == 0) {
			if (demo_button(_x, _y + _h - _size * 2.5, _bw, _size * 2.4, "Touch the pad", _size, true) || keyboard_check_pressed(vk_space) || keyboard_check_pressed(vk_enter)) touch();
		} else if (run > 11 && (demo_button(_x, _y + _h - _size * 2.5, _bw, _size * 2.4, "Close the vault", _size, true) || keyboard_check_pressed(vk_space) || keyboard_check_pressed(vk_enter))) again();
	};
}

// ------------------------------------------------------------------ the film for the README

function demo_film_start() {
	with (obj_demo) {
		window_set_size(1280, 720);
		display_set_gui_size(1280, 720);
		open(0);
	}
}

function demo_film_step() {
	with (obj_demo) if (film > 1 && page.at >= page.total - 0.1) game_end();
}

/// One line in the lower left, that comes and goes
function demo_film_words(_t, _from, _to, _text) {
	var _a = min(clamp((_t - _from) * 3, 0, 1), clamp((_to - _t) * 3, 0, 1));
	if (_a <= 0) return;
	draw_set_halign(fa_left);
	draw_set_valign(fa_top);
	draw_text_transformed_colour(62, 622, _text, 0.92, 0.92, 0, c_black, c_black, c_black, c_black, _a * 0.6);
	draw_text_transformed_colour(60, 619, _text, 0.92, 0.92, 0, c_white, c_white, #ffdf9e, #ffdf9e, _a);
}

function demo_film_draw() {
	with (obj_demo) {
		var _t = page.at, _a = clamp((_t - page.total + 3.4) * 2, 0, 1);
		demo_film_words(_t, 0.4, 3.2, "A vault without a password.");
		demo_film_words(_t, 3.8, 6.1, "Just touch.");
		demo_film_words(_t, 14.6, 18.2, "Nothing to type. Nothing to steal.");
		if (_a > 0) {
			draw_set_alpha(_a * 0.5);
			draw_rectangle_colour(0, 0, 1280, 720, c_black, c_black, c_black, c_black, false);
			draw_set_alpha(1);
			draw_set_halign(fa_center);
			draw_set_valign(fa_top);
			draw_text_transformed_colour(640, 235, "GMPasskeys", 2.6, 2.6, 0, #ffd479, #ffd479, #ffd479, #ffd479, _a);
			draw_text_transformed_colour(640, 395, "Sign in to your game with a finger, a face or a PIN", 0.8, 0.8, 0, c_white, c_white, c_white, c_white, _a);
			draw_set_halign(fa_left);
		}
		screen_save("gmpasskeys_show/" + string_replace_all(string_format(film, 5, 0), " ", "0") + ".png");
		film++;
	}
}

/// A picture of each page, wide and upright
function demo_shots_step() {
	with (obj_demo) {
		var _p = shot_at div 90, _k = shot_at mod 90, _n = array_length(pages);
		if (_p > _n * 2 + 1) {
			show_debug_message("shots done");
			game_end();
			return;
		}
		if (_p == _n + 1 && _k == 0) window_set_size(430, 860);      // as on a phone held upright
		_p = _p mod (_n + 1);
		if (_k == 1 && _p > 0) open(_p - 1);
		if (_k > 2 && _p > 0) page.show(_k);
		if (_p == 1 && _k == 40) screen_save($"gmpasskeys_shot_{shot_at div 90}_a.png");
		if (_k == 20) shot_began = get_timer();
		if (_k == 80) show_debug_message($"page {shot_at div 90}: {round(60000000 / (get_timer() - shot_began))} frames a second at {window_get_width()} x {window_get_height()}");
		if (_k == 88) screen_save($"gmpasskeys_shot_{shot_at div 90}.png");
		if (_k == 89) close();
		shot_at++;
	}
}
