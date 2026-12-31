var _w = display_get_gui_width(), _h = display_get_gui_height(), _u = demo_unit(), _size = 19 * _u, _pad = 16 * _u, _tall = _h > _w, _bar = _size * 3.2, i;
draw_set_font(fnt_story);
gpu_set_texfilter(true);
draw_rectangle_colour(0, 0, _w, _h, #0a1522, #0a1522, #1d3247, #1d3247, false);

if (page == undefined) {
	// ------------------------------------------------------------------ the menu
	var _n = array_length(pages), _cols = _tall ? 1 : 2, _rows = ceil(_n / _cols), _gap = _size * 0.6, _top = _size * 5, _bw = (_w - _pad * 2 - _gap * (_cols - 1)) / _cols, _bh = min((_h - _top - _pad - _gap * (_rows - 1)) / _rows, _size * (_tall ? 5 : 9)), _x, _y, _over;
	demo_text(_pad * 1.4, _size * 0.8, "GMPasskeys", _w, _size * 2.1, #ffd479);
	demo_text(_pad * 1.4, _size * 3.3, "Sign in with a finger, a face or a PIN", _w * 2, min(_size * 0.95, (_w - _pad * 2.8) * 44 / string_width("Sign in with a finger, a face or a PIN")), #a9bccb);
	for (i = 0; i < _n; i++) {
		_x = _pad + (i mod _cols) * (_bw + _gap);
		_y = _top + (i div _cols) * (_bh + _gap);
		if (mouse_moved && mouse_was_x >= _x && mouse_was_x < _x + _bw && mouse_was_y >= _y && mouse_was_y < _y + _bh) marked = i;
		if (demo_button(_x, _y, _bw, _bh, "", _size, i == marked)) {
			open(i);
			exit;
		}
		var _hh = _size * 1.5 + demo_text(0, 0, pages[i].about, _bw - _size * 1.6, _size * 0.82, 0, 0);
		demo_text(_x + _size * 0.8, _y + (_bh - _hh) / 2, pages[i].name, _bw - _size, _size * 1.12);
		demo_text(_x + _size * 0.8, _y + (_bh - _hh) / 2 + _size * 1.5, pages[i].about, _bw - _size * 1.6, _size * 0.82, i == marked ? #ffe9d2 : #a9bccb);
	}
	exit;
}

page.draw(_pad, _bar, _w - _pad * 2, _h - _bar - _pad, _size);
if (film >= 0) {
	demo_film_draw();
	exit;
}
if (demo_button(_pad, _size * 0.6, _size * 8.2, _size * 2.1, "Back to menu", _size)) close();
