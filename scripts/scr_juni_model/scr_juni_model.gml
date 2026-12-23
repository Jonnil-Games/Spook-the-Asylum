function juni_create(_format) {
    var _file = file_text_open_read("juni.json");
    var _text = "";
    while (!file_text_eof(_file)) {
        _text += file_text_read_string(_file);
        file_text_readln(_file);
    }
    file_text_close(_file);
    vertex_format_begin();
    vertex_format_add_position_3d(); vertex_format_add_normal();
    vertex_format_add_colour(); vertex_format_add_texcoord();
    vertex_format_add_custom(vertex_type_float3,vertex_usage_texcoord);
    var _skin_format = vertex_format_end();
    var _j = {mesh:json_parse(_text), format:_skin_format, surfaces:[-1,-1,-1], regions:[-1,-1,-1], keys:["","",""], extents:[1,1,1],
        buffers:[], renders:[0,0,0], builds:0, skin_builds:0, elapsed:0,
        outfit:0, shirt:0, jeans:0, dress:0, face:0, style:0, held:true, inner:true, contours:true, compare:true,
        pose:0, angle:0, spin:false, open:true, land:0, was_grounded:true, head_study:false,
        last_build_us:0, last_pose_us:0, last_vertices:0, min_z:0, max_z:0, debug:false, debug_simple:false,
        blender_clips:[], blender_state_map:{}, blender_use_gameplay_map:true, blender_status:"No Blender clips loaded."};
    _j.head_study = true;
    if (!variable_struct_exists(_j.mesh,"lines")) _j.mesh.lines = [];
    if (!variable_struct_exists(_j.mesh,"variants")) {
        _j.mesh.variants = {shirt:[[102,102,102],[208,109,126],[74,130,148],[239,208,112]],
            jeans:[[51,102,153],[42,61,97],[104,80,124],[86,122,103]],
            dress:[[184,87,152],[71,136,157],[108,82,160],[214,112,107]]};
    }
    juni_character_init(_j);
    juni_blender_load_clips(_j);
    juni_buffers_build(_j);
    return _j;
}

// Read packaged Blender samples once per model. The catalog is deliberately
// separate from gameplay mapping: absent or invalid files use the existing poses.
function juni_blender_read_json(_path) {
    if (!file_exists(_path)) return undefined;
    var _file = -1, _text = "";
    try {
        _file = file_text_open_read(_path);
        if (_file < 0) return undefined;
        while (!file_text_eof(_file)) {
            var _line = file_text_read_string(_file);
            // Avoid parsing or accumulating unreasonably large clip files.
            if (string_length(_text) + string_length(_line) > 8000000) {
                file_text_close(_file);
                return undefined;
            }
            _text += _line;
            file_text_readln(_file);
        }
        file_text_close(_file);
        _file = -1;
        return json_parse(_text);
    } catch (_exception) {
        if (_file >= 0) file_text_close(_file);
        return undefined;
    }
}

function juni_blender_valid_clip(_j, _clip) {
    if (!is_struct(_clip)) return false;
    if (!variable_struct_exists(_clip,"version") || _clip.version != 1) return false;
    if (!variable_struct_exists(_clip,"name") || !is_string(_clip.name) || string_length(_clip.name) == 0) return false;
    // Do not let a clip shadow the procedural definitions in the viewer.
    if (!is_undefined(asylum_juni_animation_for_name(_clip.name))) return false;
    if (!variable_struct_exists(_clip,"fps") || !is_real(_clip.fps) || _clip.fps < 1 || _clip.fps > 2400) return false;
    if (!variable_struct_exists(_clip,"loop") || !is_bool(_clip.loop)) return false;
    if (!variable_struct_exists(_clip,"bones") || !is_array(_clip.bones)) return false;
    if (array_length(_clip.bones) != array_length(_j.mesh.bones)) return false;
    for (var _i = 0; _i < array_length(_clip.bones); ++_i) {
        var _bone = _clip.bones[_i], _expected = _j.mesh.bones[_i];
        if (!is_struct(_bone) || !variable_struct_exists(_bone,"name") || !variable_struct_exists(_bone,"parent") || !variable_struct_exists(_bone,"p")) return false;
        if (_bone.name != _expected.name || _bone.parent != _expected.parent || !is_array(_bone.p) || array_length(_bone.p) != 3) return false;
        for (var _axis = 0; _axis < 3; ++_axis)
            if (!is_real(_bone.p[_axis]) || _bone.p[_axis] != _bone.p[_axis] || abs(_bone.p[_axis]-_expected.p[_axis]) > 0.001) return false;
    }
    if (!variable_struct_exists(_clip,"frames") || !is_array(_clip.frames)) return false;
    var _count = array_length(_clip.frames);
    if (_count < 2 || _count > 1801 || (_count-1)/_clip.fps > 120) return false;
    if (variable_struct_exists(_clip,"body_frames")) {
        if (!is_array(_clip.body_frames) || array_length(_clip.body_frames) != _count) return false;
        for (var _f = 0; _f < _count; ++_f) {
            var _body = _clip.body_frames[_f];
            if (!is_array(_body) || array_length(_body) != 8) return false;
            for (var _n = 0; _n < 8; ++_n)
                if (!is_real(_body[_n]) || _body[_n] != _body[_n] || abs(_body[_n]) > 100000) return false;
        }
    }
    for (var _f = 0; _f < _count; ++_f) {
        var _frame = _clip.frames[_f];
        if (!is_array(_frame) || array_length(_frame) != array_length(_j.mesh.bones)) return false;
        for (var _b = 0; _b < array_length(_frame); ++_b) {
            var _matrix = _frame[_b];
            if (!is_array(_matrix) || array_length(_matrix) != 16) return false;
            for (var _n = 0; _n < 16; ++_n)
                if (!is_real(_matrix[_n]) || _matrix[_n] != _matrix[_n] || abs(_matrix[_n]) > 100000) return false;
        }
    }
    return true;
}

