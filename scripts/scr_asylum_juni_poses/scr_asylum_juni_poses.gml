// Gameplay and the animation viewer share these definitions. Add each new
// pose here and implement its evaluator in asylum_juni_pose below.
function asylum_juni_animations() {
    static definitions = [
        {name:"idle", frames:4, loop:true, seconds:4, yaw:-20},
        {name:"walk", frames:15, loop:true, seconds:0.9, yaw:-20},
        {name:"run", frames:11, loop:true, seconds:0.65, yaw:-60},
        {name:"jump", frames:7, loop:false, seconds:0.7, yaw:-60},
        {name:"fall", frames:9, loop:false, seconds:0.7, yaw:-20},
        {name:"attack", frames:17, loop:false, seconds:0.6, yaw:-20},
        {name:"crouch", frames:7, loop:false, seconds:0.6, yaw:-60},
        {name:"crawl", frames:8, loop:true, seconds:1, yaw:-60},
        {name:"slide", frames:5, loop:false, seconds:0.6, yaw:-60},
        {name:"damaged", frames:2, loop:false, seconds:0.5, yaw:-20},
        {name:"death", frames:1, loop:false, seconds:1, yaw:-60},
        {name:"kick", frames:2, loop:false, seconds:0.5, yaw:-60},
        {name:"ledge", frames:5, loop:false, seconds:0.7, yaw:-60},
        {name:"swim", frames:1, loop:false, seconds:1, yaw:-60},
        {name:"landing", frames:1, loop:false, seconds:0.1, yaw:-60}
    ];
    return definitions;
}

function asylum_juni_animation_for_name(_name) {
    var _definitions = asylum_juni_animations();
    for (var _i = 0; _i < array_length(_definitions); ++_i)
        if (_definitions[_i].name == _name) return _definitions[_i];
    return undefined;
}

function asylum_juni_frame_count(_name) {
    var _definition = asylum_juni_animation_for_name(_name);
    return is_undefined(_definition) ? 1 : _definition.frames;
}

// Match sprite_index changes: keep a valid frame, otherwise start at zero.
function asylum_juni_set_state(_name) {
    if (asylum_juni_state == _name) return;
    asylum_juni_state = _name;
    if (floor(asylum_juni_frame) >= asylum_juni_frame_count(_name) || asylum_juni_frame < 0)
        asylum_juni_frame = 0;
}

// Piecewise smooth pose controls. Keys are normalized animation-frame positions.
// This accepts a backwards-moving phase too, as used to stand up after sliding.
function asylum_juni_curve(_phase, _keys) {
    var _t = clamp(_phase,0,1);
    if (_t <= _keys[0][0]) return _keys[0][1];
    for (var _i = 1; _i < array_length(_keys); ++_i) {
        if (_t <= _keys[_i][0]) {
            var _span = max(0.00001,_keys[_i][0]-_keys[_i-1][0]);
            var _u = clamp((_t-_keys[_i-1][0])/_span,0,1);
            _u = _u*_u*(3-2*_u);
            return lerp(_keys[_i-1][1],_keys[_i][1],_u);
        }
    }
    return _keys[array_length(_keys)-1][1];
}

