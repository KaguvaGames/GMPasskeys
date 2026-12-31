draw_clear(#101820);
draw_set_font(-1);
draw_set_colour(c_white);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_text_transformed(20, 20, $"Self-test: {stage_name}\n{passed} passed, {failed} failed" + (ended ? "\nfinished" : ""), 2, 2, 0);
