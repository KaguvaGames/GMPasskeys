if (async_load[? "status"] == 1) exit;      // still coming
var _key = $"r{async_load[? "id"]}", _then = waits[$ _key], _r = undefined;
if (_then == undefined) exit;
struct_remove(waits, _key);
try { _r = json_parse(async_load[? "result"]); } catch (_e) { _r = undefined; }
_then(is_struct(_r) ? _r : { ok: false, message: "no answer" });
