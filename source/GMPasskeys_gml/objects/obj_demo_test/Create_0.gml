/// Runs the self-test, a little in each frame, so that a browser doesn't think it hangs
passed = 0;
failed = 0;
lines = "";
stage = 0;
stage_name = "";
ended = false;
began = get_timer();
stages = [["texts and bytes", t_bytes], ["SHA-256", t_sha], ["the curve", t_curve], ["signatures", t_signs], ["this device", t_device], ["making a passkey", t_create], ["signing in", t_sign_in], ["errors", t_errors], ["wrong questions", t_wrong], ["keeping the keys", t_keys], ["speed", t_speed]];
wait = undefined;      // what a test waits for
first = "";
second = undefined;
question = undefined;   // of the test that runs now, and how far it is
turn = 0;
bad = undefined;
t_log($"GMPasskeys {PASSKEYS_VERSION}, GameMaker {GM_runtime_version}, os {os_type}, browser {os_browser}, compiled {code_is_compiled()}");
// a test that nobody watches must not wait at a message box
exception_unhandled_handler(function(_e) {
	show_debug_message("[GMPasskeys autotest] FAIL unhandled: " + string(_e.longMessage));
	return 1;
});