// A catalog can contain bundled files and embedded clips. Loading either form
// uses the same rig and duplicate checks, so malformed data cannot shadow poses.
function juni_blender_accept_clip(_j, _clip, _source) {
    if (!is_struct(_clip)) return "not a valid clip object";
    if (variable_struct_exists(_clip,"name") && is_string(_clip.name)) {
        if (!is_undefined(asylum_juni_animation_for_name(_clip.name))) return "name matches a built-in animation";
        for (var _i = 0; _i < array_length(_j.blender_clips); ++_i)
            if (_j.blender_clips[_i].name == _clip.name) return "duplicate animation name";
    }
    if (!juni_blender_valid_clip(_j,_clip)) return "invalid format, rig, samples, or clip limit";
    _clip.source_file = _source;
    array_push(_j.blender_clips,_clip);
    return "";
}

function juni_blender_load_clips(_j) {
    var _catalog = juni_blender_read_json("juni_blender_clips.json");
    if (is_undefined(_catalog)) {
        _j.blender_status = "Blender catalog missing, unreadable, invalid JSON, or over 8 million characters.";
        return;
    }
    if (!is_struct(_catalog) || !variable_struct_exists(_catalog,"version") || _catalog.version != 1 || !variable_struct_exists(_catalog,"files") || !is_array(_catalog.files)) {
        _j.blender_status = "Blender clip catalog is invalid. Procedural poses remain available.";
        return;
    }
    var _skipped = 0, _seen = 0, _reason = "", _last_error = "";
    for (var _i = 0; _i < array_length(_catalog.files); ++_i) {
        if (_seen >= 64) { _skipped++; _last_error = "catalog exceeds 64 clips"; continue; }
        _seen++;
        var _file = _catalog.files[_i];
        if (!is_string(_file) || string_pos("/",_file) || string_pos("\\",_file) || string_pos(":",_file) || string_pos("..",_file)) {
            _skipped++; _last_error = "invalid bundled clip filename"; continue;
        }
        _reason = juni_blender_accept_clip(_j,juni_blender_read_json(_file),_file);
        if (_reason != "") {
            _skipped++; _last_error = _file + ": " + _reason;
            show_debug_message("Juni Blender clip rejected: " + _last_error);
        }
    }
    if (variable_struct_exists(_catalog,"clips")) {
        if (!is_array(_catalog.clips)) { _skipped++; _last_error = "catalog clips must be an array"; }
        else for (var _i = 0; _i < array_length(_catalog.clips); ++_i) {
            if (_seen >= 64) { _skipped++; _last_error = "catalog exceeds 64 clips"; continue; }
            _seen++;
            var _clip = _catalog.clips[_i];
            _reason = juni_blender_accept_clip(_j,_clip,"juni_blender_clips.json (embedded)");
            if (_reason != "") {
                var _label = "embedded clip " + string(_i+1);
                if (is_struct(_clip) && variable_struct_exists(_clip,"name") && is_string(_clip.name))
                    _label = string_copy(_clip.name,1,80);
                _skipped++; _last_error = _label + ": " + _reason;
                show_debug_message("Juni Blender clip rejected: " + _last_error);
            }
        }
    }
    // Opt in per existing gameplay state by name. Invalid mappings are ignored.
    var _badmaps = 0;
    if (variable_struct_exists(_catalog,"state_map") && is_struct(_catalog.state_map)) {
        var _names = variable_struct_get_names(_catalog.state_map);
        for (var _i = 0; _i < array_length(_names); ++_i) {
            var _state = _names[_i], _target = variable_struct_get(_catalog.state_map,_state), _found = false;
            for (var _c = 0; _c < array_length(_j.blender_clips); ++_c)
                if (_j.blender_clips[_c].name == _target) _found = true;
            if (_found && !is_undefined(asylum_juni_animation_for_name(_state))) variable_struct_set(_j.blender_state_map,_state,_target);
            else _badmaps++;
        }
    }
    _j.blender_status = "Blender clips: " + string(array_length(_j.blender_clips)) + " loaded, " + string(_skipped) + " rejected. Invalid state maps: " + string(_badmaps) + ".";
    if (_last_error != "") _j.blender_status += " Last rejected: " + _last_error + ".";
}

// The exporter bakes final bind-to-pose skin matrices in model coordinates.
// Nearest samples avoid shearing rotations by interpolating matrix entries.
function juni_blender_find_clip(_j, _name) {
    for (var _i = 0; _i < array_length(_j.blender_clips); ++_i)
        if (_j.blender_clips[_i].name == _name) return _j.blender_clips[_i];
    return undefined;
}

function juni_blender_pose(_j, _state, _phase) {
    var _name = _state;
    if (_j.blender_use_gameplay_map && variable_struct_exists(_j.blender_state_map,_state))
        _name = variable_struct_get(_j.blender_state_map,_state);
    var _clip = juni_blender_find_clip(_j,_name);
    if (is_undefined(_clip)) return undefined;
    var _sample = round(clamp(_phase,0,1)*(array_length(_clip.frames)-1));
    var _body = variable_struct_exists(_clip,"body_frames") ? _clip.body_frames[_sample] : [1,1,0,0,0,0,0,0];
    return {angles:array_create(array_length(_j.mesh.bones),0), head:0,
        sx:_body[0], sz:_body[1], body_x:_body[2], body_y:_body[3], body_z:_body[4],
        body_rx:_body[5], body_ry:_body[6], body_rz:_body[7], skin_matrices:_clip.frames[_sample]};
}

function juni_surfaces_free(_j) {
    for (var _i = 0; _i < array_length(_j.surfaces); ++_i) {
        if (surface_exists(_j.surfaces[_i])) surface_free(_j.surfaces[_i]);
        if (surface_exists(_j.regions[_i])) surface_free(_j.regions[_i]);
        _j.regions[_i] = -1;
        _j.surfaces[_i] = -1;
        _j.keys[_i] = "";
    }
}

