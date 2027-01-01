#version 440
#extension GL_GOOGLE_include_directive : enable
// Game of Thrones: the bass drives the snow, the treble lights embers, and the song burns down a candle.
#include "common.glsl"
float gutter() { return .86 + .14 * vn(vec2(t * 9., 3.)) * live + .22 * bass; }
vec2 flame() { return vec2(at.x, at.y + at.z * pr - .040); }
vec3 lamp(vec2 q) { return vec3(-1., -.90, -.70) * cut.z + vec3(1., .60, .28) * exp(-length(q - flame()) * 4.6) * .55 * gutter(); }
float flakes(vec2 q, float sc, float fall, float seed, float soft) {
    vec2 p = q * sc + vec2(flow * fall * .55 + .35 * sin(q.y * 4. + flow * .7 + seed), -flow * fall) + seed * 13.7;
    vec2 i = floor(p); float r = h1(i + seed); if (r < .42) return 0.;
    vec2 l = fract(p) - .5 - (vec2(h1(i + 3.1), h1(i + 8.3)) - .5) * .62; float rad = .05 + .11 * pow(h1(i + 5.7), 3.);
    return smoothstep(rad + soft, rad - soft, length(l)) * (.45 + .55 * r);
}
float embers(vec2 q, float sc, float seed) {
    vec2 p = q * sc + vec2(sin(q.y * 9. + flow) * .5, flow * 2.1 + t * .6) + seed; vec2 i = floor(p); float r = h1(i + seed);
    return step(.935 - .10 * treb, r) * exp(-length(fract(p) - .5 - (vec2(h1(i + 2.), h1(i + 4.)) - .5) * .5) * (13. - 6. * treb)) * (.5 + .5 * sin(t * 7. + r * 90.));
}
vec3 behind(vec2 q, vec3 c) {
    c = c * .62 + ground.rgb * .3;
    // breath of the north: mist stands up where the sound is
    float x = q.x / aspect + .5, v = mix(.22, sp(abs(x * 2. - 1.)), live), m = fbm(vec2(q.x * 2.6 - flow * .10, q.y * 3.4 + flow * .06));
    float veil = smoothstep(.95, .0, (q.y + .5) / (.35 + .75 * v)) * smoothstep(.28, .75, m + .10);
    c = mix(c, drawing.rgb, veil * (.16 + .55 * v));
    c = mix(c, vec3(.90, .95, 1.), clamp(flakes(q, 34., 2.4, 1., .05) * .5 + flakes(q, 22., 2.0, 2., .06) * .75 + flakes(q, 13., 1.7, 3., .05), 0., 1.) * .9);
    return c;
}
vec3 infront(vec2 q, vec3 c, float m) {
    c = mix(c, vec3(.97, .98, 1.), flakes(q, 8., 1.6, 5., .07) * .80);
    c = mix(c, vec3(.97, .98, 1.), flakes(q, 4.2, 1.35, 7., .20) * .34);
    vec3 fire = vec3(1., .46, .12);
    c += fire * (embers(q, 15., 11.) + embers(q, 24., 17.) * .8) * smoothstep(-.5, .35, q.y) * (.35 + 2.2 * treb);
    // the candle
    vec2 p = q - vec2(at.x, at.y); float H = at.z, top = H * pr, W = .030; if (abs(p.x) > .62) return c;
    float fl = gutter(); vec2 f = q - flame();
    c += vec3(1., .60, .24) * exp(-length(f) * 9.5) * .34 * fl + vec3(1., .72, .36) * exp(-length(f) * 26.) * .45 * fl;
    if (abs(p.x) > .10) return c;
    float gh = max(abs(p.x) - W, max(-p.y, p.y - H)), edge = abs(gh + .0010);                                    // what has burned already
    c = mix(c, over.rgb, smoothstep(px * 1.2, 0., edge) * step(p.y, top) * step(.5, fract((p.y + p.x) * 60.)) * .35);
    float lip = .005 * sin(p.x * 90. + 1.) - .10 * p.x * p.x * 40. * .1, wax = max(abs(p.x) - W, max(top + lip - p.y, p.y - H));
    float drip = max(abs(p.x - .017) - .0055, max(top - p.y, p.y - top - .055 - .02 * sin(floor(pr * 9.) * 4.)));
    float drp2 = max(abs(p.x + .021) - .0045, max(top - p.y, p.y - top - .085));
    float sx = p.x / W; vec3 wx = mix(mix(vec3(.45, .38, .28), vec3(.96, .90, .75), smoothstep(-1., -.25, sx)), vec3(.42, .34, .24), smoothstep(-.1, 1.05, sx));
    wx += vec3(1., .55, .20) * exp(-(p.y - top) * 20.) * .55 * fl;                                                  // light inside the wax
    c = mix(c, wx, smoothstep(px, -px, wax));
    c = mix(c, wx * 1.10, smoothstep(px, -px, min(max(drip, p.y - H), max(drp2, p.y - H))));
    vec2 b = p - vec2(0., H); float plate = max(abs(b.x) - .064 + b.y * 1.6, max(-b.y, b.y - .011));
    c = mix(c, mix(vec3(.62, .50, .33), vec3(.20, .15, .10), clamp(b.y / .011 + abs(b.x) * 6., 0., 1.)), smoothstep(px, -px, plate));
    c = mix(c, vec3(.12, .07, .04), smoothstep(px, -px, max(abs(p.x) - .0018, max(top - .016 - p.y, p.y - top - .004))));
    // flame: a teardrop that leans and stretches with the sound
    float fh = .072 * (.85 + .45 * bass), y = (top - .006 - p.y) / fh, lean = (vn(vec2(t * 3.1, 9.)) - .5) * .020 * live * y * y;
    if (y > -.05 && y < 1.) { y = max(y, 0.); float wd = .0215 * sqrt(y) * pow(1. - y, .75) * 1.55, fx = abs(p.x - lean);
        vec3 fc = mix(mix(vec3(1., .54, .16), vec3(1., .96, .82), smoothstep(0., .42, y)), vec3(1., .80, .40), smoothstep(.45, 1., y));
        c = mix(c, fc, smoothstep(wd + px, wd - px * 2., fx)); }
    return c;
}
#include "stage.glsl"
