/// @description obj_player: Draw Event

/* Draw the model and attach the existing axe during the attack. */
var _model_drawn = asylum_juni_player_draw(id);
if (attack_swing && _model_drawn && asylum_juni_state == "attack")
{
    asylum_juni_weapon_draw(id);
}

if (invincibility_frames % 2 == 0)
{
	image_alpha = 1;
}
else
{
	image_alpha = 0.1;
}

if (obj_debug_manager.debug_screen)
{
	draw_text_color(x, y - 200, "slide: " + string(slide), c_white, c_white, c_white, c_white, 1);
	
	draw_set_alpha(0.5);
	draw_rectangle_color(bbox_left, bbox_top, bbox_right, bbox_bottom, c_red, c_red, c_red, c_red, false);
	draw_set_alpha(1);
	
	scr_player_draw_ledgegrab_sensors();
}

scr_get_slope_angle();