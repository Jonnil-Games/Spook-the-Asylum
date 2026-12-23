// A first shared-rig package: clothing colours and optional head artwork.
// The mesh, skin colour, outlines, collision, and animations stay shared.
function juni_character_root() { return game_save_id + "custom_characters/"; }
function juni_character_backup_root() { return game_save_id + "character_backups/"; }

function juni_character_id_valid(_id) {
    if (!is_string(_id) || string_length(_id) < 1 || string_length(_id) > 48) return false;
    var _allowed = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    for (var _i = 1; _i <= string_length(_id); ++_i)
        if (string_pos(string_char_at(_id,_i),_allowed) == 0) return false;
    return true;
}

function juni_character_rgb_valid(_rgb) {
    if (!is_array(_rgb) || array_length(_rgb) != 3) return false;
    for (var _i = 0; _i < 3; ++_i) {
        if (!is_real(_rgb[_i]) || _rgb[_i] < 0 || _rgb[_i] > 255 || floor(_rgb[_i]) != _rgb[_i]) return false;
    }
    return true;
}

function juni_character_valid(_p) {
    if (!is_struct(_p)) return false;
    if (!variable_struct_exists(_p,"version") || !variable_struct_exists(_p,"rig")
        || !variable_struct_exists(_p,"name") || !variable_struct_exists(_p,"outfit")
        || !variable_struct_exists(_p,"shirt") || !variable_struct_exists(_p,"jeans")
        || !variable_struct_exists(_p,"dress")) return false;
    if (_p.version != 1 || _p.rig != "juni-11-v1" || !is_string(_p.name)
        || string_length(_p.name) < 1 || string_length(_p.name) > 40
        || !is_real(_p.outfit) || (_p.outfit != 0 && _p.outfit != 1)) return false;
    return juni_character_rgb_valid(_p.shirt) && juni_character_rgb_valid(_p.jeans)
        && juni_character_rgb_valid(_p.dress);
}

function juni_character_read_text(_path) {
    if (!file_exists(_path)) return undefined;
    try {
        var _file = file_text_open_read(_path), _text = "";
        while (!file_text_eof(_file)) {
            _text += file_text_read_string(_file);
            file_text_readln(_file);
            if (string_length(_text) > 8192) { file_text_close(_file); return undefined; }
        }
        file_text_close(_file);
        return _text;
    } catch (_exception) { return undefined; }
}

function juni_character_read(_id) {
    if (!juni_character_id_valid(_id)) return undefined;
    var _text = juni_character_read_text(juni_character_root() + _id + "/character.json");
    if (is_undefined(_text)) return undefined;
    try {
        var _p = json_parse(_text);
        return juni_character_valid(_p) ? _p : undefined;
    } catch (_exception) { return undefined; }
}

function juni_character_official(_j) {
    var _s = _j.mesh.variants.shirt[0], _p = _j.mesh.variants.jeans[0], _d = _j.mesh.variants.dress[0];
    return {version:1,rig:"juni-11-v1",name:"Juni",outfit:0,
        shirt:[_s[0],_s[1],_s[2]],jeans:[_p[0],_p[1],_p[2]],dress:[_d[0],_d[1],_d[2]]};
}

// Prepare artwork before changing either the live character or saved selection.
function juni_character_prepare_art(_id) {
    if (_id == "") return {front:spr_juni_head, back:spr_juni_head_back, dynamic:false};
    if (!juni_character_id_valid(_id)) return undefined;
    var _dir = juni_character_root() + _id + "/", _front = -1, _back = -1;
    if (!file_exists(_dir+"head_front.png") || !file_exists(_dir+"head_back.png")) return undefined;
    try {
        _front = sprite_add(_dir+"head_front.png",1,false,false,0,0);
        _back = sprite_add(_dir+"head_back.png",1,false,false,0,0);
        if (sprite_exists(_front) && sprite_exists(_back)
            && sprite_get_width(_front) == 512 && sprite_get_height(_front) == 512
            && sprite_get_width(_back) == 512 && sprite_get_height(_back) == 512)
            return {front:_front, back:_back, dynamic:true};
    } catch (_exception) { }
    if (sprite_exists(_front)) sprite_delete(_front);
    if (sprite_exists(_back)) sprite_delete(_back);
    return undefined;
}

function juni_character_discard_art(_art) {
    if (is_struct(_art) && _art.dynamic) {
        if (sprite_exists(_art.front)) sprite_delete(_art.front);
        if (sprite_exists(_art.back)) sprite_delete(_art.back);
    }
}

