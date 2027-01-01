#version 440
// The material a panel is made of, one per Theme.shape, ported from the approved look (armour-and-blade).
// The item is `pad` px larger than the panel on every side: room for shadow, armour, rolls and torn edges.
// Drawn once into a layer, then reused; nothing here moves. Points are in px, y down, from the panel's centre.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pad;
    float kind;      // 0 suit 1 wash 2 parchment 3 plates 4 web 5 poster 6 ink
    float system;    // 1 = an agents' panel
    vec2 size;       // item size, pads included
    float tint;
    float glassOn;
    vec4 radii;      // top-left, top-right, bottom-right, bottom-left
    vec4 ca;         // ground at the top
    vec4 cb;         // ground at the bottom
    vec4 edge;       // you or agent
    vec4 line;
    vec4 shade;
};
layout(binding = 1) uniform sampler2D glass;

float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float a = .5, s = 0.; for (int i = 0; i < 4; i++) { s += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 7.3; a *= .5; } return s; }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }
vec4 over(vec4 a, vec4 b) { return b + a * (1. - b.a); }
vec4 pm(vec3 c, float a) { return vec4(c * a, a); }
float rb(vec2 p, vec2 h, vec4 r) { float k = p.x < 0. ? (p.y < 0. ? r.x : r.w) : (p.y < 0. ? r.y : r.z); k = min(k, min(h.x, h.y)); vec2 q = abs(p) - h + k; return length(max(q, 0.)) + min(max(q.x, q.y), 0.) - k; }
float cham(vec2 p, vec2 h, float c) { p = abs(p); return max(max(p.x - h.x, p.y - h.y), (p.x + p.y - h.x - h.y + c) * .7071); }