function juni_free(_j) {
    juni_surfaces_free(_j);
    juni_character_release_art(_j);
    for (var _i = 0; _i < array_length(_j.buffers); ++_i)
        vertex_delete_buffer(_j.buffers[_i].buffer);
    vertex_format_delete(_j.format);
}

function juni_visible(_name, _outfit) {
    if (_name == "body") return false;
    if (string_pos("jeans",_name) == 1) return _outfit == 0;
    if (string_pos("dress",_name) == 1) return _outfit == 1;
    if (_name == "shirt" || _name == "shirt_hem") return _outfit == 0;
    if (string_pos("leg_",_name) == 1) return _outfit == 1;
    return true;
}

/* Semantic labels stay independent of outfit colors and triangle normals. */
function juni_region(_name) {
    switch (_name) {
        case "head": case "ear_l": case "ear_r": case "neck": case "collar": return 1;
        case "hair_back": return 2;
        case "hair_crown": return 3;
        case "hair_bangs": return 4;
        case "hair_lock_l": return 5;
        case "hair_lock_r": return 6;
        case "shirt": case "dress_body": case "dress_skirt": return 7;
        case "sleeve_l": return 8;
        case "arm_l": case "hand_l": return 9;
        case "sleeve_r": return 10;
        case "arm_r": case "hand_r": return 11;
        case "leg_l": case "jeans_l": return 12;
        case "leg_r": case "jeans_r": return 13;
        case "shoe_l": case "shoe_mark_l": return 14;
        case "shoe_r": case "shoe_mark_r": return 15;
        case "sole_l": return 16;
        case "sole_r": return 17;
    }
    return 0;
}

/* Shared palette for both the model view and the on-screen legend. Rig L and
   Rig R are model labels, which stay with the part when the player flips. */
function juni_debug_parts(_simple = false) {
    if (_simple) return [
        {id:1, name:"Head and hair", colour_name:"Pink", colour:make_colour_rgb(255,63,180)},
        {id:2, name:"Neck and collar", colour_name:"Yellow", colour:make_colour_rgb(255,225,0)},
        {id:3, name:"Torso", colour_name:"Green", colour:make_colour_rgb(0,180,75)},
        {id:4, name:"Rig L arm and hand", colour_name:"Red", colour:make_colour_rgb(230,40,40)},
        {id:5, name:"Rig R arm and hand", colour_name:"Blue", colour:make_colour_rgb(30,110,255)},
        {id:6, name:"Rig L leg and foot", colour_name:"Orange", colour:make_colour_rgb(255,135,0)},
        {id:7, name:"Rig R leg and foot", colour_name:"Purple", colour:make_colour_rgb(145,75,220)},
        {id:8, name:"Other visible part", colour_name:"Cyan", colour:make_colour_rgb(0,225,230)}
    ];
    return [
        {id:1, name:"Front head", colour_name:"Pink", colour:make_colour_rgb(255,63,180)},
        {id:2, name:"Back hair", colour_name:"Purple", colour:make_colour_rgb(147,83,255)},
        {id:3, name:"Neck and collar", colour_name:"Peach", colour:make_colour_rgb(255,210,154)},
        {id:4, name:"Torso", colour_name:"Turquoise", colour:make_colour_rgb(27,213,196)},
        {id:5, name:"Rig L sleeve", colour_name:"Gold", colour:make_colour_rgb(255,190,0)},
        {id:6, name:"Rig L upper arm", colour_name:"Orange", colour:make_colour_rgb(255,106,0)},
        {id:7, name:"Rig L forearm", colour_name:"Brick red", colour:make_colour_rgb(195,40,25)},
        {id:8, name:"Rig L hand", colour_name:"Rose", colour:make_colour_rgb(255,130,170)},
        {id:9, name:"Rig R sleeve", colour_name:"Lime", colour:make_colour_rgb(184,232,59)},
        {id:10, name:"Rig R upper arm", colour_name:"Green", colour:make_colour_rgb(32,190,86)},
        {id:11, name:"Rig R forearm", colour_name:"Teal", colour:make_colour_rgb(0,135,139)},
        {id:12, name:"Rig R hand", colour_name:"White", colour:c_white},
        {id:13, name:"Rig L thigh", colour_name:"Sky blue", colour:make_colour_rgb(65,185,255)},
        {id:14, name:"Rig L shin", colour_name:"Navy", colour:make_colour_rgb(32,60,130)},
        {id:15, name:"Rig R thigh", colour_name:"Blue", colour:make_colour_rgb(63,108,255)},
        {id:16, name:"Rig R shin", colour_name:"Lavender", colour:make_colour_rgb(204,160,255)},
        {id:17, name:"Rig L shoe", colour_name:"Red", colour:make_colour_rgb(236,48,90)},
        {id:18, name:"Rig R shoe", colour_name:"Tan", colour:make_colour_rgb(215,140,82)},
        {id:19, name:"Rig L sole", colour_name:"Yellow", colour:make_colour_rgb(255,239,85)},
        {id:20, name:"Rig R sole", colour_name:"Olive", colour:make_colour_rgb(128,128,0)},
        {id:21, name:"Other visible part", colour_name:"Dark grey", colour:make_colour_rgb(60,60,60)}
    ];
}

/* The two colors on a limb show dominant rig influence, not separate meshes. */
function juni_debug_part(_name) {
    switch (_name) {
        case "drawn_head_front": case "head": case "ear_l": case "ear_r": case "face": return 0;
        case "drawn_head_back": case "hair_back": case "hair_crown": case "hair_bangs": case "hair_lock_l": case "hair_lock_r": return 1;
        case "neck": case "collar": return 2;
        case "body": case "shirt": case "dress_body": case "dress_skirt": return 3;
        case "sleeve_l": return 4;
        case "arm_l": return 5;
        case "hand_l": return 7;
        case "sleeve_r": return 8;
        case "arm_r": return 9;
        case "hand_r": return 11;
        case "leg_l": case "jeans_l": return 12;
        case "leg_r": case "jeans_r": return 14;
        case "shoe_l": case "shoe_mark_l": return 16;
        case "shoe_r": case "shoe_mark_r": return 17;
        case "sole_l": return 18;
        case "sole_r": return 19;
    }
    return 20;
}

