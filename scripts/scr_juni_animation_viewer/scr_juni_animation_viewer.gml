// A modal, independent model study. The live player is never used for preview.
function asylum_viewer_begin() {
    if (!instance_exists(obj_player)) return;
    var _active = [];
    for (var _i = 0; _i < instance_number(all); ++_i) {
        var _id = instance_find(all, _i);
        if (_id != id) array_push(_active, _id);
    }
    var _path = environment_get_variable("USERPROFILE")
        + "\\Documents\\GitHub\\Spook-the-Asylum\\scripts\\scr_asylum_juni_poses";
    asylum_viewer = {
        open:true, active:_active, lab:{juni:juni_create(0)}, selected:0,
        phase:0, playing:true, just_started:false, looping:true, speed:1, facing:1, zoom:1,
        mode:global.asylum_juni_debug ? (global.asylum_juni_debug_simple ? 2 : 1) : 0,
        list_scroll:0, key_scroll:0, key_tab:false, drag:"", path:_path,
        blender_path:"D:\\Dev\\Game Art\\Juni Animation", bones:false, defs:[],
        status:"Source is in the development checkout, not in the built game."
    };
    // Show gameplay states once, using the same state mapping as gameplay.
    // Unmapped Blender clips remain available as independent previews.
    var _j = asylum_viewer.lab.juni, _base = asylum_juni_animations();
    for (var _i = 0; _i < array_length(_base); ++_i) {
        var _state = _base[_i];
        var _def = {name:_state.name, frames:_state.frames, loop:_state.loop, seconds:_state.seconds, yaw:_state.yaw};
        if (variable_struct_exists(_j.blender_state_map,_state.name)) {
            var _clip_name = variable_struct_get(_j.blender_state_map,_state.name);
            var _clip = juni_blender_find_clip(_j,_clip_name);
            if (!is_undefined(_clip)) {
                _def.source = "Blender"; _def.file = _clip.source_file; _def.fps = _clip.fps;
                _def.samples = array_length(_clip.frames); _def.logical = true; _def.clip_name = _clip.name;
            }
        }
        array_push(asylum_viewer.defs,_def);
    }
    var _clips = _j.blender_clips, _states = variable_struct_get_names(_j.blender_state_map);
    for (var _i = 0; _i < array_length(_clips); ++_i) {
        var _clip = _clips[_i], _mapped = false;
        for (var _m = 0; _m < array_length(_states); ++_m)
            if (variable_struct_get(_j.blender_state_map,_states[_m]) == _clip.name) _mapped = true;
        if (_mapped) continue;
        var _n = array_length(_clip.frames);
        array_push(asylum_viewer.defs,{name:_clip.name, frames:_n, loop:_clip.loop,
            seconds:(_n-1)/_clip.fps, yaw:-20, source:"Blender", file:_clip.source_file, fps:_clip.fps, samples:_n});
    }
    asylum_viewer.status = asylum_viewer.lab.juni.blender_status;
    // Remember exactly which instances were active, including pre-existing
    // inactive instances in neither the capture nor the later restore.
    instance_deactivate_all(true);
}

function asylum_viewer_end() {
    var _v = asylum_viewer;
    juni_free(_v.lab.juni);
    _v.open = false;
    for (var _i = 0; _i < array_length(_v.active); ++_i)
        instance_activate_object(_v.active[_i]);
    with (obj_player) {
        if (variable_instance_exists(id,"asylum_juni_lab")) juni_character_refresh(asylum_juni_lab.juni);
    }
    // Begin Step keeps input blocked through this closing frame.
}

// Source locations are local development paths and may need updating if moved.
function asylum_viewer_source_path(_v) {
    var _def = _v.defs[_v.selected];
    return variable_struct_exists(_def,"source") ? _v.blender_path : _v.path;
}

