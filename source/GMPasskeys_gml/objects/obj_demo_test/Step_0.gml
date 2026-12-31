if (ended) exit;
if (stage < array_length(stages)) {
	stage_name = stages[stage][0];
	var _t = get_timer(), _f = failed, _p = passed, _again = false;
	try { _again = stages[stage][1]() == true; }      // true: not finished yet
	catch (_e) {
		failed++;
		t_log($"FAIL {stage_name}: {is_struct(_e) ? _e.longMessage : _e}");
	}
	if (!_again) {
		t_log($"{failed == _f ? "ok  " : "BAD "} {stage_name}: {passed - _p} good, {failed - _f} bad, {round((get_timer() - _t) / 1000)} ms");
		stage++;
		wait = undefined;
		question = undefined;
		turn = 0;
	}
	exit;
}
ended = true;
t_log($"done pass={passed} fail={failed} in {round((get_timer() - began) / 1000000)} s");
t_log("RESULT=" + (failed == 0 ? "PASS" : "FAIL"));
if (os_browser != browser_not_a_browser) t_post("gmpasskeys_autotest_log.txt", lines);
else {
	var _file = file_text_open_write("gmpasskeys_autotest_log.txt");
	file_text_write_string(_file, lines);
	file_text_close(_file);
	game_end(failed == 0 ? 0 : 1);
}