/* Maps each detailed part to a simplified group. Footwear follows its leg. */
function juni_debug_simple_part(_part) {
    var _groups = [0,0,1,2,3,3,3,3,4,4,4,4,5,5,6,6,5,6,5,6,7];
    return _groups[_part];
}

function juni_colour(_j, _material) {
    var _rgb = variable_struct_get(_j.mesh.palette,_material == "face" ? "white" : _material);
    if (_material == "shirt") _rgb = _j.mesh.variants.shirt[_j.shirt];
    if (_material == "jeans") _rgb = _j.mesh.variants.jeans[_j.jeans];
    if (_material == "dress") _rgb = _j.mesh.variants.dress[_j.dress];
    return make_colour_rgb(_rgb[0],_rgb[1],_rgb[2]);
}

/* Pose time is sampled independently of the continuous 2D controller. */
function juni_pose(_j, _state, _phase) {
    if (_j.held) _phase = floor(_phase / (2*pi) * 12) / 12 * (2*pi);
    var _a = array_create(11,0), _head = 0, _sx = 1, _sz = 1;
    if (_state == 0) {
        _head = sin(_phase)*2;
        _a[3] = -3; _a[5] = 3;
    }
    if (_state == 1) {
        var _s = sin(_phase);
        _a[7] = _s*22; _a[9] = -_s*22;
        _a[8] = -max(0,-_s)*24; _a[10] = -max(0,_s)*24;
        _a[3] = -_s*24; _a[5] = _s*24;
        _a[4] = 10+max(0,_s)*15; _a[6] = 10+max(0,-_s)*15;
        _head = -_s*1.5;
        _sz = 1-abs(sin(_phase*2))*.018;
    }
    if (_state == 2) {
        _a[7] = -24; _a[9] = 12; _a[8] = -42; _a[10] = -35;
        _a[3] = -115; _a[5] = -85; _a[4] = -25; _a[6] = -30;
        _head = -3; _sx = .96; _sz = 1.035;
    }
    if (_state == 3) {
        _a[7] = 22; _a[9] = 22; _a[8] = -38; _a[10] = -38;
        _a[3] = -25; _a[5] = -25; _sx = 1.08; _sz = .86;
    }
    return {angles:_a,head:_head,sx:_sx,sz:_sz};
}

function juni_skin_matrices(_j, _pose) {
    if (variable_struct_exists(_pose,"skin_matrices")) return _pose.skin_matrices;
    var _worlds = [], _skins = [];
    for (var _i = 0; _i < array_length(_j.mesh.bones); ++_i) {
        var _b = _j.mesh.bones[_i], _p = _b.p, _parent = _b.parent;
        var _base = _parent < 0 ? [0,0,0] : _j.mesh.bones[_parent].p;
        var _ay = variable_struct_exists(_pose,"angles_y") ? _pose.angles_y[_i] : 0;
        var _az = variable_struct_exists(_pose,"angles_z") ? _pose.angles_z[_i] : 0;
        var _m = matrix_build(_p[0]-_base[0],_p[1]-_base[1],_p[2]-_base[2],
            _pose.angles[_i],_ay,_az+(_i == 2 ? _pose.head : 0),1,1,1);
        if (_parent >= 0) _m = matrix_multiply(_m,_worlds[_parent]);
        array_push(_worlds,_m);
        array_push(_skins,matrix_multiply(matrix_build(-_p[0],-_p[1],-_p[2],0,0,0,1,1,1),_m));
    }
    return _skins;
}

function juni_skin_vertex(_v, _matrices) {
    var _a = matrix_transform_vertex(_matrices[_v[5]],_v[0],_v[1],_v[2]);
    var _b = matrix_transform_vertex(_matrices[_v[6]],_v[0],_v[1],_v[2]);
    var _w = _v[7];
    return [_a[0]*_w+_b[0]*(1-_w),_a[1]*_w+_b[1]*(1-_w),_a[2]*_w+_b[2]*(1-_w)];
}

