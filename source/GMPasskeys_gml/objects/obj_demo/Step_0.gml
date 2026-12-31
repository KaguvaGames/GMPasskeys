dt = min(delta_time / 1000000, 0.1);
if (film >= 0) dt = 1 / 30;
clock += dt;

// the picture always has the size of the window
var _w = window_get_width(), _h = window_get_height();
if (os_browser != browser_not_a_browser) {
	_w = browser_width;
	_h = browser_height;
	if (_w != window_get_width() || _h != window_get_height() || clock <= dt) {     // in the first step always: without a position the page has scroll bars
		window_set_size(_w, _h);
		window_set_position(0, 0);
	}
}
if (_w > 0 && _h > 0 && (display_get_gui_width() != _w || display_get_gui_height() != _h)) {
	display_set_gui_size(_w, _h);
	surface_resize(application_surface, _w, _h);
}

var _mx = device_mouse_x_to_gui(0), _my = device_mouse_y_to_gui(0);
mouse_moved = _mx != mouse_was_x || _my != mouse_was_y;
mouse_was_x = _mx;
mouse_was_y = _my;
clicked = mouse_check_button_released(mb_left);

if (page != undefined) {
	page.step(dt);
	if (keyboard_check_pressed(vk_escape) || keyboard_check_pressed(vk_backspace)) close();
} else {
	var _n = array_length(pages);
	if (keyboard_check_pressed(vk_down) || keyboard_check_pressed(ord("S"))) marked = (marked + 1) mod _n;
	if (keyboard_check_pressed(vk_up) || keyboard_check_pressed(ord("W"))) marked = (marked + _n - 1) mod _n;
	if (keyboard_check_pressed(vk_space) || keyboard_check_pressed(vk_enter)) open(marked);
}
if (film >= 0) demo_film_step();
if (shot_at >= 0) demo_shots_step();