function asylum_viewer_source_open(_v) {
    if (os_type != os_windows) {
        _v.status = "Automatic opening is available on Windows only. Copy the source path.";
        return;
    }
    // The sandbox can prevent directory_exists from checking the checkout.
    // Ask Explorer to open the guessed path and do not claim it was verified.
    try {
        var _quoted = string_replace_all(asylum_viewer_source_path(_v), "\"", "\"\"");
        var _pid = execute_shell("explorer", "\"" + _quoted + "\"");
        _v.status = _pid > 0 ? "Asked Explorer to open the guessed path. Check its address." : "Could not open folder. Copy the source path.";
    } catch (_exception) {
        _v.status = "Could not open folder. Copy the source path.";
    }
}

function asylum_viewer_hit(_mx,_my,_x1,_y1,_x2,_y2) {
    return _mx >= _x1 && _mx < _x2 && _my >= _y1 && _my < _y2;
}

function asylum_viewer_select(_v,_index,_restart = false) {
    var _defs = _v.defs;
    _index = clamp(_index,0,array_length(_defs)-1);
    if (_index != _v.selected || _restart) {
        if (_index != _v.selected) _v.looping = _defs[_index].loop;
        _v.selected = _index;
        _v.phase = 0;
        _v.playing = true;
        _v.just_started = true;
    }
    _v.list_scroll = clamp(_v.list_scroll, max(0,_v.selected-10), _v.selected);
}

function asylum_viewer_toggle_play(_v) {
    if (!_v.playing && _v.phase >= 1) {
        _v.phase = 0;
        _v.just_started = true;
    }
    _v.playing = !_v.playing;
}