/* Frozen bind-space geometry is shared by the world and menu. */
function juni_buffers_build(_j) {
    var _start = get_timer(), _count = 0;
    var _parts = array_length(_j.mesh.parts);
    for (var _i = 0; _i < _parts+array_length(_j.mesh.lines); ++_i) {
        var _line = _i >= _parts;
        var _part = _line ? _j.mesh.lines[_i-_parts] : _j.mesh.parts[_i];
        var _buffer = vertex_create_buffer();
        vertex_begin(_buffer,_j.format);
        for (var _f = 0; _f < array_length(_part.f); ++_f) {
            var _tri = _part.f[_f];
            var _a = _part.v[_tri[0]], _b = _part.v[_tri[1]], _c = _part.v[_tri[2]];
            var _u = [_b[0]-_a[0],_b[1]-_a[1],_b[2]-_a[2]];
            var _v = [_c[0]-_a[0],_c[1]-_a[1],_c[2]-_a[2]];
            var _normal = [_u[1]*_v[2]-_u[2]*_v[1],_u[2]*_v[0]-_u[0]*_v[2],_u[0]*_v[1]-_u[1]*_v[0]];
            var _length = max(.00001,sqrt(sqr(_normal[0])+sqr(_normal[1])+sqr(_normal[2])));
            for (var _n = 0; _n < 3; ++_n) _normal[_n] /= _length;
            for (var _n = 0; _n < 3; ++_n) {
                var _vertex = _part.v[_tri[_n]];
                vertex_position_3d(_buffer,_vertex[0],_vertex[1],_vertex[2]);
                vertex_normal(_buffer,_normal[0],_normal[1],_normal[2]);
                vertex_colour(_buffer,c_white,1);
                vertex_texcoord(_buffer,_vertex[3],_vertex[4]);
                vertex_float3(_buffer,_vertex[5],_vertex[6],_vertex[7]);
                _count++;
            }
        }
        vertex_end(_buffer); vertex_freeze(_buffer);
        array_push(_j.buffers,{buffer:_buffer,name:_part.name,material:_part.material,
            owner:_line ? _part.owner : _part.name,line:_line,region:_line ? 0 : juni_region(_part.name)});
    }
    // Both textured head layers use the same head-bone anchor.
    for (var _layer = 0; _layer < 2; ++_layer) {
        var _half_width = _layer == 0 ? 15.6 : 13;
        var _bottom = _layer == 0 ? 35 : 40;
        var _top = _layer == 0 ? 68.5 : 69.6;
        var _corners = [[-_half_width,0,_bottom,0,1],[_half_width,0,_bottom,1,1],[_half_width,0,_top,1,0],
            [-_half_width,0,_bottom,0,1],[_half_width,0,_top,1,0],[-_half_width,0,_top,0,0]];
        var _head_buffer = vertex_create_buffer();
        vertex_begin(_head_buffer,_j.format);
        for (var _i = 0; _i < array_length(_corners); ++_i) {
            var _v = _corners[_i];
            vertex_position_3d(_head_buffer,_v[0],_v[1],_v[2]);
            vertex_normal(_head_buffer,0,-1,0);
            vertex_colour(_head_buffer,c_white,1);
            vertex_texcoord(_head_buffer,_v[3],_v[4]);
            vertex_float3(_head_buffer,2,2,1);
        }
        vertex_end(_head_buffer); vertex_freeze(_head_buffer);
        var _name = _layer == 0 ? "drawn_head_back" : "drawn_head_front";
        array_push(_j.buffers,{buffer:_head_buffer,name:_name,material:"white",owner:_name,line:false,region:18+_layer});
    }
    _j.last_vertices = _count; _j.last_build_us = get_timer()-_start; _j.skin_builds++;
}

/* A small sole sample keeps the lowest foot at the controller's feet origin. */
function juni_foot_height(_j, _matrices, _body) {
    var _minimum = 10000;
    for (var _i = 0; _i < array_length(_j.mesh.parts); ++_i) {
        var _part = _j.mesh.parts[_i];
        if (string_pos("sole_",_part.name) != 1) continue;
        for (var _n = 0; _n < array_length(_part.v); ++_n) {
            var _p = juni_skin_vertex(_part.v[_n],_matrices);
            _p = matrix_transform_vertex(_body,_p[0],_p[1],_p[2]);
            _minimum = min(_minimum,_p[2]);
        }
    }
    return _minimum;
}

