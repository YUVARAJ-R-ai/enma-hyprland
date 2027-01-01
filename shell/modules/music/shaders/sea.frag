#version 440
#extension GL_GOOGLE_include_directive : enable
// One Piece: the sound is the sea, cut like a woodblock print. The ship crosses it as the song plays.
#include "common.glsl"
vec3 lamp(vec2 q) { return vec3(0.); }
float rise(float x, float j) {   // height of wave row j above its line
    float dir = mod(j, 2.) < .5 ? 1. : -1., k = 5.2 - .55 * j, ph = x * k + dir * flow * (.55 + .08 * j) + j * 2.1;
    float v = mix(.16, sp(clamp(abs(x * .9 + .25 * sin(j * 2.)), 0., 1.)), live), pk = pow(1. - abs(sin(ph)), 1.3);   // pointed crests, round troughs
    return (.010 + .012 * j) * .8 + (.020 + .012 * j) * (.40 + 4.6 * v) * pk * pk + .006 * sin(x * 17. - flow * 1.3 + j);
}
float row(int j) { return j == 0 ? at.y : at.y + .030 * float(j) + .013 * float(j * j); }
vec3 water(vec2 q, vec3 c, float j) {
    float top = row(int(j)) - rise(q.x, j), d = q.y - top; if (d < -.012) return c;
    vec3 deep = vec3(.05, .20, .36) * (.62 + .10 * j), mid = vec3(.20, .47, .62), foam = vec3(.95, .93, .86);
    float n = fbm(vec2(q.x * 9. + j * 5., q.y * 16. - flow * .25)) - .47;
    vec3 w = deep; float bd = sin(d * (150. - 16. * j) + n * 5. + q.x * 3.);
    w = mix(w, mid, smoothstep(.45, .75, bd) * smoothstep(.17, .02, d)); w = mix(w, foam, smoothstep(.90, .98, bd) * smoothstep(.10, .02, d) * step(.42, vn(q * 34. + j)));
    float cr = d - (.010 + .004 * j) * (.8 + 3. * max(n, -.1)); w = mix(foam, w, smoothstep(-px, px * 2., cr));   // white crest with a torn lower edge
    w = mix(w, vec3(.03, .07, .13), smoothstep(.0014 + px, .0014, abs(cr - .001)) * .8);
    c = mix(c, w, smoothstep(-px, px, d));
    return mix(c, vec3(.03, .07, .13), smoothstep(.0015 + px, .0015, abs(d)));
}
float box(vec2 p, vec2 h) { vec2 e = abs(p) - h; return length(max(e, 0.)) + min(max(e.x, e.y), 0.); }
vec3 ship(vec2 q, vec3 c, vec2 o, float lean) {
    vec2 p = rot(lean) * (q - o) / 1.35; if (abs(p.x) > .13 || p.y < -.20 || p.y > .04) return c;
    vec3 dark = vec3(.10, .05, .03), wood = vec3(.52, .27, .11), cloth = vec3(.95, .88, .72), red = vec3(.72, .13, .07);
    float hy = p.y + .55 * p.x * p.x * 9. * .12 + .012, hull = max(abs(p.x - .004) - .070 + p.y * .75, max(-.022 - p.x * p.x * 3.2 - p.y, p.y - .030));
    float mast = min(box(p - vec2(.004, -.090), vec2(.0016, .085)), min(box(p - vec2(-.044, -.070), vec2(.0013, .055)), box(rot(-.45) * (p - vec2(.082, -.048)), vec2(.026, .0013))));
    c = mix(c, dark, smoothstep(px, -px, mast));
    float gust = .010 + .006 * bass;
    for (int k = 0; k < 3; k++) {
        vec2 s = k == 0 ? p - vec2(.006, -.100) : k == 1 ? p - vec2(-.043, -.078) : p - vec2(.006, -.152); vec2 h = k == 0 ? vec2(.036, .030) : k == 1 ? vec2(.021, .024) : vec2(.022, .013);
        s.x -= gust * (1. - s.y * s.y / (h.y * h.y)); float hx = h.x * (1. + .22 * s.y / h.y), sa = max(abs(s.x) - hx, abs(s.y + .15 * s.x * s.x / h.x) - h.y);
        vec3 col = cloth * (.86 + .14 * smoothstep(-hx, hx, s.x)); if (k == 1) col = mix(col, red, step(.5, fract(s.x / h.x * 1.5 + .25)));
        if (k == 0) { vec2 e = s - vec2(0., .002); float sk = min(length(e) - .0125, box(e - vec2(0., .013), vec2(.007, .005))); vec2 ey = vec2(abs(e.x) - .005, e.y - .001);
            col = mix(col, dark, smoothstep(px, -px, sk)); col = mix(col, cloth, smoothstep(px, -px, length(ey) - .0032)); col = mix(col, red, smoothstep(px, -px, box(e - vec2(0., -.0075), vec2(.0125, .0020))));
            col = mix(col, vec3(.90, .66, .24), smoothstep(px, -px, min(box(e - vec2(0., -.0110), vec2(.019, .0016)), max(length(e - vec2(0., -.011)) - .0115, e.y + .010)))); }   // a straw hat
        c = mix(c, col, smoothstep(px, -px, sa)); c = mix(c, dark, smoothstep(.0011 + px, .0011, abs(sa)));
    }
    vec3 hc = mix(wood, dark, smoothstep(.0, .8, fract(p.y * 95.)) * .55); hc = mix(hc, vec3(.90, .66, .24), smoothstep(px, -px, abs(p.y + .010 + p.x * p.x * 3.2) - .0022));
    c = mix(c, hc, smoothstep(px, -px, hull)); c = mix(c, dark, smoothstep(.0014 + px, .0014, abs(hull)));
    vec2 fl = p - vec2(-.012, -.178 + .003 * sin(p.x * 190. + t * 6.)); c = mix(c, dark, smoothstep(px, -px, box(fl, vec2(.015, .0070))));
    return mix(c, vec3(.90, .66, .24), smoothstep(px, -px, length(p - vec2(.086, -.034)) - .0085));   // the lion's head
}
vec3 behind(vec2 q, vec3 c) {
    float hz = at.y;
    // a low sun with cut rays, breathing on the bass
    vec2 sn = q - vec2(.42 * aspect * .5, hz - .22); float r = length(sn), a = atan(sn.y, sn.x) / TAU;
    float ray = smoothstep(.47, .43, abs(fract(a * 28.) - .5) + .18) * smoothstep(.62 + .25 * bass, .10, r);
    c = mix(c, hot.rgb * .0 + drawing.rgb, ray * .16 * smoothstep(.02, -.02, q.y - hz)); c = mix(c, mix(vec3(.80, .20, .09), drawing.rgb, smoothstep(.10, -.10, sn.y) * .5), smoothstep(px, -px, r - .098 - .014 * bass));
    c += drawing.rgb * exp(-max(r - .1, 0.) * 9.) * .16;
    if (q.y < hz - .26) return c;
    // the course on the chart: sailed in red, dashes ahead
    float f = (q.x / aspect + .5 - .05) / .9, cy = hz - .185 - .022 * sin(f * 9.42), dash = step(abs(fract(f * 46.) - .5), .30) * step(0., f) * step(f, 1.);
    c = mix(c, mix(over.rgb, vec3(.86, .20, .10), step(f, pr)), smoothstep(.0022 + px, .0022, abs(q.y - cy)) * dash * mix(.45, 1., step(f, pr)));
    // start at the nearest row that hides everything behind it
    int first = 0; for (int j = 5; j > 0; j--) if (q.y > row(j) - rise(q.x, float(j)) + .003) { first = j; break; }
    if (first == 0) {
        c = water(q, c, 0.);
        float sx = (mix(.05, .95, pr) - .5) * aspect, sy = hz + .030 - rise(sx, 1.), sl = (rise(sx + .05, 1.) - rise(sx - .05, 1.)) * 2.4;
        c = ship(q, c, vec2(sx, sy), clamp(sl, -.22, .22));
    }
    for (int j = max(first, 1); j < 6; j++) c = water(q, c, float(j));
    // spray on the beat
    float g = age(0); if (g < .9) { float up = (g * .30 - g * g * .42); vec2 s = vec2(q.x * 60., (q.y + up) * 60.), i = floor(s), l = fract(s) - .5 - (vec2(h1(i + 4.), h1(i + 6.)) - .5) * .6; float bd = sp(abs(q.x) * .9);
        c = mix(c, vec3(.96, .94, .88), step(.985 - .30 * bd * bd, h1(i + count)) * smoothstep(.0, -.08, length(l) - .08 - .16 * h1(i + 9.)) * smoothstep(.05, 0., abs(q.y + up - hz + .012)) * (1. - g / .9)); }
    return c;
}
vec3 infront(vec2 q, vec3 c, float m) { return c; }
#include "stage.glsl"