function asylum_viewer_step() {
    var _v = asylum_viewer;
    var _defs = _v.defs;
    if (array_length(_defs) == 0) return;
    _v.selected = clamp(_v.selected,0,array_length(_defs)-1);
    var _s = min(display_get_gui_width()/1280,display_get_gui_height()/720);
    var _ox = (display_get_gui_width()-1280*_s)*0.5;
    var _oy = (display_get_gui_height()-720*_s)*0.5;
    var _mx = (device_mouse_x_to_gui(0)-_ox)/_s;
    var _my = (device_mouse_y_to_gui(0)-_oy)/_s;
    var _pressed = mouse_check_button_pressed(mb_left);
    var _down = mouse_check_button(mb_left);
    var _parts = juni_debug_parts(_v.mode == 2);
    var _count = _v.key_tab ? array_length(_parts) : array_length(_defs);
    var _maxscroll = max(0,_count-11);
    var _scroll = _v.key_tab ? _v.key_scroll : _v.list_scroll;
    if (asylum_viewer_hit(_mx,_my,20,100,310,430)) {
        if (mouse_wheel_up()) _scroll--;
        if (mouse_wheel_down()) _scroll++;
        if (_pressed && _mx < 288) {
            var _row = floor((_my-100)/30)+_scroll;
            if (!_v.key_tab && _row >= 0 && _row < _count) asylum_viewer_select(_v,_row,true);
        }
        if (_pressed && _mx >= 288) _v.drag = "scroll";
    }
    if (_v.drag == "scroll" && _down) _scroll = round(clamp((_my-108)/300,0,1)*_maxscroll);
    _scroll = clamp(_scroll,0,_maxscroll);
    if (_v.key_tab) _v.key_scroll = _scroll; else _v.list_scroll = _scroll;

    if (keyboard_check_pressed(vk_up)) asylum_viewer_select(_v,_v.selected-1);
    if (keyboard_check_pressed(vk_down)) asylum_viewer_select(_v,_v.selected+1);
    if (keyboard_check_pressed(vk_home)) asylum_viewer_select(_v,0);
    if (keyboard_check_pressed(vk_end)) asylum_viewer_select(_v,array_length(_defs)-1);
    // Both stepping and playback use the definition selected this frame.
    var _def = _defs[_v.selected];
    if (keyboard_check_pressed(vk_space)) asylum_viewer_toggle_play(_v);
    if (keyboard_check_pressed(vk_f7)) _v.mode = _v.mode == 0 ? 1 : 0;
    if (keyboard_check_pressed(vk_f8) && _v.mode != 0) _v.mode = _v.mode == 1 ? 2 : 1;
    if (keyboard_check_pressed(vk_tab)) _v.key_tab = !_v.key_tab;
    if (keyboard_check_pressed(ord("B"))) _v.bones = !_v.bones;

    if (_pressed && asylum_viewer_hit(_mx,_my,20,60,158,92)) _v.key_tab = false;
    if (_pressed && asylum_viewer_hit(_mx,_my,160,60,310,92)) _v.key_tab = true;
    if (_pressed && asylum_viewer_hit(_mx,_my,320,535,470,566)) asylum_viewer_toggle_play(_v);
    if (_pressed && asylum_viewer_hit(_mx,_my,478,535,588,566)) { _v.phase = 0; _v.playing = false; }
    if (_pressed && asylum_viewer_hit(_mx,_my,596,535,706,566)) _v.looping = !_v.looping;
    if (_pressed && asylum_viewer_hit(_mx,_my,714,535,756,566)) _v.speed = max(0.125,_v.speed/2);
    if (_pressed && asylum_viewer_hit(_mx,_my,858,535,900,566)) _v.speed = min(4,_v.speed*2);
    if (_pressed && asylum_viewer_hit(_mx,_my,908,535,1028,566)) _v.facing = -_v.facing;
    if (_pressed && asylum_viewer_hit(_mx,_my,1036,535,1078,566)) _v.zoom = max(0.4,_v.zoom/1.25);
    if (_pressed && asylum_viewer_hit(_mx,_my,1186,535,1228,566)) _v.zoom = min(1.65,_v.zoom*1.25);
    if (_pressed && asylum_viewer_hit(_mx,_my,320,580,358,610)) _v.drag = "back";
    if (_pressed && asylum_viewer_hit(_mx,_my,1190,580,1228,610)) _v.drag = "forward";
    if (_pressed && asylum_viewer_hit(_mx,_my,370,580,1178,610)) _v.drag = "timeline";
    if (_v.drag == "timeline" && _down) { _v.phase = clamp((_mx-370)/808,0,1); _v.playing = false; }
    var _steps = variable_struct_exists(_def,"samples") ? _def.samples-1 : (_def.name == "landing" ? 24 : max(1,_def.frames-(_def.loop ? 0 : 1)));
    if (keyboard_check_pressed(vk_left) || (_pressed && _v.drag == "back")) { _v.phase = max(0,_v.phase-1/_steps); _v.playing = false; }
    if (keyboard_check_pressed(vk_right) || (_pressed && _v.drag == "forward")) { _v.phase = min(1,_v.phase+1/_steps); _v.playing = false; }
    if (!_down) _v.drag = "";
    if (_pressed && asylum_viewer_hit(_mx,_my,20,445,158,477)) asylum_viewer_source_open(_v);
    if (_pressed && asylum_viewer_hit(_mx,_my,160,445,310,477)) {
        if (os_type == os_windows || os_type == os_macosx) {
            clipboard_set_text(asylum_viewer_source_path(_v));
            _v.status = "Source folder path copied. Check that the folder exists.";
        } else _v.status = "Clipboard unavailable. Source path is shown below.";
    }
    if (_pressed && asylum_viewer_hit(_mx,_my,20,485,158,517))
        _v.status = juni_character_create_copy(_v.lab.juni);
    if (_pressed && asylum_viewer_hit(_mx,_my,160,485,310,517)) {
        var _ids = juni_character_list(), _index = 0;
        for (var _i = 0; _i < array_length(_ids); ++_i)
            if (_ids[_i] == _v.lab.juni.character_id) _index = _i;
        _v.status = juni_character_select(_v.lab.juni,_ids[(_index+1) mod array_length(_ids)]);
    }
    if (_pressed && asylum_viewer_hit(_mx,_my,20,525,158,557)) _v.status = juni_character_open_folder();
    if (_pressed && asylum_viewer_hit(_mx,_my,160,525,310,557))
        _v.status = juni_character_select(_v.lab.juni,_v.lab.juni.character_id);
    if (_pressed && asylum_viewer_hit(_mx,_my,20,565,158,597)) {
        if (os_type == os_windows || os_type == os_macosx) {
            clipboard_set_text(juni_character_root());
            _v.status = "Custom character path copied to clipboard.";
        } else _v.status = "Clipboard unavailable. Path shown below.";
    }
    if (_v.playing && _v.just_started) _v.just_started = false;
    else if (_v.playing) {
        _v.phase += _v.speed / max(1,game_get_speed(gamespeed_fps)*_def.seconds);
        if (_v.phase >= 1) {
            if (_v.looping) _v.phase -= floor(_v.phase);
            else { _v.phase = 1; _v.playing = false; }
        }
    }
}

