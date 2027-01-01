#version 440
#extension GL_GOOGLE_include_directive : enable
// Loki: he holds the threads of time. They bend with the sound; behind him a clock turns once per song.
#include "common.glsl"
const vec3 LIVE = vec3(.24, .95, .52);
vec3 lamp(vec2 q) { return LIVE * (.05 + .40 * bass) * exp(-length(q - at.xy) / at.z * 1.4); }
vec3 behind(vec2 q, vec3 c) {
    vec3 gold = hot.rgb, pale = mix(hot.rgb, vec3(1., .97, .85), .6);
    vec2 z = (q - at.xy) / at.z; float r = length(z), p = px / at.z, a = fract(atan(z.x, -z.y) / TAU);
    c *= 1. - .5 * smoothstep(1.2, .85, r);
    c += LIVE * (.05 + .16 * bass) * exp(-r * 1.6);
    if (r < 1.4) {
        c += gold * (smoothstep(.007 + p, .007, abs(r - 1.10)) * .95 + smoothstep(.0035 + p, .0035, abs(r - .90)) * .6 + smoothstep(.003 + p, .003, abs(r - .62)) * .5);
        // the hours: spear heads
        float h = fract(a * 12. + .5) - .5, hx = abs(h) * TAU * r / 12., q3 = step(abs(fract(a * 4. + .5) - .5), .04);
        float sh = hx - mix(.013, .024, q3) * smoothstep(.66, .73, r) * smoothstep(.90 , .72, r) * 1.5;
        c = mix(c, mix(gold, pale, q3), smoothstep(p, -p, sh) * step(.665, r) * step(r, .895));
        float mn = abs(fract(a * 60. + .5) - .5) * TAU * r / 60.; c += gold * smoothstep(.0035 + p, .0035, mn) * step(1.12, r) * step(r, 1.165) * .8;
        // an inner wheel of signs, turning against the clock
        float ia = fract(a + t * .012), gi = floor(ia * 36.), gx = fract(ia * 36.) - .5, gy = (r - .53) / .045;
        float sg = 0.; for (int k = 0; k < 3; k++) { float hh = h1(vec2(gi, float(k))); sg = max(sg, hh < .6 ? step(abs(gx - (hh - .3) * .9), .07) * step(abs(gy), .9) : step(abs(gy - (hh - .8) * 4.), .16) * step(abs(gx), .32)); }
        c += gold * sg * .42 * step(abs(gy), 1.);
        // the song so far
        c = mix(c, gold, step(a, pr) * smoothstep(.026 + p, .026 - p, abs(r - 1.)));
        c = mix(c, mix(c, pale, .16), step(pr, a) * smoothstep(.026 + p, .026 - p, abs(r - 1.)));
        c += gold * step(a, pr) * exp(-abs(r - 1.) * 22.) * .20;
        // the hand
        float ha = pr * TAU; vec2 e = vec2(sin(ha), -cos(ha)); float al = dot(z, e), ac = abs(dot(z, vec2(e.y, -e.x)));
        float hand = ac - .030 * smoothstep(1.02, .55, al) * smoothstep(-.25, .5, al); c = mix(c, pale, smoothstep(p, -p, hand) * step(-.2, al) * step(al, 1.02));
        c = mix(c, pale, smoothstep(.046 + p, .046 - p, length(z - e))); c += gold * exp(-length(z - e) * 14.) * .6;
    }
    // threads: wide at the edges, gathered in his hands
    float x = q.x - at.x, sd = sign(x), ax = abs(x), open = smoothstep(.02, 1.05, ax); vec3 L = vec3(0.);
    for (int i = 0; i < 18; i++) {
        float f = float(i), h = h1(vec2(f, 3. + sd)), band = f / 17., v = mix(.10, sp(band * .9), live);
        float y0 = at.y + .10 + (band - .5) * (.10 + 1.15 * open) + (h - .5) * .10 * open;
        float amp = (.012 + .085 * v) * smoothstep(.0, .35, ax); if (abs(q.y - y0) > amp * 1.35 + .07) continue;
        float w1 = ax * (5. + 5. * h) - t * (1.1 + 1.6 * h) + h * 40.;
        float y = y0 + amp * sin(w1) + amp * .35 * sin(w1 * 2.3 + 1.), sl = amp * (5. + 5. * h) * cos(w1);
        float d = abs(q.y - y) / sqrt(1. + sl * sl), bead = 0.;
        if (d > .06) continue;
        for (int k = 0; k < 2; k++) { float g = age(k); bead += exp(-abs(ax - .05 - g * 1.1) * 14.) * smoothstep(1.4, .2, g); }   // a beat runs along every thread
        float thin = .0011 + .0016 * v; vec3 col = mix(LIVE, gold, step(.72, h));
        L += col * smoothstep(thin + px, thin - px * .5, d) * (.55 + .7 * v) + col * exp(-d * 95.) * (.07 + .42 * v) + pale * bead * exp(-d * 260.) * .9;
    }
    return c + L * smoothstep(1.35, .6, ax);
}
vec3 infront(vec2 q, vec3 c, float m) { return c; }
#include "stage.glsl"