function juni_cache(_lab, _slot, _yaw, _state, _phase, _lines = undefined) {
    var _j = _lab.juni, _pose = juni_blender_pose(_j,_state,_phase);
    if (is_undefined(_pose)) _pose = asylum_juni_pose(_j,_state,_phase);
    var _view_scale = 1;
    // Horizontal poses extend farther from the feet origin than standing poses.
    var _extent = (_state == "crawl" || _state == "slide" || _state == "swim") ? 1.8 : 1;
    _j.extents[_slot] = _extent;
    var _authored = is_undefined(_lines) ? _j.inner : _lines;
    var _key = json_stringify([_state,_view_scale,_pose,_yaw,_j.outfit,_j.shirt,_j.jeans,_j.dress,_j.face,_j.style,_authored,_j.head_study,
        _j.mesh.palette.ink,_j.mesh.palette.skin,_j.debug,_j.debug_simple]);
    var _ready = surface_exists(_j.surfaces[_slot]) && surface_exists(_j.regions[_slot]);
    if (_ready && _j.keys[_slot] == _key) return true;
    if (!_ready) {
        if (!surface_exists(_j.surfaces[_slot])) _j.surfaces[_slot] = surface_create(512,512);
        if (!surface_exists(_j.regions[_slot])) _j.regions[_slot] = surface_create(512,512);
        _j.keys[_slot] = ""; _j.builds++;
    }
    if (!surface_exists(_j.surfaces[_slot]) || !surface_exists(_j.regions[_slot])) return false;
    var _start = get_timer();
    var _matrices = juni_skin_matrices(_j,_pose), _flat = array_create(11*16,0);
    for (var _i = 0; _i < 11; ++_i) array_copy(_flat,_i*16,_matrices[_i],0,16);
    var _body_x = variable_struct_exists(_pose,"body_x") ? _pose.body_x : 0;
    var _body_y = variable_struct_exists(_pose,"body_y") ? _pose.body_y : 0;
    var _body_z = variable_struct_exists(_pose,"body_z") ? _pose.body_z : 0;
    var _body_rx = variable_struct_exists(_pose,"body_rx") ? _pose.body_rx : 0;
    var _body_ry = variable_struct_exists(_pose,"body_ry") ? _pose.body_ry : 0;
    var _body_rz = variable_struct_exists(_pose,"body_rz") ? _pose.body_rz : 0;
    var _body = matrix_build(0,0,0,_body_rx,0,_body_rz,_pose.sx,_pose.sx,_pose.sz);
    var _turn = matrix_build(0,0,0,0,0,_yaw,1,1,1);
    // Roll in the image plane after yaw so low poses do not face their soles
    // toward the camera. Measure the same transform when grounding the feet.
    var _roll = matrix_build(0,0,0,0,_body_ry,0,1,1,1);
    var _ground_basis = matrix_multiply(matrix_multiply(_body,_turn),_roll);
    _j.min_z = juni_foot_height(_j,_matrices,_ground_basis);
    var _offset = matrix_build(_body_x,_body_y,-_j.min_z+_body_z,0,0,0,1,1,1);
    var _world_pose = matrix_multiply(_ground_basis,_offset);
    // Record model-space bone pivots for the optional F9 overlay.
    _j.bone_points = [];
    for (var _i = 0; _i < array_length(_j.mesh.bones); ++_i) {
        var _bp = _j.mesh.bones[_i].p;
        var _posed = matrix_transform_vertex(_matrices[_i],_bp[0],_bp[1],_bp[2]);
        array_push(_j.bone_points,matrix_transform_vertex(_world_pose,_posed[0],_posed[1],_posed[2]));
    }
    var _head_world = _world_pose;
    if (_state == "crawl" || _state == "swim") {
        // Keep the 2D face upright around the animated neck while the body
        // reclines. The source sprite's whole draw rotation still applies.
        var _neck = matrix_transform_vertex(_matrices[2],0,0,44);
        var _head_pivot = matrix_transform_vertex(_world_pose,_neck[0],_neck[1],_neck[2]-2);
        var _from_neck = matrix_build(-_head_pivot[0],-_head_pivot[1],-_head_pivot[2],0,0,0,1,1,1);
        var _unroll = matrix_build(0,0,0,0,-_body_ry,0,1,1,1);
        var _to_neck = matrix_build(_head_pivot[0],_head_pivot[1],_head_pivot[2],0,0,0,1,1,1);
        var _head_adjust = matrix_multiply(matrix_multiply(_from_neck,_unroll),_to_neck);
        _head_world = matrix_multiply(_world_pose,_head_adjust);
    }
    if (_state == "attack") {
        _j.grips = [];
        for (var _i = 0; _i < array_length(_j.mesh.parts); ++_i) {
            var _part = _j.mesh.parts[_i];
            if (_part.name != "hand_l" && _part.name != "hand_r") continue;
            var _sum_x = 0, _sum_z = 0, _count = array_length(_part.v);
            for (var _n = 0; _n < _count; ++_n) {
                var _hand = juni_skin_vertex(_part.v[_n],_matrices);
                _hand = matrix_transform_vertex(_world_pose,_hand[0],_hand[1],_hand[2]);
                _sum_x += _hand[0]; _sum_z += _hand[2];
            }
            if (_count > 0) array_push(_j.grips,[_sum_x/_count,_sum_z/_count]);
        }
    }
    _j.last_pose_us = get_timer()-_start;
    var _world = matrix_get(matrix_world), _view = matrix_get(matrix_view);
    var _projection = matrix_get(matrix_projection), _shader = shader_current();
    gpu_push_state();
    var _complete = true;
    for (var _pass = 0; _pass < 2; ++_pass) {
        var _data = _pass == 1;
        if (!surface_set_target(_data ? _j.regions[_slot] : _j.surfaces[_slot])) { _complete = false; break; }
        draw_clear_alpha(c_black,0);
        draw_clear_depth(1);
        gpu_set_ztestenable(true); gpu_set_zwriteenable(true);
        gpu_set_zfunc(cmpfunc_lessequal); gpu_set_cullmode(cull_noculling);
        gpu_set_blendenable(false); gpu_set_texfilter(true);
        shader_set(shd_juni);
        shader_set_uniform_f(shader_get_uniform(shd_juni,"u_Data"),_data ? 1 : 0);
        shader_set_uniform_f(shader_get_uniform(shd_juni,"u_Debug"),_j.debug ? 1 : 0);
        var _ink = _j.mesh.palette.ink;
        shader_set_uniform_f(shader_get_uniform(shd_juni,"u_InkColor"),_ink[0]/255,_ink[1]/255,_ink[2]/255);
        var _skin = _j.mesh.palette.skin;
        shader_set_uniform_f(shader_get_uniform(shd_juni,"u_SkinColor"),_skin[0]/255,_skin[1]/255,_skin[2]/255);
        shader_set_uniform_f(shader_get_uniform(shd_juni,"u_HeadYaw"),degtorad(_yaw));
        // The orthographic cache looks along +Y from -200, with near/far 1/500.
        shader_set_uniform_f(shader_get_uniform(shd_juni,"u_DepthPlane"),0,1/499,0,199/499);
        shader_set_uniform_matrix_array(shader_get_uniform(shd_juni,"u_Bones"),_flat);
        var _height = 35+34*max(0,1-_view_scale);
        matrix_set(matrix_view,matrix_build_lookat(0,-200,_height,0,0,_height,0,0,1));
        matrix_set(matrix_projection,matrix_build_projection_ortho(-96*_view_scale*_extent,96*_view_scale*_extent,1,500));
        matrix_set(matrix_world,_world_pose);
        var _debug_parts = _j.debug ? juni_debug_parts(_j.debug_simple) : [];
        for (var _i = 0; _i < array_length(_j.buffers); ++_i) {
            var _b = _j.buffers[_i];
            var _head_back = _b.name == "drawn_head_back";
            var _head_front = _b.name == "drawn_head_front";
            var _head_plane = _head_back || _head_front;
            // Treat exact side views as front; the view changes just past 90 degrees.
            var _front_facing = dcos(_yaw) >= -0.000001;
            if (_head_plane && !_j.head_study) continue;
            if (_head_front && !_front_facing) continue;
            if (_head_plane) {
                // Camera-facing depth keeps back hair behind the neck from the front.
                var _depth = _head_front || !_front_facing ? -4.5 : 4.5;
                shader_set_uniform_f(shader_get_uniform(shd_juni,"u_HeadDepth"),_depth);
            }
            if (_j.head_study && !_head_plane && (_b.owner == "head" || _b.owner == "face"
                || _b.owner == "ear_l" || _b.owner == "ear_r" || string_pos("hair_",_b.owner) == 1)) continue;
            var _uv = _head_plane ? sprite_get_uvs(_head_back ? _j.character_back : _j.character_front,0) : sprite_get_uvs(spr_juni_face,_j.face);
            shader_set_uniform_f(shader_get_uniform(shd_juni,"u_UV"),_uv[0],_uv[1],_uv[2]-_uv[0],_uv[3]-_uv[1]);
            shader_set_uniform_f(shader_get_uniform(shd_juni,"u_HeadPlane"),_head_plane ? 1 : 0);
            shader_set_uniform_f(shader_get_uniform(shd_juni,"u_FrontHead"),_head_front ? 1 : 0);
            var _collar_align = _j.head_study && _front_facing && (_b.name == "collar" || _b.name == "collar_ink");
            if (_collar_align) shader_set_uniform_f(shader_get_uniform(shd_juni,"u_HeadDepth"),_b.name == "collar_ink" ? -.12 : 0);
            shader_set_uniform_f(shader_get_uniform(shd_juni,"u_Billboard"),_collar_align ? 2 : (_head_plane ? 1 : 0));
            if (((_b.line || _b.material == "ink") && (!_authored || _j.debug)) || !juni_visible(_b.owner,_j.outfit)) continue;
            if (_data && _b.region == 0) continue;
            matrix_set(matrix_world,_head_plane ? _head_world : _world_pose);
            shader_set_uniform_f(shader_get_uniform(shd_juni,"u_Region"),_b.region/255);
            var _part = _j.debug ? juni_debug_part(_b.name) : 0;
            if (_j.debug && _j.debug_simple) _part = juni_debug_simple_part(_part);
            var _colour = _j.debug ? _debug_parts[_part].colour : juni_colour(_j,_b.material);
            if (_j.debug) {
                var _upper_bone = -1, _lower_part = -1, _root_is_upper = false;
                if (!_j.debug_simple) switch (_b.name) {
                    case "arm_l": _upper_bone = 3; _lower_part = 6; break;
                    case "arm_r": _upper_bone = 5; _lower_part = 10; break;
                    case "jeans_l": _upper_bone = 7; _lower_part = 13; _root_is_upper = true; break;
                    case "jeans_r": _upper_bone = 9; _lower_part = 15; _root_is_upper = true; break;
                    case "leg_l": _upper_bone = 7; _lower_part = 13; break;
                    case "leg_r": _upper_bone = 9; _lower_part = 15; break;
                }
                shader_set_uniform_f(shader_get_uniform(shd_juni,"u_DebugSplit"),_lower_part >= 0 ? 1 : 0);
                if (_lower_part >= 0) {
                    var _lower = _debug_parts[_lower_part].colour;
                    shader_set_uniform_f(shader_get_uniform(shd_juni,"u_DebugLowerColour"),colour_get_red(_lower)/255,colour_get_green(_lower)/255,colour_get_blue(_lower)/255);
                    shader_set_uniform_f(shader_get_uniform(shd_juni,"u_DebugUpperBone"),_upper_bone);
                    shader_set_uniform_f(shader_get_uniform(shd_juni,"u_DebugUpperRoot"),_root_is_upper ? 1 : 0);
                }
            }
            shader_set_uniform_f(shader_get_uniform(shd_juni,"u_Light"),!_j.debug && _j.style == 2 && _b.material != "ink" && !_head_plane
                && !(_j.head_study && (_b.owner == "neck" || _b.owner == "collar") && _b.material == "skin") ? 1 : 0);
            shader_set_uniform_f(shader_get_uniform(shd_juni,"u_Colour"),colour_get_red(_colour)/255,colour_get_green(_colour)/255,colour_get_blue(_colour)/255,1);
            var _face = _b.material == "face" || _head_plane;
            shader_set_uniform_f(shader_get_uniform(shd_juni,"u_Texture"),_face ? 1 : 0);
            if (_face) {
                gpu_set_blendenable(true);
                gpu_set_blendmode_ext_sepalpha(bm_src_alpha,bm_inv_src_alpha,bm_one,bm_inv_src_alpha);
            }
            vertex_submit(_b.buffer,pr_trianglelist,_head_plane ? sprite_get_texture(_head_back ? _j.character_back : _j.character_front,0)
                : (_face ? sprite_get_texture(spr_juni_face,_j.face) : -1));
            if (_face) gpu_set_blendenable(false);
        }
        surface_reset_target();
    }
    if (_complete) { _j.keys[_slot] = _key; _j.renders[_slot]++; }
    gpu_pop_state();
    if (_shader == -1) shader_reset(); else shader_set(_shader);
    matrix_set(matrix_world,_world); matrix_set(matrix_view,_view); matrix_set(matrix_projection,_projection);
    return _j.keys[_slot] == _key;
}

