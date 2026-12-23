varying vec2 v_UV;
uniform vec2 u_Step;
uniform vec2 u_InnerStep;
uniform vec2 u_AA;
uniform float u_Contours;
uniform sampler2D u_Regions;
uniform vec3 u_InkColor;
uniform float u_HeadStudy;
uniform vec4 u_Tint;
float region(vec4 data) { return floor(data.r*255.0+0.5); }
float depth(vec4 data) { return data.g+data.b/255.0; }
float headArt(vec4 data) {
    float id = region(data);
    return step(17.5,id)*(1.0-step(19.5,id));
}
float bodyCoverage(vec2 uv) {
    float alpha = texture2D(gm_BaseTexture,uv).a;
    if (u_HeadStudy > 0.5) {
        vec4 data = texture2D(u_Regions,uv);
        // Filtering can extend art beyond its discrete region mask. Those
        // pixels must not become a source for the generated body outline.
        alpha *= step(0.5,region(data))*(1.0-headArt(data));
    }
    return alpha;
}
float hair(float id) { return step(1.5,id)*(1.0-step(6.5,id)); }
float same(float a, float b) { return 1.0-step(0.5,abs(a-b)); }
float edge(vec4 center, vec2 uv, vec2 offset) {
    vec4 other = texture2D(u_Regions,uv+offset);
    float a = region(center), b = region(other);
    float lo = min(a,b), hi = max(a,b);
    float valid = step(0.5,center.a)*step(0.5,other.a)*step(0.5,hi-lo);
    // Selected hair and limb groups, including the two feet.
    float selected = max(step(1.5,lo)*(1.0-step(11.5,hi)),
        step(6.5,lo)*(1.0-step(17.5,hi)));
    float cuff = max(1.0-step(0.5,abs(lo-8.0)),1.0-step(0.5,abs(lo-10.0)))
        *(1.0-step(0.5,abs(hi-lo-1.0)));
    selected *= 1.0-cuff;
    // Keep the crown/fringe construction join with its authored swept line.
    selected *= 1.0-same(lo,3.0)*same(hi,4.0);
    // Contact borders need no depth jump. Ink belongs to the lower-ID side once.
    float contact = max(same(lo,12.0)*same(hi,14.0),same(lo,13.0)*same(hi,15.0));
    contact = max(contact,max(same(lo,14.0)*same(hi,16.0),same(lo,15.0)*same(hi,17.0)));
    float material = contact*step(0.5,b-a);
    // Hair-side ink at skin boundaries. Other overlaps use the nearer side.
    float hair_skin = hair(a)*(1.0-step(0.5,abs(b-1.0)));
    float overlap = selected*(1.0-contact)*step(0.0012,depth(other)-depth(center));
    // Draw this border on the clothing side only. The rear hair is a
    // drawing with its own ink and must not receive an added outline.
    float shoulder = max(same(a,7.0),max(same(a,8.0),same(a,10.0)));
    float hair_shoulder = shoulder*same(b,18.0)*step(0.0012,depth(other)-depth(center));
    return valid*max(hair_shoulder,max(hair_skin,max(material,overlap)));
}
// Give only the skin side of the rear-hair contact a little more reach so
// the edge survives the character surface being downsampled on screen.
float hairNeck(vec4 center, vec2 uv, vec2 offset) {
    vec4 other = texture2D(u_Regions,uv+offset);
    return step(0.5,center.a)*step(0.5,other.a)*same(region(center),1.0)
        *same(region(other),18.0)*step(0.0012,depth(other)-depth(center));
}
float contour(vec2 uv) {
    vec4 data = texture2D(u_Regions,uv);
    float line = max(edge(data,uv,vec2(u_InnerStep.x,0.0)),edge(data,uv,vec2(-u_InnerStep.x,0.0)));
    line = max(line,max(edge(data,uv,vec2(0.0,u_InnerStep.y)),edge(data,uv,vec2(0.0,-u_InnerStep.y))));
    vec2 neckStep = u_InnerStep*2.5;
    float neck = max(hairNeck(data,uv,vec2(neckStep.x,0.0)),hairNeck(data,uv,vec2(-neckStep.x,0.0)));
    neck = max(neck,max(hairNeck(data,uv,vec2(0.0,neckStep.y)),hairNeck(data,uv,vec2(0.0,-neckStep.y))));
    return max(line,neck);
}
void main() {
    vec4 c = texture2D(gm_BaseTexture,v_UV);
    // The drawings have their own outlines. Never add generated ink to them.
    if (u_HeadStudy > 0.5) {
        vec4 here = texture2D(u_Regions,v_UV);
        float nearby = max(max(headArt(texture2D(u_Regions,v_UV+vec2(u_Step.x,0.0))),
            headArt(texture2D(u_Regions,v_UV-vec2(u_Step.x,0.0)))),
            max(headArt(texture2D(u_Regions,v_UV+vec2(0.0,u_Step.y))),
                headArt(texture2D(u_Regions,v_UV-vec2(0.0,u_Step.y)))));
        if (headArt(here) > 0.5 || (region(here) < 0.5 && c.a > 0.0 && nearby > 0.5)) {
            gl_FragColor = vec4(c.rgb*u_Tint.rgb*u_Tint.a,c.a*u_Tint.a);
            return;
        }
    }
    float outer = max(max(bodyCoverage(v_UV+vec2(u_Step.x,0.0)),bodyCoverage(v_UV-vec2(u_Step.x,0.0))),
        max(bodyCoverage(v_UV+vec2(0.0,u_Step.y)),bodyCoverage(v_UV-vec2(0.0,u_Step.y))));
    outer = max(outer,bodyCoverage(v_UV+u_Step*0.7071));
    outer = max(outer,bodyCoverage(v_UV-u_Step*0.7071));
    outer = max(outer,bodyCoverage(v_UV+u_Step*vec2(0.7071,-0.7071)));
    outer = max(outer,bodyCoverage(v_UV+u_Step*vec2(-0.7071,0.7071)));
    outer = max(outer,bodyCoverage(v_UV+vec2(u_Step.x*0.5,0.0)));
    outer = max(outer,bodyCoverage(v_UV-vec2(u_Step.x*0.5,0.0)));
    outer = max(outer,bodyCoverage(v_UV+vec2(0.0,u_Step.y*0.5)));
    outer = max(outer,bodyCoverage(v_UV-vec2(0.0,u_Step.y*0.5)));
    // Keep unclassified filtered artwork as-is when no 3D body is nearby.
    // Re-premultiplying it as body ink can create a translucent fringe.
    if (u_HeadStudy > 0.5 && region(texture2D(u_Regions,v_UV)) < 0.5 && outer < 0.001) {
        gl_FragColor = vec4(c.rgb*u_Tint.rgb*u_Tint.a,c.a*u_Tint.a);
        return;
    }
    vec3 ink = u_InkColor;
    float interior = 0.0;
    if (u_Contours > 0.5 && c.a > 0.0) {
        // Sample coverage at four final-screen subpixels without blending IDs.
        interior = (contour(v_UV+u_AA)+contour(v_UV-u_AA)
            +contour(v_UV+u_AA*vec2(1.0,-1.0))+contour(v_UV+u_AA*vec2(-1.0,1.0)))*0.25;
    }
    c.rgb = mix(c.rgb,ink,interior);
    float alpha = max(c.a,outer);
    gl_FragColor = vec4(mix(ink,c.rgb,c.a)*alpha*u_Tint.rgb*u_Tint.a,alpha*u_Tint.a);
}
