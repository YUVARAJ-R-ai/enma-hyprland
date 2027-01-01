#version 440
#extension GL_GOOGLE_include_directive : enable
// Ink: every beat is one brush stroke. The song writes itself across the sky, and the long stroke below is its length.
#include "common.glsl"
vec3 lamp(vec2 q) { return vec3(0.); }
// A loaded brush pulled along x (0..1); y is across it, -1..1.
float brush(float x, float y, float seed, float head) {
    if (abs(y) > 1.3 || x < -.05 || x > 1.05) return 0.;
    float st = vn(vec2(y * 9. + seed, x * 3. + seed)) * .6 + vn(vec2(y * 26. + seed, x * 7.)) * .4, prs = mix(.55, 1., smoothstep(0., .10, x)) * mix(1., .55, smoothstep(.55, 1., x));
    float e = smoothstep(1., .78, abs(y) / prs + (vn(vec2(x * 30., y * 3. + seed)) - .5) * .30), dry = smoothstep(.30, 1., x) * .52;
    return e * smoothstep(dry - .10, dry + .12, st + .10) * smoothstep(head, head - .02, x + (st - .5) * .07) * smoothstep(-.03, .01, x - st * .03);
}
vec3 behind(vec2 q, vec3 c) {
    c *= .82 + .55 * bass * exp(-length(q - vec2(.24 * aspect, -.17)) * 3.2);
    for (int i = 7; i >= 0; i--) {
        float g = age(i); if (g > 6.) continue;
        float id = count - float(i), k = mod(id, 9.), row = floor(id / 9.), h = h1(vec2(id, 2.)), v = h1(vec2(id, 7.));
        // the strokes follow one flowing line from left to right, like a sentence
        float ph = k * .95 + row * 1.7; vec2 o = vec2((-.41 + .102 * k) * aspect, -.27 + .075 * sin(ph) + .05 * (v - .5));
        float len = .17 + .24 * h1(vec2(id, 5.)), wide = .009 + .023 * h * h + .004;
        vec2 p = rot(-.45 * cos(ph) + 1.1 * (v - .5)) * (q - o); p.y += (v > .5 ? .30 : -.30) * p.x * p.x / len;
        wide *= mix(1., .28, smoothstep(.0, 1., p.x / len + .5));   // lifts to a point
        float b = brush(p.x / len + .5, p.y / wide, id * 3.7, eo(g / .30) * 1.1);
        vec3 col = mod(id, 4.) < .5 ? hot.rgb : over.rgb;
        c = mix(c, col, b * .94 * (1. - smoothstep(3.2, 6., g)));
    }
    return c;
}
vec3 infront(vec2 q, vec3 c, float m) {
    float f = (q.x / aspect + .5 - .05) / .9, y = q.y - at.y - .004 * sin(f * 5.); if (abs(y) > .05) return c;
    float in_ = step(0., f) * step(f, 1.);
    c = mix(c, over.rgb, smoothstep(.0008 + px, .0008, abs(y)) * in_ * .40);
    float w = .0095 + .012 * mix(0., sp(f * .8), live), u = y / w, st = vn(vec2(u * 7., f * 26.)) * .6 + vn(vec2(u * 20., f * 60.)) * .4;
    float b = smoothstep(1., .72, abs(u) + (vn(vec2(f * 160., 2.)) - .5) * .4) * smoothstep(.08, .34, st + .25 - .22 * f) * smoothstep(pr + .001, pr - .002, f + (st - .5) * .012) * in_;
    c = mix(c, hot.rgb, b);
    return mix(c, over.rgb, smoothstep(px, -px, length(vec2(q.x - (mix(.05, .95, pr) - .5) * aspect, y)) - .010 - .004 * bass));
}
#include "stage.glsl"