// Approximate the original 2D silhouettes without changing gameplay or collision.
// Bones: root, spine, head, left upper/lower arm, right upper/lower arm,
// left thigh/shin, right thigh/shin. Negative shin X bends the knees correctly.
// One-shot phases span the first through last timing frames. Cycles use 0..<1.
function asylum_juni_pose(_j, _state, _phase) {
    var _t = clamp(_phase,0,1), _wave = sin(_t*2*pi);
    var _a = array_create(11,0), _ay = array_create(11,0), _az = array_create(11,0);
    var _head = 0, _sx = 1, _sz = 1;
    var _body_x = 0, _body_y = 0, _body_z = 0;
    var _body_rx = 0, _body_ry = 0, _body_rz = 0;

    switch (_state) {
        case "idle":
            // Fold both arms in front of the chest, with the elbows down.
            _a[3] = 48; _ay[3] = 20;
            _a[4] = 79; _ay[4] = 35; _az[4] = -35;
            _a[5] = 48; _ay[5] = -20;
            _a[6] = 79; _ay[6] = -35; _az[6] = 35;
            _head = _wave*.2;
            _sz = 1+0.008*_wave;
            break;
        case "walk":
            // Walk keeps the original character's guarded upper-body silhouette.
            _a[3] = 48; _ay[3] = 20;
            _a[4] = 79; _ay[4] = 35; _az[4] = -35;
            _a[5] = 48; _ay[5] = -20;
            _a[6] = 79; _ay[6] = -35; _az[6] = 35;
            _a[7] = _wave*22; _a[9] = -_wave*22;
            _a[8] = -max(0,-_wave)*24; _a[10] = -max(0,_wave)*24;
            _head = -_wave*1.5; _sz = 1-abs(sin(_t*4*pi))*.018;
            break;
        case "run":
            // Bigger alternating stride and pumping arms than the walk.
            // Its first source frame begins in a wide stride.
            _wave = cos(_t*2*pi);
            var _trail_bend = sin(_t*2*pi);
            _a[7] = _wave*65; _a[9] = -_wave*65;
            // The forward knee lifts; the trailing knee bends as the legs pass.
            _a[8] = -max(max(0,_wave)*65,max(0,-_trail_bend)*50);
            _a[10] = -max(max(0,-_wave)*65,max(0,_trail_bend)*50);
            // The forearms bend forwards, and the elbows stay outside the shirt.
            _a[3] = -_wave*30; _a[5] = _wave*30;
            _ay[3] = -20; _ay[5] = 20;
            _a[4] = 105; _a[6] = 105;
            _body_ry = -6; _head = -_wave*2;
            _sz = 1-abs(sin(_t*4*pi))*.025;
            break;
        case "jump":
            // Frame 0 starts guarded and frames 2Ã¢â‚¬â€œ6 relax the arms down.
            var _release = asylum_juni_curve(_t,[[0,0],[.35,1],[1,1]]);
            _a[3] = lerp(48,8,_release); _ay[3] = lerp(20,-15,_release);
            _a[4] = lerp(79,0,_release); _ay[4] = lerp(35,0,_release); _az[4] = lerp(-35,0,_release);
            _a[5] = lerp(48,8,_release); _ay[5] = lerp(-20,15,_release);
            _a[6] = lerp(79,0,_release); _ay[6] = lerp(-35,0,_release); _az[6] = lerp(35,0,_release);
            _a[7] = -12; _a[9] = 10; _a[8] = -20; _a[10] = -16;
            _sz = 1.02;
            break;
        case "fall":
            // Arms lift from low to overhead and the final pose holds.
            var _raise = asylum_juni_curve(_t,[[0,0],[.5,1],[1,1]]);
            _a[3] = 8; _a[5] = 8;
            _ay[3] = lerp(-30,-135,_raise); _ay[5] = lerp(30,135,_raise);
            _a[4] = 5; _a[6] = 5;
            _a[7] = -8; _a[9] = 8; _a[8] = -16; _a[10] = -16;
            break;
        case "attack":
            // Wind-up, overhead swing, follow-through and recovery follow 17 frames.
            var _swing = asylum_juni_curve(_t,[[0,0],[.38,.15],[.56,1],[.69,-.55],[.87,-.25],[1,0]]);
            var _overhead = asylum_juni_curve(_t,[[0,0],[.35,0],[.44,1],[.56,1],[.7,0],[1,0]]);
            // Raise the holding arm beside the head during the overhead frames.
            _a[3] = lerp(45+90*_swing,0,_overhead); _ay[3] = lerp(-10,-110,_overhead);
            _a[4] = lerp(20+60*max(0,_swing),10,_overhead);
            _a[5] = 45+90*_swing; _ay[5] = 10;
            _a[6] = 20+60*max(0,_swing);
            _body_ry = asylum_juni_curve(_t,[[0,0],[.5,4],[.69,-23],[.87,-10],[1,0]]);
            _a[7] = asylum_juni_curve(_t,[[0,0],[.56,0],[.69,12],[1,0]]);
            _a[8] = -max(0,_a[7])*.6;
            break;
        case "crouch":
            // Low, asymmetric crouch with one hand toward the ground.
            _body_ry = -35;
            // A kneel puts the thighs down and folds the lower legs back.
            _a[7] = 0; _a[9] = 8; _a[8] = -90; _a[10] = -98;
            _a[3] = 15; _a[4] = 10; _a[5] = 0; _a[6] = 0;
            _ay[3] = -20; _ay[5] = 20;
            _head = -4; _sz = .68;
            break;
        case "crawl":
            // Horizontal prone silhouette; small alternation, not a standing walk.
            _body_ry = -80;
            _a[7] = _wave*8; _a[9] = -_wave*8;
            _a[8] = -8-max(0,-_wave)*12; _a[10] = -8-max(0,_wave)*12;
            _a[3] = 165+_wave*5; _a[5] = 165-_wave*5;
            _ay[3] = -15; _ay[5] = 15;
            _a[4] = 10; _a[6] = 10; _head = -4;
            break;
        case "slide":
            // Sprite frames 0Ã¢â‚¬â€œ4 descend into a reclined pose. Reverse phase rises.
            var _down = asylum_juni_curve(_t,[[0,0],[.25,.25],[.5,.52],[.75,.78],[1,1]]);
            _body_ry = 78*_down;
            _a[7] = 12*_down; _a[9] = 18*_down;
            _a[8] = -32*_down; _a[10] = -24*_down;
            _a[3] = lerp(48,5,_down); _ay[3] = lerp(20,-15,_down);
            _a[4] = lerp(79,10,_down); _ay[4] = lerp(35,0,_down); _az[4] = lerp(-35,0,_down);
            _a[5] = lerp(48,5,_down); _ay[5] = lerp(-20,15,_down);
            _a[6] = lerp(79,10,_down); _ay[6] = lerp(-35,0,_down); _az[6] = lerp(35,0,_down);
            _head = 5*_down;
            break;
        case "damaged":
            _ay[3] = -32; _ay[5] = 32; _a[3] = 10; _a[5] = 10;
            _a[4] = 12; _a[6] = 12;
            _a[7] = -28; _a[9] = 28; _a[8] = -18; _a[10] = -18;
            _head = asylum_juni_curve(_t,[[0,-6],[1,6]]);
            break;
        case "death":
            // Static approximation. The original drawing's expression is separate art.
            _body_ry = -5; _a[3] = 0; _a[5] = 0;
            // Seated approximation with legs folded in front of the torso.
            _a[7] = 75; _a[9] = 80; _a[8] = -150; _a[10] = -155;
            _sz = .82; _head = 8;
            break;
        case "kick":
            var _kick = asylum_juni_curve(_t,[[0,0],[1,1]]);
            _a[7] = lerp(-18,65,_kick); _a[8] = lerp(-35,-5,_kick);
            _a[9] = -12; _a[10] = -20;
            _ay[3] = -22; _ay[5] = 22; _a[4] = 10; _a[6] = 10;
            _body_ry = 8*_kick;
            break;
        case "ledge":
            // Arms reach up first, then extend forward and hold.
            var _reach = asylum_juni_curve(_t,[[0,0],[.5,1],[1,1]]);
            _a[3] = lerp(130,90,_reach); _a[5] = lerp(130,90,_reach);
            _a[4] = -5; _a[6] = -5;
            _a[7] = -12; _a[9] = 6; _a[8] = -38; _a[10] = -12;
            break;
        case "swim":
            // Original is a single prone drawing; draw_angle is applied by the game.
            _body_ry = -80;
            _a[3] = 110; _a[5] = 110; _a[4] = -10; _a[6] = -10;
            _a[7] = 4; _a[9] = -4; _a[8] = -8; _a[10] = -8;
            break;
        case "landing":
            // Dedicated short settling pose inspired by the 3D study.
            var _squash = sin(clamp(_t,0,1)*pi);
            _a[7] = 22*_squash; _a[9] = 22*_squash;
            _a[8] = -38*_squash; _a[10] = -38*_squash;
            _a[3] = 48; _ay[3] = 20; _a[4] = 79; _ay[4] = 35; _az[4] = -35;
            _a[5] = 48; _ay[5] = -20; _a[6] = 79; _ay[6] = -35; _az[6] = 35;
            _sx = 1+.08*_squash; _sz = 1-.14*_squash;
            break;
    }
    // Safety boundary for every interpolated pose. Do not bend either knee back.
    _a[8] = min(0,_a[8]); _a[10] = min(0,_a[10]);
    return {angles:_a,angles_y:_ay,angles_z:_az,head:_head,sx:_sx,sz:_sz,
        body_x:_body_x,body_y:_body_y,body_z:_body_z,
        body_rx:_body_rx,body_ry:_body_ry,body_rz:_body_rz};
}
