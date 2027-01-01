#version 440
#extension GL_GOOGLE_include_directive : enable
// Sekiro: one ink circle, painted as the song goes. Beats throw ink off the brush, a drop sends maple leaves through.
#include "common.glsl"
const vec3 BLOOD = vec3(.70, .06, .04);
vec3 lamp(vec2 q) { return vec3(0.); }
vec3 leaves(vec2 q, vec3 c, int from, int to) {
    float gust = smoothstep(0., .5, drop) * (1. - smoothstep(4., 7., drop));
    for (int k = from; k < to; k++) {
        float f = float(k), sc = 8.5 - 2.1 * f; vec2 z = q * sc + vec2(flow * (.34 + .12 * f), -flow * (.42 + .1 * f) + .5 * sin(q.x * 3. + flow * .5 + f));
        vec2 id = floor(z); float rr = h1(id + f * 31.);
        if (rr < mix(.94, .74, gust)) continue;
        vec2 l = fract(z) - .5 - (vec2(h1(id + 5.), h1(id + 9.)) - .5) * .35;
        l = rot(rr * 40. + flow * (.5 + rr)) * l; l.y /= max(.35, abs(cos(flow * .9 + rr * 30.)));
        float a = atan(l.x, -l.y), lobe = abs(cos(a * 2.5)), R = .25 * (.22 + .60 * lobe * lobe + .18 * pow(lobe, 9.) + .05 * abs(cos(a * 12.5))) * (.66 + .34 * cos(a));
        float d = min(length(l) - R, max(abs(l.x) - .006, abs(l.y - .09) - .09));
        c = mix(c, mix(vec3(.80, .07, .05), vec3(.45, .02, .03), h1(id + 2.)), smoothstep(px * sc, -px * sc, d));
    }
    return c;
}
vec3 behind(vec2 q, vec3 c) {
    vec3 ink = drawing.rgb;
    c *= .97 + .05 * vn(q * 240.);
    vec2 z = (q - at.xy) / at.z; float r = length(z), a = fract(atan(z.x, -z.y) / TAU + .3);   // starts on the left
    float wet = fbm(z * 3.1 + 2.), fine = fbm(z * 13.);
    // the circle breathes: each note swells its part of the ring
    float v = sp(abs(a * 2. - 1.)) * live;
    float R = 1. + (.5 - a) * .05 + (vn(vec2(a * 6., 3.)) - .5) * .07, w = .105 + .055 * sin(a * 3.1416) + .035 * vn(vec2(a * 9., 8.)) + .09 * v;
    float k = (r - R) / w, st = vn(vec2(k * 15. + 40., a * 7.)) * .62 + vn(vec2(k * 34., a * 19. + 5.)) * .38;
    float head = pr + (st - .5) * .035, done = smoothstep(head + .002, head - .002, a) * smoothstep(-.004, .010, a - st * .014);
    float dry = smoothstep(.45, 1.02, a) * .55 + .18 * smoothstep(.55, 1., abs(k));
    float body = smoothstep(1., .82, abs(k) + (fine - .47) * .35) * smoothstep(dry - .10, dry + .10, st + .16 * (1. - a));
    // wash that bleeds out of the wet ink
    float out_ = max(abs(k) - .8, 0.) * w; float bleed = exp(-out_ * (17. - 11. * v)) * smoothstep(.30, .62, wet + .16) * (.20 + .45 * v);
    float ghost = exp(-pow((r - 1.) / .010, 2.)) * smoothstep(.40, .55, vn(vec2(a * 160., 1.))) * .55;
    c = mix(c, ink, max(ghost, max(bleed, 0.) * done));
    c = mix(c, mix(ink, ink + .10, st), body * done * .96);
    // ink thrown off the brush
    float ha = (pr - .3) * TAU; vec2 h = at.xy + vec2(sin(ha), -cos(ha)) * at.z;
    for (int i = 0; i < 4; i++) {
        float g = age(i); if (g > 3.5) continue;
        float id = count - float(i), gone = 1. - smoothstep(2., 3.5, g), go = eo(g / .32); vec2 b = q - h; float bl = length(b);
        if (bl > .40) continue;
        float sd = 9.; float turn = h1(vec2(id, 1.)) * TAU;
        for (int j = 0; j < 8; j++) {
            float fj = float(j), ang = turn + (h1(vec2(id, fj + 2.)) - .5) * 2.6, far = (.05 + .27 * pow(h1(vec2(id, fj + 20.)), 1.6)) * go;
            vec2 e = vec2(cos(ang), sin(ang)), y = b - e * far; float al = dot(y, e), rad = (.0035 + .013 * pow(h1(vec2(id, fj + 40.)), 3.)) * (1.2 - far * 1.5);
            y -= e * al * (al < 0. ? .72 : .2);   // a tail back to the brush
            sd = min(sd, length(y) - rad + (fine - .47) * .006);
        }
        vec3 col = mod(id, 3.) < .5 ? BLOOD : ink;
        c = mix(c, col, smoothstep(px, -px, sd) * gone);
        c = mix(c, col, exp(-max(sd, 0.) * 130.) * .22 * gone);
    }
    // the brush's place in the song: a red seal
    c = mix(c, BLOOD, smoothstep(px, -px, length(q - h) - .013 - .008 * bass + (fine - .47) * .012));
    return leaves(q, c, 0, 2);
}
vec3 infront(vec2 q, vec3 c, float m) { return leaves(q, c, 2, 3); }
#include "stage.glsl"
