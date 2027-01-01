#version 440
#extension GL_GOOGLE_include_directive : enable
// Iron Man: the arc reactor behind him. Its blocks are the equaliser, the core beats with the bass, the gold ring is the song.
#include "common.glsl"
vec3 lamp(vec2 q) { return accent.rgb * (.10 + .75 * bass) * exp(-length(q - at.xy) / at.z * 1.5); }
vec3 behind(vec2 q, vec3 c) {
    vec2 z = (q - at.xy) / at.z; float r = length(z), p = px / at.z, a = fract(atan(z.x, -z.y) / TAU + .5);
    vec3 ac = accent.rgb, blue = mix(accent.rgb, drawing.rgb, .6), w = vec3(1.);
    c *= 1. - .55 * smoothstep(1.16, .9, r);
    c += blue * (.12 + .50 * bass) * exp(-r * 2.1);
    if (r < 1.5) {
        // core
        float beat = exp(-age(0) * 7.) * live;
        c += ac * exp(-max(r - .13, 0.) * (11. - 5. * bass)) * (.38 + .7 * bass);
        c = mix(c, mix(ac, w, .75 + .25 * bass), smoothstep(.135 + p, .135 - p, r));
        float tri = max(dot(z, vec2(0., -1.)), max(dot(z, vec2(.866, .5)), dot(z, vec2(-.866, .5))));
        c = mix(c, blue * .55, smoothstep(.012 + p, .012 - p, abs(tri - .058)) * smoothstep(.135, .125, r));
        c += ac * smoothstep(.006 + p, .006, abs(r - .165)) * .9;
        // ten coils
        float f = fract(a * 10. + .5) - .5, co = (.5 - abs(f)) * TAU * r / 10.;
        float bx = max(abs(r - .265) - .062, .020 - co), hum = sp(abs(a * 2. - 1.) * .5);
        c = mix(c, mix(ground.rgb, blue, .20 + .55 * hum) + ac * beat * .35, smoothstep(p, -p, bx));
        c += ac * smoothstep(.005 + p, .005, abs(bx)) * .8;
        c += ac * smoothstep(.004 + p, .004, abs(r - .350)) * .55;
        // the equaliser: 72 columns of blocks, deep notes at the bottom, mirrored
        float n = a * 72., col = (floor(n) + .5) / 72., g = (.5 - abs(fract(n) - .5)) * TAU * r / 72.;
        float v = .10 + .90 * mix(.12 + .10 * sin(col * TAU * 3.), pow(sp(abs(col - .5) * 2.), .75), live);
        float k = (r - .395) / .0425, kb = floor(k), kf = abs(fract(k) - .5);
        if (k > 0. && k < 12.) {
            float cell = smoothstep(.40 + p * 24., .40 - p * 12., kf) * smoothstep(.006 - p, .006 + p, g);
            float lit = step((kb + .5) / 12., v), top = lit * step(v, (kb + 1.5) / 12.);
            vec3 on = mix(mix(blue, ac, kb / 12.), w, .35 * bass);
            c = mix(c, mix(mix(c, blue, .13), mix(on, hot.rgb, top), lit), cell);
            c += on * lit * .10;
        }
        // the song
        float past = step(a, pr);
        c = mix(c, mix(mix(c, w, .16), hot.rgb, past), smoothstep(.030 + p, .030 - p, abs(r - 1.)));
        c += hot.rgb * past * exp(-abs(r - 1.) * 24.) * .22;
        float ka = (pr - .5) * TAU; vec2 kn = vec2(sin(ka), -cos(ka));
        c = mix(c, w, smoothstep(.052 + p, .052 - p, length(z - kn))); c += hot.rgb * exp(-length(z - kn) * 16.) * .7;
        // instrument rings, turning slowly
        float tk = fract((a + t * .004) * 120.) - .5, five = step(abs(fract((a + t * .004) * 12.) - .5), .5 / 10. * 1.2);
        c += blue * smoothstep(.0035 + p, .0035, abs(tk) * TAU * r / 120.) * step(1.07, r) * step(r, 1.105 + .035 * five) * .8;
        float sg = fract(a * 3. - t * .02); c += ac * smoothstep(.005 + p, .005, abs(r - 1.19)) * smoothstep(0., .01, sg) * step(sg, .62) * .75;
        sg = fract(a * 2. + t * .013); c += blue * smoothstep(.014 + p, .014, abs(r - 1.235)) * step(sg, .28) * .55;
    }
    // each beat sends a ring through the drawing
    for (int i = 0; i < 3; i++) { float g = age(i); if (g < 1.4) c += blue * exp(-abs(r - 1.1 - g * 2.2) * 26.) * (1. - g / 1.4) * .35 * step(1.05, r); }
    return c;
}
vec3 infront(vec2 q, vec3 c, float m) { return c; }
#include "stage.glsl"
