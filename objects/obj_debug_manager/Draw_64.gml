if (asylum_viewer.open)
{
    asylum_viewer_draw();
    exit;
}

/// @description obj_debug_manager Draw GUI Event

/* Draw FPS info if enabled */
scr_debug_draw_fps();

/* Draw overall instance count info if enabled */
scr_debug_draw_instance_count();

/* Draw detailed (all) instance count info if enabled */
scr_debug_draw_all_instance_count();

/* Keep the always-on prototype label out of the level editor's own top bar. */
var level_editor_interface = room == room_level_browser
	|| room == room_level_editor
	|| room == room_level_playtest;
if (!level_editor_interface || debug_screen)
{
	/* Process the rest of the debug screen. Like telemetry, mouse toggles, extra debug text, etc. */
	scr_debug_draw_debug_logic();
}

/* Draw darken screen and cursor mouse */
//scr_draw_darken_screen_when_window_is_unfocused();
//scr_draw_cursor_mouse();


/* Draw one screenshot key while an enabled model is visible. */
if (global.asylum_juni_debug)
{
	var model_visible = false;
	var player_instance = noone;
	for (var player_index = 0; player_index < instance_number(obj_player); player_index++)
	{
		player_instance = instance_find(obj_player, player_index);
		if (asylum_juni_debug_player_visible(player_instance))
		{
			model_visible = true;
			break;
		}
	}
	if (model_visible)
	{
		var old_font = draw_get_font();
		var old_color = draw_get_color();
		var old_alpha = draw_get_alpha();
		var old_halign = draw_get_halign();
		var old_valign = draw_get_valign();
		draw_set_font(-1);
		draw_set_halign(fa_left);
		draw_set_valign(fa_middle);
		var simple = global.asylum_juni_debug_simple;
		var parts = juni_debug_parts(simple);
		var mode_label = simple ? "BODY PART DEBUG - SIMPLIFIED" : "BODY PART DEBUG - DETAILED";
		var detail_label = simple ? "Arms include hands. Legs include feet." : "Limb split: bone weights, not meshes";
		var head_label = simple ? "Head includes front and back hair" : "Front head includes face and hair";
		/* Use the pose captured when this model was drawn. */
		var model_label = "Model pose: unavailable";
		var sprite_label = "Animation frame: unavailable";
		var model = player_instance.asylum_juni_lab.juni;
		if (variable_struct_exists(model, "debug_animation") && !is_undefined(model.debug_animation))
		{
			var animation = model.debug_animation;
			model_label = "Model pose: " + animation.state + " (" + string(round(animation.phase * 100)) + "%)";
			sprite_label = "Animation frame: " + string(animation.frame) + "/" + string(animation.last_frame) + " (0-based)";
		}
		var label_width = max(string_width("F7: Color debug on/off"),
			string_width("Rig L/R follow the model, not the screen"),
			string_width(detail_label),
			string_width(head_label),
			string_width(mode_label), string_width("F8: Switch detail level"),
			string_width("Axe is unchanged. Parts can be hidden."),
			string_width("Animation frame: 99/99 (0-based)"),
			string_width(model_label), string_width(sprite_label));
		var part_index, part, label;
		for (part_index = 0; part_index < array_length(parts); part_index++)
		{
			part = parts[part_index];
			label = string(part_index + 1) + ". " + part.colour_name + " - " + part.name;
			label_width = max(label_width, string_width(label));
		}
		var gui_w = display_get_gui_width();
		var gui_h = display_get_gui_height();
		var base_w = label_width + 64;
		var base_h = 190 + array_length(parts) * 24;
		/* Keep the shorter key from growing over the character at the normal window size. */
		var max_key_scale = simple ? 1 : 1.2;
		var key_scale = max(0.1, min(max_key_scale, (gui_w - 32) / base_w, (gui_h - 70) / base_h));
		var panel_w = base_w * key_scale;
		var panel_h = base_h * key_scale;
		var panel_x = gui_w - 16 - panel_w;
		var panel_y = 54;
		draw_set_alpha(1);
		draw_set_color(make_color_rgb(20, 20, 25));
		draw_rectangle(panel_x, panel_y, panel_x + panel_w, panel_y + panel_h, false);
		draw_set_color(c_white);
		draw_rectangle(panel_x, panel_y, panel_x + panel_w, panel_y + panel_h, true);
		var text_x = panel_x + 12 * key_scale;
		draw_text_transformed(text_x, panel_y + 17 * key_scale, mode_label, key_scale, key_scale, 0);
		draw_text_transformed(text_x, panel_y + 39 * key_scale, model_label, key_scale, key_scale, 0);
		draw_text_transformed(text_x, panel_y + 59 * key_scale, sprite_label, key_scale, key_scale, 0);
		draw_text_transformed(text_x, panel_y + 79 * key_scale, "F7: Color debug on/off", key_scale, key_scale, 0);
		draw_text_transformed(text_x, panel_y + 99 * key_scale, "F8: Switch detail level", key_scale, key_scale, 0);
		draw_text_transformed(text_x, panel_y + 119 * key_scale, "Rig L/R follow the model, not the screen", key_scale, key_scale, 0);
		draw_text_transformed(text_x, panel_y + 139 * key_scale, detail_label, key_scale, key_scale, 0);
		draw_text_transformed(text_x, panel_y + 159 * key_scale, head_label, key_scale, key_scale, 0);
		draw_text_transformed(text_x, panel_y + 179 * key_scale, "Axe is unchanged. Parts can be hidden.", key_scale, key_scale, 0);
		for (part_index = 0; part_index < array_length(parts); part_index++)
		{
			part = parts[part_index];
			var row_y = panel_y + (202 + part_index * 24) * key_scale;
			draw_set_color(part.colour);
			draw_rectangle(text_x, row_y - 8 * key_scale, text_x + 16 * key_scale, row_y + 8 * key_scale, false);
			draw_set_color(c_white);
			label = string(part_index + 1) + ". " + part.colour_name + " - " + part.name;
			draw_text_transformed(text_x + 24 * key_scale, row_y, label, key_scale, key_scale, 0);
		}
		draw_set_font(old_font);
		draw_set_color(old_color);
		draw_set_alpha(old_alpha);
		draw_set_halign(old_halign);
		draw_set_valign(old_valign);
	}
}
