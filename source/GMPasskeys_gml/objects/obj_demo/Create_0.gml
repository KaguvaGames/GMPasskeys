/// The demo: a menu, and one page at a time. The pages are in scr_demo_pages and scr_demo_vault
depth = 0;
clicked = false;
clock = 0;
dt = 0;
mouse_moved = false;
mouse_was_x = 0;
mouse_was_y = 0;
if (demo_switch("autotest") != "") {
	instance_create_depth(0, 0, 0, obj_demo_test);
	instance_destroy();
	exit;
}
pages = demo_pages();
page = undefined;
marked = 0;
film = demo_switch("show") != "" ? 0 : -1;       // the film for the README: every frame is saved as a picture
shot_began = 0;
shot_at = demo_switch("shots") != "" ? 0 : -1;   // pictures of all pages

open = function(_index) {
	close();
	page = pages[_index].make();
};

close = function() {
	if (page != undefined) page.finish();
	page = undefined;
};

if (film >= 0) {
	random_set_seed(3);
	demo_film_start();
}
if (demo_switch("page") != "") open(clamp(real(demo_switch("page")), 0, array_length(pages) - 1));   // for tests: starts on this page
