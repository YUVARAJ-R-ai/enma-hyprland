#version 440
#extension GL_GOOGLE_include_directive : enable
// Spider-Man: the web is the instrument. Its strings blur like plucked guitar strings and the comic dots swell.
#include "common.glsl"
vec3 lamp(vec2 q) { return vec3(0.); }
float dots(vec2 q, float n, float amt) { vec2 g = rot(.40) * q * n, f = fract(g) - .5; return smoothstep(px * n, -px * n, length(f) - .62 * sqrt(clamp(amt, 0., 1.))); }
vec3 behind(vec2 q, vec3 c) {
    vec3 red = hot.rgb, blue = accent.rgb, w = vec3(1.);
    vec2 z = q - at.xy; float r = length(z), an = fract(atan(z.y, z.x) / TAU);
    // halftone: two plates, printed slightly out of line
    float v = mix(.22, sp(abs(fract(an * 2. + .12) * 2. - 1.) * .8), live), far = smoothstep(.15, 1.0, r);
    float amt = (.05 + .75 * v) * (.35 + .65 * far) + .10 * bass;
    c = mix(c, mix(blue, ground.rgb, .45), dots(q + vec2(.0035, .002), 44., amt * .8) * .55);
    c = mix(c, red, dots(q, 44., amt * .72) * .92);
    // the web
    const float N = 24.; float A = an * N, i = floor(A + .5), id = mod(i, N), u = A - i;
    float vi = mix(.05, sp(h1(vec2(id, 4.)) * .85), live), env = .024 * vi * sin(clamp(r / 1.15, 0., 1.) * 3.1416) * 3.2, ph = sin(t * (34. + 21. * h1(vec2(id, 6.))) + r * 9.);
    float ds = u * TAU / N * r, dv = abs(ds - env * ph), px2 = px;
    float str = smoothstep(.0022 + px2, .0022 - px2 * .5, dv);
    float blur = smoothstep(env + px2, env - px2, abs(ds)) * step(.002, env) * (.18 + .25 * smoothstep(.6, 1., abs(ds) / max(env, 1e-4)));
    float cf = fract(A), sag = r * (1. + .12 * sin(cf * 3.1416)), wave = 0.;
    for (int k = 0; k < 2; k++) { float g = age(k); wave += .018 * exp(-pow((r - g * 1.6) * 9., 2.)) * smoothstep(1., 0., g); }
    float rg = log2((sag + wave) * 9. + 1.) * 2.5, rf = min(fract(rg), 1. - fract(rg)) * (sag * 9. + 1.) / (9. * 1.443 * 2.5);
    float ring = smoothstep(.0014 + px2, .0014 - px2 * .5, rf) * smoothstep(.06, .14, r);
    c = mix(c, ground.rgb, exp(-min(rf, dv) * 260.) * .45);                                    // ink around the silk
    c = mix(c, w, clamp(max(max(str, ring * .82), blur), 0., 1.) * .95);
    return c;
}
vec3 infront(vec2 q, vec3 c, float m) {
    // the string at the bottom is the song
    float x = q.x / aspect + .5, f = (x - .05) / .9; if (abs(q.y - at.y) > .09) return c;
    float inside = step(0., f) * step(f, 1.), past = step(f, pr), xs = mix(.05, .95, pr);
    float side = past > .5 ? f / max(pr, .001) : (f - pr) / max(1. - pr, .001), hum = sin(clamp(side, 0., 1.) * 3.1416);
    float env = (.004 + .020 * mix(0., sp(f * .8), live)) * hum * live, y = at.y + env * sin(t * 47. + f * 24.), d = abs(q.y - y);
    c = mix(c, mix(vec3(1.), hot.rgb, past), smoothstep(env + px, env - px, abs(q.y - at.y)) * step(.001, env) * .30 * inside);
    c = mix(c, mix(vec3(1.), hot.rgb, past), smoothstep(mix(.0012, .0030, past) + px, mix(.0012, .0030, past) - px * .5, d) * mix(.55, 1., past) * inside);
    // and a small spider walks it
    vec2 s = q - vec2((xs - .5) * aspect, at.y - .001); s /= 1. + .12 * bass; float b = min(length(s * vec2(1., 1.35)) - .0085, length((s - vec2(.0115, 0.)) * vec2(1.2, 1.)) - .0062);
    for (int k = 0; k < 4; k++) { float o = float(k) - 1.5, step_ = sin(t * 6. + float(k) * 1.6) * .0025 * live; vec2 l = vec2(s.x - .004 - o * .003, abs(s.y)), kn = vec2(o * .0105 + step_, .017), ft = vec2(o * .0165 + step_, .029);
        vec2 e = kn; float h = clamp(dot(l, e) / dot(e, e), 0., 1.), d1 = length(l - e * h); vec2 g = ft - kn; float h2 = clamp(dot(l - kn, g) / dot(g, g), 0., 1.); b = min(b, min(d1, length(l - kn - g * h2)) - .0013); }
    c = mix(c, ground.rgb, smoothstep(.005, 0., b) * .8);
    return mix(c, vec3(1.), smoothstep(px, -px * .5, b));
}
#include "stage.glsl"