function asylum_viewer_button(_x1,_y1,_x2,_y2,_label,_selected = false) {
    draw_set_color(_selected ? make_color_rgb(65,105,145) : make_color_rgb(52,54,62));
    draw_rectangle(_x1,_y1,_x2,_y2,false);
    draw_set_color(c_white);
    draw_rectangle(_x1,_y1,_x2,_y2,true);
    draw_text((_x1+_x2)*0.5,(_y1+_y2)*0.5,_label);
}

function asylum_viewer_draw() {
    var _v = asylum_viewer, _defs = _v.defs;
    if (array_length(_defs) == 0) return;
    var _def = _defs[_v.selected];
    var _s = min(display_get_gui_width()/1280,display_get_gui_height()/720);
    var _ox = (display_get_gui_width()-1280*_s)*0.5;
    var _oy = (display_get_gui_height()-720*_s)*0.5;
    var _world = matrix_get(matrix_world), _font = draw_get_font(), _colour = draw_get_color();
    var _alpha = draw_get_alpha(), _ha = draw_get_halign(), _va = draw_get_valign();
    matrix_set(matrix_world,matrix_build(_ox,_oy,0,0,0,0,_s,_s,1));
    draw_set_alpha(1); draw_set_color(make_color_rgb(20,21,27)); draw_rectangle(0,0,1280,720,false);
    draw_set_font(-1); draw_set_halign(fa_left); draw_set_valign(fa_middle); draw_set_color(c_white);
    draw_text(20,27,"JUNI ANIMATION VIEWER     F9: close    |    Arrows: select / step    Space: play/pause");
    draw_set_halign(fa_center);
    asylum_viewer_button(20,60,158,92,"Animations",!_v.key_tab);
    asylum_viewer_button(160,60,310,92,"Color key",_v.key_tab);
    var _parts = juni_debug_parts(_v.mode == 2);
    var _count = _v.key_tab ? array_length(_parts) : array_length(_defs);
    var _scroll = _v.key_tab ? _v.key_scroll : _v.list_scroll;
    var _maxscroll = max(0,_count-11);
    draw_set_halign(fa_left);
    for (var _row=0; _row<11; ++_row) {
        var _i = _row+_scroll;
        if (_i >= _count) break;
        var _y = 100+_row*30;
        draw_set_color(!_v.key_tab && _i == _v.selected ? make_color_rgb(65,105,145) : make_color_rgb(39,40,47));
        draw_rectangle(20,_y,285,_y+28,false);
        var _label = "", _label_scale = 1;
        if (_v.key_tab) {
            draw_set_color(_parts[_i].colour); draw_rectangle(27,_y+5,45,_y+23,false);
            _label = _parts[_i].colour_name + " - " + _parts[_i].name;
            _label_scale = min(1,226/max(1,string_width(_label)));
            draw_set_color(c_white); draw_text_transformed(52,_y+14,_label,_label_scale,_label_scale,0);
        } else {
            _label = _defs[_i].name;
            _label_scale = min(1,244/max(1,string_width(_label)));
            draw_set_color(c_white); draw_text_transformed(30,_y+14,_label,_label_scale,_label_scale,0);
        }
    }
    draw_set_color(make_color_rgb(75,75,80)); draw_rectangle(290,100,307,430,false);
    var _handle = _maxscroll == 0 ? 330 : max(24,330*11/_count);
    var _handle_y = 100 + (_maxscroll == 0 ? 0 : (330-_handle)*_scroll/_maxscroll);
    draw_set_color(c_white); draw_rectangle(292,_handle_y,305,_handle_y+_handle,false);
    draw_set_halign(fa_center);
    asylum_viewer_button(20,445,158,477,"Open source");
    asylum_viewer_button(160,445,310,477,"Copy source");
    asylum_viewer_button(20,485,158,517,"Copy Juni");
    asylum_viewer_button(160,485,310,517,"Next character");
    asylum_viewer_button(20,525,158,557,"Open folder");
    asylum_viewer_button(160,525,310,557,"Reload character");
    asylum_viewer_button(20,565,158,597,"Copy path");
    draw_set_halign(fa_left);
    var _character_label = "Character: " + _v.lab.juni.character_name;
    draw_text_transformed(20,615,_character_label,min(1,280/max(1,string_width(_character_label))),1,0);
    draw_text(165,580,"B: bones " + (_v.bones ? "on" : "off"));

    draw_set_color(make_color_rgb(38,39,47)); draw_rectangle(320,60,1228,510,false);
    draw_set_color(c_white); draw_set_halign(fa_center);
    draw_text(774,78,"3D MODEL");
    var _source = variable_struct_exists(_def,"source") ? _def.source : "GML procedural";
    var _time = round(_v.phase*_def.seconds*1000)/1000;
    draw_text(774,105,"Pose: " + _def.name + "   |   phase: " + string(round(_v.phase*100)) + "%   |   " + _source + "  " + string(_time) + "s");
    var _frames = max(1,_def.frames);
    var _frame = variable_struct_exists(_def,"source") && !variable_struct_exists(_def,"logical")
        ? round(_v.phase*(_frames-1)) : min(_frames-1,floor(_v.phase*(_def.loop ? _frames : max(1,_frames-1))));
    if (variable_struct_exists(_def,"source")) {
        var _sample = round(_v.phase*(_def.samples-1));
        var _clip_label = variable_struct_exists(_def,"logical") ? _def.clip_name + "  |  " : "";
        draw_text(774,128,_clip_label + _def.file + "  |  sample " + string(_sample+1) + "/" + string(_def.samples));
    }
    var _feet = 460+min(35,max(0,(_v.zoom-1)*60)), _model_x = 774;
    draw_set_color(make_color_rgb(120,120,125)); draw_line(350,_feet,1200,_feet);
    draw_set_color(c_white);
    _v.lab.juni.debug = _v.mode != 0; _v.lab.juni.debug_simple = _v.mode == 2;
    // Surface target changes reset scissor, so finish the model cache first.
    var _ready = juni_cache(_v.lab,0,_def.yaw,_def.name,_v.phase);
    var _old_scissor = gpu_get_scissor();
    var _app = application_get_position();
    var _pixel_x = (_app[2]-_app[0])/display_get_gui_width();
    var _pixel_y = (_app[3]-_app[1])/display_get_gui_height();
    // GUI scissor coordinates use back-buffer pixels, not virtual GUI units.
    gpu_set_scissor(_app[0]+(_ox+320*_s)*_pixel_x,_app[1]+(_oy+145*_s)*_pixel_y,
        908*_s*_pixel_x,365*_s*_pixel_y);
    var _ok = _ready && juni_draw(_v.lab,0,_model_x,_feet,3*_v.zoom,_def.yaw,_def.name,_v.phase,_v.facing);
    if (_ok && _def.name == "attack") {
        var _dummy = {asylum_juni_lab:_v.lab,asylum_juni_frame:_frame,x:_model_x,y:_feet,
            image_xscale:_v.zoom,face_x:_v.facing,image_yscale:_v.zoom,face_y:1,
            draw_angle:0,image_blend:c_white,image_alpha:1};
        asylum_juni_weapon_draw(_dummy);
    }
    if (_ok && _v.bones && variable_struct_exists(_v.lab.juni,"bone_points")) {
        var _points = _v.lab.juni.bone_points, _rig = _v.lab.juni.mesh.bones;
        // Numbered markers keep the names legible in a separate fixed legend.
        draw_set_halign(fa_center); draw_set_valign(fa_middle);
        for (var _i = 0; _i < array_length(_points); ++_i) {
            var _px = _model_x + _points[_i][0]*3*_v.zoom*_v.facing;
            var _py = _feet - _points[_i][2]*3*_v.zoom;
            draw_set_color(c_black); draw_circle(_px,_py,9,false);
            draw_set_color(c_yellow); draw_circle(_px,_py,7,false);
            draw_set_color(c_black); draw_text_transformed(_px,_py,string(_i+1),.6,.6,0);
        }
        var _bone_alpha = draw_get_alpha();
        draw_set_alpha(.85); draw_set_color(c_black); draw_rectangle(1035,150,1220,428,false);
        draw_set_alpha(1); draw_set_color(c_yellow); draw_set_halign(fa_left);
        draw_text(1044,164,"Bone markers");
        for (var _i = 0; _i < array_length(_rig); ++_i)
            draw_text(1044,188+_i*21,string(_i+1) + ". " + _rig[_i].name);
        draw_set_alpha(_bone_alpha); draw_set_color(c_white);
    }
    if (!_ok) draw_text(_model_x,270,"Model surface unavailable");
    gpu_set_scissor(_old_scissor);
    draw_set_halign(fa_center); draw_set_valign(fa_middle);
    asylum_viewer_button(320,535,470,566,_v.playing ? "Pause" : "Play");
    asylum_viewer_button(478,535,588,566,"Restart");
    asylum_viewer_button(596,535,706,566,_v.looping ? "Loop: on" : "Loop: off");
    asylum_viewer_button(714,535,756,566,"-");
    draw_text(807,550,"Speed " + string(_v.speed) + "x");
    asylum_viewer_button(858,535,900,566,"+");
    asylum_viewer_button(908,535,1028,566,_v.facing == 1 ? "Face right" : "Face left");
    asylum_viewer_button(1036,535,1078,566,"-");
    draw_text(1132,550,"Zoom " + string(round(_v.zoom*100)) + "%");
    asylum_viewer_button(1186,535,1228,566,"+");
    asylum_viewer_button(320,580,358,610,"<"); asylum_viewer_button(1190,580,1228,610,">");
    draw_set_color(make_color_rgb(90,90,100)); draw_rectangle(370,590,1178,600,false);
    draw_set_color(make_color_rgb(100,190,255)); draw_rectangle(370,590,370+808*_v.phase,600,false);
    draw_circle(370+808*_v.phase,595,8,false);
    draw_set_color(c_white); draw_set_halign(fa_left);
    var _status_line = _v.status;
    var _source_line = "Source folder (local): " + asylum_viewer_source_path(_v);
    var _characters_line = "Characters folder: " + juni_character_root();
    draw_text_transformed(20,640,_status_line,min(1,1240/max(1,string_width(_status_line))),1,0);
    draw_text_transformed(20,664,_source_line,min(1,1240/max(1,string_width(_source_line))),1,0);
    draw_text_transformed(20,688,_characters_line,min(1,1240/max(1,string_width(_characters_line))),1,0);
    draw_text(20,710,"Mapped gameplay states use their Blender clip. Preview timing may differ from gameplay.");
    matrix_set(matrix_world,_world); draw_set_font(_font); draw_set_color(_colour);
    draw_set_alpha(_alpha); draw_set_halign(_ha); draw_set_valign(_va);
}