function juni_character_apply(_j, _p, _id, _art = undefined) {
    if (!juni_character_valid(_p)) return false;
    if (is_undefined(_art)) _art = juni_character_prepare_art(_id);
    if (is_undefined(_art)) return false;
    juni_character_release_art(_j);
    _j.character_front = _art.front; _j.character_back = _art.back;
    _j.character_dynamic = _art.dynamic;
    _j.mesh.variants.shirt[0] = [_p.shirt[0],_p.shirt[1],_p.shirt[2]];
    _j.mesh.variants.jeans[0] = [_p.jeans[0],_p.jeans[1],_p.jeans[2]];
    _j.mesh.variants.dress[0] = [_p.dress[0],_p.dress[1],_p.dress[2]];
    _j.shirt = 0; _j.jeans = 0; _j.dress = 0; _j.outfit = _p.outfit;
    _j.character_id = _id; _j.character_name = _p.name;
    juni_surfaces_free(_j);
    return true;
}

function juni_character_release_art(_j) {
    if (variable_struct_exists(_j,"character_dynamic") && _j.character_dynamic) {
        if (sprite_exists(_j.character_front)) sprite_delete(_j.character_front);
        if (sprite_exists(_j.character_back)) sprite_delete(_j.character_back);
    }
    _j.character_dynamic = false;
}

function juni_character_init(_j) {
    _j.character_front = spr_juni_head; _j.character_back = spr_juni_head_back; _j.character_dynamic = false;
    _j.character_official = juni_character_official(_j);
    var _selection = juni_character_selected_id();
    var _p = juni_character_read(_selection);
    if (!is_undefined(_p) && juni_character_apply(_j,_p,_selection)) return true;
    return juni_character_apply(_j,_j.character_official,"");
}

function juni_character_refresh(_j) {
    var _selection = juni_character_selected_id();
    var _p = juni_character_read(_selection);
    if (!is_undefined(_p) && juni_character_apply(_j,_p,_selection)) return true;
    return juni_character_apply(_j,_j.character_official,"");
}

function juni_character_list() {
    var _ids = [""], _root = juni_character_root();
    if (os_type != os_windows || !directory_exists(_root)) return _ids;
    var _name = file_find_first(_root + "*",fa_directory);
    while (_name != "") {
        if (juni_character_id_valid(_name) && directory_exists(_root + _name)
            && file_exists(_root + _name + "/character.json")) array_push(_ids,_name);
        _name = file_find_next();
    }
    file_find_close();
    return _ids;
}

// Two independently recoverable records keep the previously verified choice if
// the next write is interrupted. The old single-file selection stays untouched.
function juni_character_selection_record(_path) {
    var _text = juni_character_read_text(_path);
    if (is_undefined(_text)) return undefined;
    try {
        var _record = json_parse(_text);
        if (!is_struct(_record) || !variable_struct_exists(_record,"version") || _record.version != 1
            || !variable_struct_exists(_record,"serial") || !is_real(_record.serial)
            || _record.serial < 1 || _record.serial > 1000000000 || floor(_record.serial) != _record.serial
            || !variable_struct_exists(_record,"id") || !is_string(_record.id)
            || (_record.id != "" && !juni_character_id_valid(_record.id))) return undefined;
        return _record;
    } catch (_exception) { return undefined; }
}

function juni_character_selected_id() {
    var _a = juni_character_selection_record(game_save_id + "juni_character_selection_a.json");
    var _b = juni_character_selection_record(game_save_id + "juni_character_selection_b.json");
    if (!is_undefined(_a) && (is_undefined(_b) || _a.serial >= _b.serial)) return _a.id;
    if (!is_undefined(_b)) return _b.id;
    var _old = juni_character_read_text(game_save_id + "juni_character_selection.txt");
    return !is_undefined(_old) && juni_character_id_valid(_old) ? _old : "";
}

function juni_character_save_selection(_id) {
    var _path_a = game_save_id + "juni_character_selection_a.json";
    var _path_b = game_save_id + "juni_character_selection_b.json";
    var _a = juni_character_selection_record(_path_a), _b = juni_character_selection_record(_path_b);
    var _serial_a = is_undefined(_a) ? 0 : _a.serial, _serial_b = is_undefined(_b) ? 0 : _b.serial;
    var _serial = max(_serial_a,_serial_b)+1;
    if (_serial > 1000000000) return false;
    var _target = _serial_a <= _serial_b ? _path_a : _path_b;
    try {
        var _file = file_text_open_write(_target);
        if (_file < 0) return false;
        file_text_write_string(_file,json_stringify({version:1,serial:_serial,id:_id}));
        file_text_close(_file);
        var _saved = juni_character_selection_record(_target);
        return !is_undefined(_saved) && _saved.serial == _serial && _saved.id == _id;
    } catch (_exception) { return false; }
}

function juni_character_select(_j, _id) {
    if (_id != "" && !juni_character_id_valid(_id)) return "Invalid character folder name.";
    var _p = _id == "" ? _j.character_official : juni_character_read(_id);
    if (is_undefined(_p)) return "Character file is invalid. The previous character is unchanged.";
    var _art = juni_character_prepare_art(_id);
    if (is_undefined(_art)) return "Head PNGs must both be valid 512 x 512 images. The previous character is unchanged.";
    if (!juni_character_save_selection(_id)) {
        juni_character_discard_art(_art);
        return "Selection could not be saved. The previous character is unchanged.";
    }
    juni_character_apply(_j,_p,_id,_art);
    return "Selected " + _p.name + ". Gameplay updates when the viewer closes.";
}

