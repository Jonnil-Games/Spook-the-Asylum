if (asylum_viewer.open)
{
    asylum_viewer_step();
    exit;
}
if (global.asylum_viewer_input_block) exit;

/// @description obj_debug_manager Step Event
/* Main debug routine. Calls all sub-functions that handle different debug aspects */

/* Toggle the debug screen when the proper keys/buttons are pressed */
scr_debug_toggle_screen();

/* This visual overlay is shared by players and does not change gameplay. */
if (window_has_focus() && instance_exists(obj_player) && keyboard_check_pressed(vk_f7))
{
	global.asylum_juni_debug = !global.asylum_juni_debug;
}

/* Keep the selected level of detail when turning the overlay off and on. */
if (window_has_focus() && global.asylum_juni_debug && keyboard_check_pressed(vk_f8))
{
    global.asylum_juni_debug_simple = !global.asylum_juni_debug_simple;
}

/* Hide decorative overlays while inspecting colors. Instance, tilemap and UI
   layers remain visible. Explicit foreground names can be behind the player. */
if (asylum_debug_layers_room != room)
{
    asylum_debug_hidden_layers = [];
    asylum_debug_layers_room = room;
}
var eligible_layers = [];
if (asylum_juni_debug_active())
{
    var room_layers = layer_get_all();
    if (is_array(room_layers))
    {
        for (var layer_index = 0; layer_index < array_length(room_layers); layer_index++)
        {
            var candidate_layer = room_layers[layer_index];
            if (layer_get_type(candidate_layer) != layer_type_room) continue;
            var layer_name = layer_get_name(candidate_layer);
            if (!is_string(layer_name)) layer_name = "";
            layer_name = string_lower(layer_name);
            var named_foreground = layer_name == "foreground"
                || string_pos("foreground_", layer_name) == 1
                || string_pos("debug_overlay_", layer_name) == 1;
            var in_front = false;
            var candidate_depth = layer_get_depth(candidate_layer);
            for (var player_index = 0; player_index < instance_number(obj_player); player_index++)
            {
                var debug_player = instance_find(obj_player, player_index);
                if (asylum_juni_debug_player_visible(debug_player) && candidate_depth < debug_player.depth)
                {
                    in_front = true;
                    break;
                }
            }
            if (!named_foreground && !in_front) continue;
            var elements = layer_get_all_elements(candidate_layer);
            var decorative = is_array(elements) && array_length(elements) > 0;
            if (decorative)
            {
                for (var element_index = 0; element_index < array_length(elements); element_index++)
                {
                    var element_type = layer_get_element_type(elements[element_index]);
                    if (element_type != layerelementtype_background && element_type != layerelementtype_sprite)
                    {
                        decorative = false;
                        break;
                    }
                }
            }
            if (decorative) array_push(eligible_layers, candidate_layer);
        }
    }
}
/* Restore a tracked layer when debugging stops or it stops being an overlay. */
for (var saved_index = array_length(asylum_debug_hidden_layers) - 1; saved_index >= 0; saved_index--)
{
    var saved_layer = asylum_debug_hidden_layers[saved_index];
    if (!layer_exists(saved_layer))
    {
        array_delete(asylum_debug_hidden_layers, saved_index, 1);
    }
    else if (!array_contains(eligible_layers, saved_layer))
    {
        layer_set_visible(saved_layer, true);
        array_delete(asylum_debug_hidden_layers, saved_index, 1);
    }
}
for (var layer_index = 0; layer_index < array_length(eligible_layers); layer_index++)
{
    var candidate_layer = eligible_layers[layer_index];
    var tracked = array_contains(asylum_debug_hidden_layers, candidate_layer);
    if (!tracked && layer_get_visible(candidate_layer))
    {
        array_push(asylum_debug_hidden_layers, candidate_layer);
        tracked = true;
    }
    if (tracked) layer_set_visible(candidate_layer, false);
}

/* Always run crash error handling. It registers our exception handler */
//scr_crash_error_handling();

/* Handle controller port assignments based on the platform and input */
//scr_debug_handle_controller_ports();

/* Detect when controllers are connected/disconnected */
//scr_debug_detect_controller_disconnections();

/* Loop through the list to find the first available instance */
for (var i = 0; i < array_length(debug_target_list); i++)
{
	/* Check if an instance of the object exists */
	if (instance_exists(debug_target_list[i]))
	{
		/* Get the first instance of that object */
		debug_target = instance_find(debug_target_list[i], 0);
		break; /* Stop at the first one found */
	}
}

//scr_debug_process_cheat_inputs();
