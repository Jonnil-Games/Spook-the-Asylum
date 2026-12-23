/// @description Open or close the modal before normal Step events.
var _viewer_was_open = asylum_viewer.open;
if (window_has_focus() && keyboard_check_pressed(vk_f9))
{
    if (asylum_viewer.open) asylum_viewer_end();
    else asylum_viewer_begin();
}
// Block the entire closing frame as well, regardless of instance Step order.
global.asylum_viewer_input_block = _viewer_was_open || asylum_viewer.open;
