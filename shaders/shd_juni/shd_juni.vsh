attribute vec3 in_Position;
attribute vec3 in_Normal;
attribute vec4 in_Colour;
attribute vec2 in_TextureCoord;
attribute vec3 in_Skin;
varying vec4 v_Colour;
varying vec2 v_UV;
varying float v_Depth;
varying float v_DebugUpperWeight;
uniform mat4 u_Bones[11];
uniform vec4 u_Colour;
uniform float u_Light;
uniform vec4 u_UV;
uniform vec4 u_DepthPlane;
uniform float u_Billboard;
uniform float u_HeadYaw;
uniform float u_HeadDepth;
uniform float u_DebugUpperBone;
uniform float u_DebugUpperRoot;
void main() {
    mat4 skin = u_Bones[int(in_Skin.x)]*in_Skin.z+u_Bones[int(in_Skin.y)]*(1.0-in_Skin.z);
    vec4 point = skin * vec4(in_Position,1.0);
    if (u_Billboard > 1.5) {
        // Keep the 3D neck; align the small front collar opening under the
        // camera-facing head. Fade this adjustment away at profile views.
        float c = cos(u_HeadYaw), s = sin(u_HeadYaw);
        float weight = smoothstep(0.1,0.6,c);
        vec4 pivot = skin * vec4(0.0,0.0,in_Position.z,1.0);
        float cameraDepth = -(sqrt(4.15*4.15*c*c + 7.1*7.1*s*s)+0.10)+u_HeadDepth;
        vec2 screenPlane = vec2(in_Position.x,cameraDepth);
        vec4 aligned = vec4(pivot.xy + vec2(c*screenPlane.x-s*screenPlane.y,
            s*screenPlane.x+c*screenPlane.y),pivot.z,1.0);
        point = mix(point,aligned,weight);
    } else if (u_Billboard > 0.5) {
        vec4 pivot = skin * vec4(0.0,0.0,44.0,1.0);
        float c = cos(u_HeadYaw), s = sin(u_HeadYaw);
        vec2 screenPlane = vec2(in_Position.x,u_HeadDepth);
        point = vec4(pivot.xy + vec2(c*screenPlane.x-s*screenPlane.y,
            s*screenPlane.x+c*screenPlane.y),pivot.z + in_Position.z-46.0,1.0);
    }
    gl_Position = gm_Matrices[MATRIX_WORLD_VIEW_PROJECTION] * point;
    v_Depth = dot(gm_Matrices[MATRIX_WORLD] * point,u_DepthPlane);
    vec3 n = normalize((gm_Matrices[MATRIX_WORLD] * skin * vec4(in_Normal,0.0)).xyz);
    float light = 0.60+0.40*max(0.0,dot(n,normalize(vec3(-0.3,-0.5,0.8))));
    v_Colour = vec4(u_Colour.rgb*mix(1.0,light,u_Light),u_Colour.a);
    v_UV = u_UV.xy+in_TextureCoord*u_UV.zw;
    // Jeans can be held by the root above the thigh. Treat that area as upper.
    float a = max(1.0-step(0.5,abs(in_Skin.x-u_DebugUpperBone)),
        u_DebugUpperRoot*(1.0-step(0.5,abs(in_Skin.x))));
    float b = max(1.0-step(0.5,abs(in_Skin.y-u_DebugUpperBone)),
        u_DebugUpperRoot*(1.0-step(0.5,abs(in_Skin.y))));
    v_DebugUpperWeight = a*in_Skin.z+b*(1.0-in_Skin.z);
}
