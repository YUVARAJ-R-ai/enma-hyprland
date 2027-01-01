#version 440
// A candle whose height is the battery. Drawn in the mockup's 90 x 300 space with 60 of room beside it and 120 above for the glow.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float value;
};
vec4 over(vec4 a, vec4 b) { return b + a * (1. - b.a); }
vec4 pm(vec3 c, float a) { return vec4(c * a, a); }
float seg(vec2 p, vec2 a, vec2 b) { vec2 v = b - a; return length(p - a - v * clamp(dot(p - a, v) / dot(v, v), 0., 1.)); }
void main() {
    vec2 p = qt_TexCoord0 * vec2(210., 460.) - vec2(60., 120.);
    float top = mix(262., 10., clamp(value, 0., 1.));
    vec4 o = vec4(0.);
    // what a full candle would be
    float bx = max(abs(p.x - 45.) - 23., abs(p.y - 145.) - 141.), per = abs(p.x - 45.) > 22. ? p.y : p.x;
    o = over(o, pm(vec3(.96, .918, .824), .35 * smoothstep(1., .2, abs(bx)) * step(mod(per, 9.), 3.5) * step(p.y, top)));
    o = over(o, pm(vec3(1., .706, .318), .6 * max(0., 1. - length(p - vec2(45., top - 30.)) / 80.)));
    float w = clamp((p.x - 22.) / 46., 0., 1.);
    vec3 wax = w < .35 ? mix(vec3(.553, .478, .361), vec3(.953, .894, .749), w / .35) : mix(vec3(.953, .894, .749), vec3(.478, .396, .278), (w - .35) / .65);
    float lip = top + 2. * abs(p.x - 45.) / 23.;
    o = over(o, pm(wax, smoothstep(.6, -.6, max(abs(p.x - 45.) - 23., max(lip - p.y, p.y - 286.)))));
    float drip = min(34., 280. - top);
    o = over(o, pm(wax * .92 + .05, smoothstep(.6, -.6, seg(p, vec2(64.5, top + 5.), vec2(68.5, top + drip)) - mix(2.2, 3.6, clamp((p.y - top) / drip, 0., 1.)))));
    o = over(o, pm(vec3(.165, .102, .055), smoothstep(.6, -.6, seg(p, vec2(45., top + 1.), vec2(45., top - 12.)) - 1.5)));
    vec2 f = p - vec2(45., top - 62.);   // flame: 50 high, widest near the bottom
    float v = f.y / 50., hw = 13. * pow(clamp(v, 0., 1.), .85) * sqrt(max(0., 1. - pow(clamp((v - .62) / .38, 0., 1.), 2.)));
    vec3 fl = v < .6 ? mix(vec3(1., .812, .42), vec3(1., .953, .812), v / .6) : mix(vec3(1., .953, .812), vec3(1., .541, .165), (v - .6) / .4);
    o = over(o, pm(fl, smoothstep(.8, -.8, abs(f.x) - hw) * step(0., v) * step(v, 1.)));
    float y = (p.y - 286.) / 12.;
    o = over(o, pm(vec3(.42, .337, .216), smoothstep(.6, -.6, max(abs(p.x - 45.) - mix(41., 32., y), abs(y - .5) * 12. - 6.))));
    fragColor = o * qt_Opacity;
}