function juni_draw(_lab, _slot, _x, _feet, _scale, _yaw, _state, _phase, _facing = 1, _lines = undefined, _clip = undefined, _vertical = 1, _angle = 0, _tint = c_white, _alpha = 1) {
    if (!juni_cache(_lab,_slot,_yaw,_state,_phase,_lines)) return false;
    var _j = _lab.juni, _shader = shader_current();
    gpu_push_state();
    gpu_set_ztestenable(false); gpu_set_zwriteenable(false);
    gpu_set_blendenable(true); gpu_set_texfilter(true);
    gpu_set_blendmode_ext_sepalpha(bm_one,bm_inv_src_alpha,bm_one,bm_inv_src_alpha);
    if (_j.style == 0 && !_j.debug) {
        shader_set(shd_juni_ink);
        shader_set_uniform_f(shader_get_uniform(shd_juni_ink,"u_Tint"),colour_get_red(_tint)/255,colour_get_green(_tint)/255,colour_get_blue(_tint)/255,_alpha);
        var _ink = _j.mesh.palette.ink;
        shader_set_uniform_f(shader_get_uniform(shd_juni_ink,"u_InkColor"),_ink[0]/255,_ink[1]/255,_ink[2]/255);
        shader_set_uniform_f(shader_get_uniform(shd_juni_ink,"u_HeadStudy"),_j.head_study ? 1 : 0);
        var _magnification = 1;
        var _step = [3.2/512/_j.extents[_slot],3.2/512/_j.extents[_slot]];
        shader_set_uniform_f(shader_get_uniform(shd_juni_ink,"u_Step"),_step[0],_step[1]);
        shader_set_uniform_f(shader_get_uniform(shd_juni_ink,"u_Contours"),_j.contours ? 1 : 0);
        shader_set_uniform_f(shader_get_uniform(shd_juni_ink,"u_InnerStep"),_step[0]*.65,_step[1]*.65);
        var _app = application_get_position();
        var _output = [max(1,_app[2]-_app[0])/1920,max(1,_app[3]-_app[1])/1080], _width = 96*_j.extents[_slot]*abs(_scale)*_magnification;
        shader_set_uniform_f(shader_get_uniform(shd_juni_ink,"u_AA"),.25/max(1,_width*_output[0]),.25/max(1,_width*_output[1]));
        var _stage = shader_get_sampler_index(shd_juni_ink,"u_Regions");
        texture_set_stage(_stage,surface_get_texture(_j.regions[_slot]));
        gpu_set_texfilter_ext(_stage,false);
    } else shader_reset();
    var _extent = _j.extents[_slot];
    var _unit = 96*_extent/512*_scale;
    var _scissor = gpu_get_scissor();
    if (_slot > 0) {
        if (is_undefined(_clip)) _clip = [350,172,300,249];
        var _p = application_get_position(), _output = [1,1];
        gpu_set_scissor(_p[0]+_clip[0]*_output[0],_p[1]+_clip[1]*_output[1],_clip[2]*_output[0],_clip[3]*_output[1]);
    }
    var _dx = -48*_extent*_scale*_facing, _dy = -(35+48*_extent)*_scale*_vertical;
    var _c = dcos(_angle), _s = dsin(_angle);
    draw_surface_ext(_j.surfaces[_slot],_x+_dx*_c+_dy*_s,_feet-_dx*_s+_dy*_c,
        _unit*_facing,_unit*_vertical,_angle,c_white,1);
    gpu_set_scissor(_scissor);
    gpu_pop_state();
    if (_shader == -1) shader_reset(); else shader_set(_shader);
    return true;
}