function juni_character_ensure_folders() {
    if (os_type != os_windows) return false;
    try {
        if (!directory_exists(juni_character_root())) directory_create(juni_character_root());
        if (!directory_exists(juni_character_backup_root())) directory_create(juni_character_backup_root());
        return directory_exists(juni_character_root()) && directory_exists(juni_character_backup_root());
    } catch (_exception) { return false; }
}

function juni_character_write_new(_path, _text) {
    if (file_exists(_path)) return false;
    try {
        var _file = file_text_open_write(_path);
        file_text_write_string(_file,_text);
        file_text_close(_file);
        var _saved = juni_character_read_text(_path);
        return !is_undefined(_saved) && _saved == _text;
    } catch (_exception) { return false; }
}

function juni_character_binary_equal(_a, _b) {
    if (!file_exists(_a) || !file_exists(_b)) return false;
    var _a_buffer = buffer_load(_a), _b_buffer = buffer_load(_b);
    if (_a_buffer < 0 || _b_buffer < 0) {
        if (_a_buffer >= 0) buffer_delete(_a_buffer);
        if (_b_buffer >= 0) buffer_delete(_b_buffer);
        return false;
    }
    var _size = buffer_get_size(_a_buffer), _same = _size == buffer_get_size(_b_buffer);
    for (var _i = 0; _same && _i < _size; ++_i)
        _same = buffer_peek(_a_buffer,_i,buffer_u8) == buffer_peek(_b_buffer,_i,buffer_u8);
    buffer_delete(_a_buffer); buffer_delete(_b_buffer);
    return _same;
}

function juni_character_save_starter_art(_source, _path) {
    if (file_exists(_path)) return false;
    var _sprite = sprite_duplicate(_source);
    if (!sprite_exists(_sprite)) return false;
    try { sprite_save(_sprite,0,_path); }
    catch (_exception) { sprite_delete(_sprite); return false; }
    sprite_delete(_sprite);
    return file_exists(_path);
}

function juni_character_create_copy(_j) {
    if (!juni_character_ensure_folders()) return "Could not create character and backup folders.";
    var _id = "";
    for (var _i = 1; _i <= 9999; ++_i) {
        var _candidate = "Juni-copy-" + string(_i);
        if (!directory_exists(juni_character_root()+_candidate)
            && !directory_exists(juni_character_backup_root()+_candidate)) { _id = _candidate; break; }
    }
    if (_id == "") return "No unused copy folder name was found.";
    var _p = _j.character_official;
    var _text = "{\"version\":1,\"rig\":\"juni-11-v1\",\"name\":\"Juni Copy\",\"outfit\":0,"
        + "\"shirt\":" + json_stringify(_p.shirt) + ",\"jeans\":" + json_stringify(_p.jeans)
        + ",\"dress\":" + json_stringify(_p.dress) + "}";
    try {
        var _backup = juni_character_backup_root()+_id, _editable = juni_character_root()+_id;
        directory_create(_backup);
        if (!directory_exists(_backup) || !juni_character_write_new(_backup+"/character.json",_text)
            || !juni_character_save_starter_art(spr_juni_head,_backup+"/head_front.png")
            || !juni_character_save_starter_art(spr_juni_head_back,_backup+"/head_back.png"))
            return "Backup creation failed. No editable copy was created.";
        directory_create(_editable);
        if (!directory_exists(_editable)) return "Editable folder failed. The backup was kept.";
        file_copy(_backup+"/head_front.png",_editable+"/head_front.png");
        file_copy(_backup+"/head_back.png",_editable+"/head_back.png");
        if (!juni_character_binary_equal(_backup+"/head_front.png",_editable+"/head_front.png")
            || !juni_character_binary_equal(_backup+"/head_back.png",_editable+"/head_back.png")
            || !juni_character_write_new(_editable+"/character.json",_text))
            return "Editable copy verification failed. The backup was kept.";
        var _result = juni_character_select(_j,_id);
        if (_j.character_id != _id) return "Copy and backup created. " + _result;
        return "Created " + _id + " and a separate verified backup. " + _result;
    } catch (_exception) { return "Copy failed. Existing files were kept."; }
}

function juni_character_open_folder() {
    if (!juni_character_ensure_folders()) return "Folder unavailable. Windows only in this test.";
    try {
        var _folder = string_replace_all(juni_character_root(),"/","\\");
        var _safe = string_replace_all(_folder,"\"","\"\"");
        var _pid = execute_shell("explorer","\"" + _safe + "\"");
        return _pid > 0 ? "Asked Explorer to open the custom characters folder." : "Could not open folder. Copy its displayed path.";
    } catch (_exception) { return "Could not open folder. Copy its displayed path."; }
}
