varying vec4 v_Colour;
varying vec2 v_UV;
varying float v_Depth;
varying float v_DebugUpperWeight;
uniform float u_Texture;
uniform float u_Data;
uniform float u_Debug;
uniform float u_DebugSplit;
uniform vec3 u_DebugLowerColour;
uniform float u_Region;
uniform float u_HeadPlane;
uniform vec3 u_InkColor;
uniform vec3 u_SkinColor;
uniform float u_FrontHead;
void main() {
    if (u_Data > 0.5) {
        if (u_HeadPlane > 0.5 && texture2D(gm_BaseTexture,v_UV).a < 0.05) discard;
        float depth = clamp(v_Depth,0.0,0.99999);
        vec2 encoded = vec2(depth,fract(depth*255.0));
        encoded.x -= encoded.y/255.0;
        gl_FragColor = vec4(u_Region,encoded,1.0);
        return;
    }
    if (u_Debug > 0.5) {
        float alpha = 1.0;
        if (u_Texture > 0.5) {
            alpha = texture2D(gm_BaseTexture,v_UV).a;
            if (alpha < 0.05) discard;
        }
        vec3 debugColour = v_Colour.rgb;
        if (u_DebugSplit > 0.5 && v_DebugUpperWeight < 0.5) debugColour = u_DebugLowerColour;
        gl_FragColor = vec4(debugColour,alpha);
        return;
    }
    vec4 colour = v_Colour;
    if (u_Texture > 0.5) {
        vec4 tex = texture2D(gm_BaseTexture,v_UV);
        if (tex.a < 0.05) discard;
        if (u_HeadPlane > 0.5) {
            // Narrow near-navy range; keep alpha and softly transition edge colours.
            float ink = (1.0-smoothstep(0.04,0.18,tex.r))
                * (1.0-smoothstep(0.25,0.35,tex.g))
                * (1.0-smoothstep(0.43,0.53,tex.b))
                * smoothstep(-0.02,0.04,tex.b-tex.r);
            tex.rgb = mix(tex.rgb,u_InkColor,ink);
            // Flat peach areas of the front drawing share the 3D skin palette.
            // White eyes and dark ink do not satisfy the warm-skin ranges.
            if (u_FrontHead > 0.5 && tex.r > 0.70 && tex.g > 0.60 && tex.b > 0.50
                && tex.r-tex.g > 0.035 && tex.g-tex.b > 0.035) {
                tex.rgb = u_SkinColor;
                if (tex.a > 0.95) tex.a = 1.0;
            }
        }
        colour *= tex;
    }
    gl_FragColor = colour;
}