/* Map the controller animation state and frame to the model. */
function asylum_juni_player_draw(_player) {
    var _definition = asylum_juni_animation_for_name(_player.asylum_juni_state);
    if (is_undefined(_definition)) return false;
    var _state = _definition.name, _loop = _definition.loop;
    var _frames = max(1,_definition.frames-(_loop ? 0 : 1));
    var _phase = clamp(_player.asylum_juni_frame/_frames,0,1);
    if (_state == "idle") _phase = _player.asylum_juni_breath_phase;
    if (_player.asylum_juni_land_timer > 0 && (_state == "idle" || _state == "walk" || _state == "run")) {
        _state = "landing";
        _phase = 1-_player.asylum_juni_land_timer/6;
    }
    _player.asylum_juni_lab.juni.debug = variable_global_exists("asylum_juni_debug") && global.asylum_juni_debug;
    _player.asylum_juni_lab.juni.debug_simple = variable_global_exists("asylum_juni_debug_simple") && global.asylum_juni_debug_simple;
    var _ys = _player.image_yscale;
    if (_ys == 0 || _player.image_xscale == 0) return true;
    var _scale = 3.0*abs(_ys);
    var _facing = _player.image_xscale*_player.face_x/abs(_ys);
    var _vertical = sign(_ys*_player.face_y);
    var _drawn = juni_draw(_player.asylum_juni_lab,0,_player.x,_player.y,_scale,_player.asylum_juni_yaw,_state,_phase,
        _facing,undefined,undefined,_vertical,_player.draw_angle,_player.image_blend,_player.image_alpha);
    if (_player.asylum_juni_lab.juni.debug) {
        _player.asylum_juni_lab.juni.debug_animation = _drawn ? {
            state: _state, phase: _phase,
            frame: clamp(floor(_player.asylum_juni_frame),0,max(0,_definition.frames-1)),
            last_frame: max(0,_definition.frames-1)
        } : undefined;
    }
    return _drawn;
}

/* Attach the original animated axe to a projected hand for the study. */
function asylum_juni_weapon_draw(_player) {
    var _j = _player.asylum_juni_lab.juni;
    if (!variable_struct_exists(_j,"grips") || array_length(_j.grips) == 0) {
        draw_sprite_ext(spr_axe_swing,_player.asylum_juni_frame,_player.x,_player.y,
            _player.image_xscale*_player.face_x,_player.image_yscale*_player.face_y,
            _player.draw_angle,_player.image_blend,_player.image_alpha);
        return;
    }
    var _grips = _j.grips;
    var _frame = clamp(floor(_player.asylum_juni_frame),0,16);
    // The points follow the existing 17 axe frames, measured from its origin.
    var _source_points = [[14,-84],[-2,-66],[-15,-68],[-15,-76],[-18,-76],
        [-16,-97],[-40,-96],[-51,-149],[-30,-155],[-26,-180],
        [20,-76],[18,-76],[26,-78],[20,-74],[17,-71],[0,-60],[0,-60]];
    var _source = _source_points[_frame];
    var _base_x = _source[0]*_player.image_xscale*_player.face_x;
    var _base_y = _source[1]*_player.image_yscale*_player.face_y;
    var _best = 1000000000, _dx = 0, _dy = 0;
    for (var _i = 0; _i < array_length(_grips); ++_i) {
        var _hand_x = _grips[_i][0]*3.0*_player.image_xscale*_player.face_x;
        var _hand_y = -_grips[_i][1]*3.0*_player.image_yscale*_player.face_y;
        var _dist = sqr(_hand_x-_base_x)+sqr(_hand_y-_base_y);
        if (_dist < _best) {
            _best = _dist; _dx = _hand_x-_base_x; _dy = _hand_y-_base_y;
        }
    }
    var _c = dcos(_player.draw_angle), _s = dsin(_player.draw_angle);
    draw_sprite_ext(spr_axe_swing,_player.asylum_juni_frame,
        _player.x+_dx*_c+_dy*_s,_player.y-_dx*_s+_dy*_c,
        _player.image_xscale*_player.face_x,_player.image_yscale*_player.face_y,
        _player.draw_angle,_player.image_blend,_player.image_alpha);
}
