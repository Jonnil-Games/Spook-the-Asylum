if (variable_global_exists("asylum_viewer_input_block") && global.asylum_viewer_input_block) exit;

/// @description Update the optional model after player movement
// A four-second breathing cycle, independent of the sprite's animation speed.
asylum_juni_breath_phase += 1 / max(1, game_get_speed(gamespeed_fps) * 4);
if (asylum_juni_breath_phase >= 1) asylum_juni_breath_phase -= 1;

// Turn smoothly between the guarded pose and the other model actions.
var _juni_definition = asylum_juni_animation_for_name(asylum_juni_state);
var _juni_yaw_target = is_undefined(_juni_definition) ? -20 : _juni_definition.yaw;
asylum_juni_yaw = lerp(asylum_juni_yaw, _juni_yaw_target, 0.2);

/* Compare finished frames, not the temporary ground flag inside movement. */
if (!on_ground && !in_water && grab_state == 0)
{
    asylum_juni_air_frames++;
    asylum_juni_land_timer = 0;
}
else if (on_ground)
{
    if (!asylum_juni_was_grounded && asylum_juni_air_frames >= 3 && !in_water && grab_state == 0)
    {
        asylum_juni_land_timer = 6;
    }
    else if (asylum_juni_land_timer > 0)
    {
        asylum_juni_land_timer--;
    }
    asylum_juni_air_frames = 0;
}
else
{
    asylum_juni_air_frames = 0;
    asylum_juni_land_timer = 0;
}
asylum_juni_was_grounded = on_ground;

// Archived sprite timelines used 30 frames per second. Advance the same
// fractional frame clock and let the existing move logic clamp one-shot poses.
var _juni_frames = asylum_juni_frame_count(asylum_juni_state);
asylum_juni_frame += asylum_juni_speed * 30 / max(1, game_get_speed(gamespeed_fps));
while (asylum_juni_frame >= _juni_frames) asylum_juni_frame -= _juni_frames;
while (asylum_juni_frame < 0) asylum_juni_frame += _juni_frames;