// ---- armour: every part is its own bevelled piece of metal
float part(vec2 p, vec2 h, float s, int i) {
    vec2 a = vec2(abs(p.x), p.y);
    if (i == 0) { float y = a.y + (a.x - h.x) * .35; return max(cham(vec2(a.x - h.x - 5. * s, mod(y, 46. * s) - 23. * s), vec2(9., 21.8) * s, 5. * s), abs(p.y) - h.y + 30. * s); }  // ribs
    if (i == 1) return cham(vec2(p.x, abs(p.y) - h.y - 4. * s), vec2(h.x - 40. * s, 8. * s), 7. * s);                                                                                  // top and bottom rail
    if (i == 2) { vec2 q = a - vec2(h.x - 44. * s, -h.y + 34. * s); return max(cham(q, vec2(64., 54.) * s, 34. * s), -cham(q - vec2(-26., 24.) * s, vec2(66., 58.) * s, 30. * s)); }      // shoulders
    if (i == 3) { vec2 q = a - vec2(h.x - 38. * s, h.y - 26. * s); return max(cham(q, vec2(55., 41.) * s, 26. * s), -cham(q - vec2(-24., -20.) * s, vec2(61., 45.) * s, 22. * s)); }      // hips
    vec2 q = p - vec2(0., -h.y - 6. * s); q.x = abs(q.x); return max(cham(q, vec2(96., 16.) * s, 14. * s), (q.y + q.x * .34 - 23. * s));                                                // collar
}
vec3 metal(vec2 p, vec2 cv, float d, vec2 gd, bool gold, vec3 pig) {
    float b = clamp(-d / 6., 0., 1.);
    vec3 nn = normalize(vec3(gd * (1. - b) * 1.25 + cv * .42, 1.)), r = reflect(vec3(0, 0, -1), nn); r.y = -r.y;
    vec2 q = rot(-.36) * vec2(r.x + p.x * .0016, r.y - cv.y * .30);
    float hy = q.y - .20, sb = smoothstep(-.015, .02, hy) * exp(-max(hy, 0.) * 5.2), lo = smoothstep(-.12, 0., q.y + .32) * exp(-max(q.y + .32, 0.) * 10.), key = max(dot(nn, normalize(vec3(-.45, -.75, .62))), 0.);
    float br = .93 + .07 * vn(vec2(p.x * .6, p.y * 9.));
    vec3 C = gold ? pig * (.12 + .42 * key + sb * 1.35 + lo * .6) * br + vec3(1., .9, .7) * sb * .10
                  : pig * (.16 + .95 * key) + (pig * 1.6 + .08) * sb * .42 + vec3(1., .88, .78) * sb * .30 + (pig * 1.4 + .1) * lo * .10;
    C += (gold ? vec3(1., .85, .5) : vec3(1., .78, .66)) * .42 * smoothstep(-2.4, -.6, d) * max(dot(-gd, vec2(.45, .85)), 0.);
    C *= 1. - .45 * smoothstep(-2.2, 0., d) * max(dot(gd, vec2(.35, .9)), 0.);
    float wr = smoothstep(.74, .92, vn(p * .22) * .7 + vn(p * .7) * .3) * smoothstep(-3.2, -.8, d);
    C = mix(C, vec3(.50, .44, .42), wr * .4);
    C = C * (2.51 * C + .03) / (C * (2.43 * C + .59) + .14);
    return pow(C, vec3(1. / 2.2));
}
vec4 suit(vec2 p, vec2 h) {
    float s = clamp(min(h.x, h.y) / 130., .30, 1.);
    vec3 paint = mix(vec3(.40, .010, .014), edge.rgb * edge.rgb * .22, system), trim = mix(vec3(.80, .47, .14), vec3(.42, .50, .50), system);
    float body = rb(p, h, radii);
    vec4 o = pm(shade.rgb, .60 * exp(-max(rb(p - vec2(0., 5.), h + 9. * s, radii + 9. * s), 0.) / 8.));
    for (int i = 0; i < 4; i++) {
        float d = part(p, h, s, i);
        o.rgb *= 1. - .55 * exp(-max(part(p - vec2(0., 3.), h, s, i), 0.) / 4.) * step(0., d);
        if (d > 1.) continue;
        vec2 e = vec2(.6, 0), gd = vec2(part(p + e.xy, h, s, i) - part(p - e.xy, h, s, i), part(p + e.yx, h, s, i) - part(p - e.yx, h, s, i)) / 1.2;
        vec2 cv = i == 0 ? vec2(sign(p.x) * .5, (mod(p.y, 46. * s) / (46. * s) - .5) * .8) : i == 1 ? vec2(p.x / h.x * .5, sign(p.y) * .2) : vec2(sign(p.x) * .4, i == 2 ? (p.y + h.y - 34.) / 90. : (p.y - h.y + 26.) / 80.);
        o = over(o, pm(metal(p, cv, d, gd, false, paint), smoothstep(.5, -.5, d)));
    }
    // gold lining, then the dark lacquer that carries the words
    float ld = abs(body - 1.5) - 3.2 * mix(.6, 1., s);
    o.rgb *= 1. - .6 * exp(-max(ld, 0.) / 3.);
    vec2 gb = vec2(rb(p + vec2(.6, 0), h, radii) - rb(p - vec2(.6, 0), h, radii), rb(p + vec2(0, .6), h, radii) - rb(p - vec2(0, .6), h, radii)) / 1.2;
    o = over(o, pm(metal(p, p / h * .6, ld * 1.6, gb * sign(body - 1.5), true, trim), smoothstep(.5, -.5, ld)));
    vec3 c = mix(ca.rgb, cb.rgb, smoothstep(-h.y, h.y, p.y));
    float g = p.y + h.y - 34. + p.x * .045;
    c += (ca.rgb * .9 + .02) * .30 * smoothstep(-2., 2., g) * exp(-max(g, 0.) / 60.) * smoothstep(1., -.6, p.x / h.x);
    float v = abs(p.x) * .22 - p.y + h.y * .35; c *= 1. - .22 * smoothstep(1.4, .3, abs(v)) - .10 * smoothstep(0., -40., v) * step(v, 0.);
    c *= 1. - .45 * exp(body / 7.);
    o = over(o, pm(c, smoothstep(-1., -2.4, body)));
    if (h.x > 200. && h.y > 60.) {
        float d = part(p, h, s, 4); vec2 e = vec2(.6, 0), gd = vec2(part(p + e.xy, h, s, 4) - part(p - e.xy, h, s, 4), part(p + e.yx, h, s, 4) - part(p - e.yx, h, s, 4)) / 1.2;
        o.rgb *= 1. - .5 * exp(-max(part(p - vec2(0., 3.), h, s, 4), 0.) / 4.);
        o = over(o, pm(metal(p, vec2(p.x / 120., (p.y + h.y) / 60.), d, gd, true, trim), smoothstep(.5, -.5, d)));
        float m = length(vec2(abs(p.x) - 78. * s, p.y + h.y + 7. * s)); o.rgb = mix(o.rgb, vec3(.10), smoothstep(3.6, 2.8, m) * .9); o.rgb = mix(o.rgb, vec3(.62), smoothstep(2., 1.4, m));
    }
    return o;
}

void main() {
    vec2 h = size * .5 - pad, p = (qt_TexCoord0 - .5) * size;
    int k = int(kind + .5);
    float up = clamp(.5 - p.y / h.y * .5, 0., 1.);       // 1 at the top
    vec3 base = mix(cb.rgb, ca.rgb, up);
    vec4 o = vec4(0);
    if (k == 0) o = suit(p, h);
    else if (k == 1) {   // washed ink on paper: rough wet edge, thrown drops
        float n = fbm(p / 46. + 3.) - .47, n2 = fbm(p / 9. + 9.) - .47;
        float d = rb(p, h, radii) + n * 14. + n2 * 6. - 3.;
        float a = smoothstep(1.2, -1.2, d), hal = .34 * exp(-max(d, 0.) / 6.) * (.5 + n2);
        vec3 c = base + .035 * (fbm(p / 120. + 2.) - .4) + .012 * (fbm(p * vec2(.02, .22)) - .5);
        c *= 1. - .5 * exp(d / 9.);
        o = pm(c, max(a * .99, clamp(hal, 0., 1.)));
        for (int i = 0; i < 12; i++) {
            float f = float(i), side = h1(vec2(f, 1.)) > .5 ? 1. : -1., t = h1(vec2(f, 2.)) * 2. - 1.;
            vec2 z = h1(vec2(f, 4.)) > .5 ? vec2(side * (h.x + 6. + 12. * h1(vec2(f, 5.))), t * h.y) : vec2(t * h.x, side * (h.y + 6. + 12. * h1(vec2(f, 5.))));
            o = over(o, pm(cb.rgb * .8, smoothstep(1., -1., length(p - z) - .8 - 3.4 * pow(h1(vec2(f, 8.)), 2.))));
        }
    } else if (k == 2) { // parchment, rolled at the top
        float dk = (fbm(vec2(p.y / 7., sign(p.x) * 4.)) - .47) * 6., db = (fbm(vec2(p.x / 9., 3.)) - .47) * 7. * step(0., p.y);
        float d = rb(p + vec2(sign(p.x) * dk, db), h, vec4(5.));
        o = pm(shade.rgb, .50 * exp(-max(rb(p - vec2(0., 6.), h, vec4(10.)), 0.) / 9.));
        float t = fbm(p / 90.), t2 = fbm(p * vec2(1., 3.) / 7.);
        vec3 c = mix(cb.rgb * .97, ca.rgb * 1.05, clamp(t * 1.2 + (up - .5) * .3, 0., 1.)) * (.95 + .10 * t2);
        c *= 1. - .40 * exp(d / 15.);
        o = over(o, pm(c, smoothstep(.8, -.8, d)));
        float top = -h.y + 2., rl = 11., v = -(p.y - top) / rl, rd = rb(p - vec2(0., top), vec2(h.x + 9., rl), vec4(4.));
        if (p.y > top) o.rgb *= 1. - .45 * exp(-max(p.y - top - rl, 0.) / 8.) * step(abs(p.x), h.x);
        o = over(o, pm(ca.rgb * (.42 + .62 * sqrt(max(0., 1. - v * v)) + .12 * v) * (.95 + .1 * t2) * vec3(1., .95, .86), smoothstep(.8, -.8, rd)));
    } else if (k == 3) { // green lacquer plates in a gold setting
        float d = rb(p, h, radii);
        o = pm(shade.rgb, .55 * exp(-max(rb(p - vec2(0., 5.), h, radii), 0.) / 9.));
        float g = p.y + h.y - 30. + p.x * .045;
        vec3 c = base + (ca.rgb * 1.3 + .04) * .42 * smoothstep(-2., 2., g) * exp(-max(g, 0.) / 34.) * smoothstep(1., -.6, p.x / h.x);
        float v = p.x + p.y * .42 - h.x * .38, w = p.x + p.y * .42 + h.x * .72;
        c *= 1. - .30 * (smoothstep(1.4, .3, abs(v)) + smoothstep(1.4, .3, abs(w))); c += ca.rgb * .25 * (smoothstep(1.2, .3, abs(v - 1.6)) + smoothstep(1.2, .3, abs(w - 1.6)));
        c *= 1. - .35 * exp(d / 12.);
        float cn = max(exp(-length(p - vec2(h.x, -h.y)) / 60.), exp(-length(p - vec2(-h.x, h.y)) / 60.));
        vec3 gold = mix(vec3(.87, .71, .31), edge.rgb, system) * (.62 + .55 * vn(vec2((p.x - p.y) * .012, 2.)) + .25 * up);
        c = mix(c, gold, smoothstep(.7, -.7, abs(d + 1.2 + 2.5 * cn) - 1.3 - 3. * cn));
        c = mix(c, gold, .55 * smoothstep(.8, .1, abs(d + 9.) - .2));
        o = over(o, pm(c, smoothstep(.7, -.7, d)));
    } else if (k == 4) { // web spun in the upper corners
        float d = rb(p, h, radii);
        o = pm(shade.rgb, .50 * exp(-max(rb(p - vec2(0., 5.), h, radii), 0.) / 9.));
        vec3 c = mix(base, vec3(.62, .05, .12) * (1. - system) + edge.rgb * .55 * system, smoothstep(3.6, 2.4, abs(d + 1.7)));
        for (int cx = 0; cx < 2; cx++) {
            vec2 z = p - vec2(cx == 0 ? -h.x : h.x, -h.y); float rr = length(z), a = atan(z.y, cx == 0 ? z.x : -z.x) / 1.5708 * 5., cf = fract(a), sag = rr * (1. + .10 * sin(cf * 3.1416));
            float reach = min(150., h.y * 1.4), w = max(smoothstep(1.2, .5, min(cf, 1. - cf) * .314 * rr), smoothstep(1.1, .4, abs(mod(sag, 19.) - 9.5))) * smoothstep(reach, reach * .2, rr);
            c = mix(c, vec3(.80, .86, 1.), w * .38 * step(d, -3.));
        }
        o = over(o, pm(c, smoothstep(.7, -.7, d)));
    } else if (k == 5) { // a wanted poster, torn and nailed up
        float n = (fbm(p / 8.) - .47) * 7., pd = rb(p, h, radii) + max(n, -1.);
        o = pm(shade.rgb, .55 * exp(-max(rb(p - vec2(0., 6.), h, radii), 0.) / 9.));
        vec3 pp = mix(cb.rgb * .98, ca.rgb * 1.03, fbm(p / 80.) * 1.1) * (.94 + .12 * fbm(p * vec2(1., 2.) / 5.));
        vec3 c = pp * (1. - .46 * exp(pd / 17.));
        c = mix(c, dot(ca.rgb, vec3(.3, .6, .1)) < .4 ? line.rgb * 1.6 : vec3(.20, .11, .05), smoothstep(1.2, .5, abs(rb(p, h - 9., vec4(2.)))) * .55);
        o = over(o, pm(c, smoothstep(.8, -.8, pd)));
        vec2 z = p - vec2(0., -h.y + 3.); o.rgb *= 1. - .4 * exp(-max(length(z - vec2(1., 3.)) - 5., 0.) / 3.);
        o = over(o, pm(mix(vec3(.10), vec3(.62), smoothstep(5., 0., length(z + 1.5))), smoothstep(5.6, 4.6, length(z))));
    } else {             // ink over the blurred scenery, with a dry stroke at two corners
        float n = fbm(p / 14.) - .47, d = rb(p, h, radii) + n * 2.4;
        o = pm(shade.rgb, .55 * exp(-max(rb(p - vec2(0., 4.), h, radii), 0.) / 9.));
        vec2 g = p / h * .5 + .5; vec3 c = mix(base, texture(glass, g).rgb, (1. - tint) * glassOn) + .02 * (fbm(p / 110.) - .4);
        c = mix(c, line.rgb, smoothstep(1.1, .3, abs(d + 1.2)));
        for (int i = 0; i < 2; i++) {
            vec2 z = (i == 0 ? p : -p) + h; float L = min(170., h.x), f = clamp(z.x / L, 0., 1.), wd = 3.2 * (1. - f * f);
            c = mix(c, edge.rgb, smoothstep(wd, wd - 1.2, abs(z.y - 4.)) * step(vn(vec2(z.x * .05, z.y * 2.6)), 1.15 - f) * step(10., z.x));
        }
        o = over(o, pm(c, smoothstep(.8, -.8, d)));
    }
    fragColor = o * qt_Opacity;
}
