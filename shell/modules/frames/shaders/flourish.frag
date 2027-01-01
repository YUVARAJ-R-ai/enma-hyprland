#version 440
// A world's one-shot flourish around a window edge. Drawn only in four thin strips that hug the frame, so a
// frame of animation costs about 100k pixels. d = distance outside the window's rounded outline (px).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;          // 0..1 over the whole flourish
    float radius;
    float kind;       // 0 armour, 1 brush, 2 frost, 3 gold trim, 4 web, 5 rope and wood, 6 ink line
    vec4 strip;       // this strip in window px: x, y, w, h
    vec2 size;        // the window
    vec4 a;           // main colour
    vec4 b;           // second colour
};

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float n = i.x + i.y * 57.0;
    return mix(mix(hash(n), hash(n + 1.0), f.x), mix(hash(n + 57.0), hash(n + 58.0), f.x), f.y);
}
float band(float d, float lo, float hi) { return smoothstep(lo - .7, lo + .7, d) * (1.0 - smoothstep(hi - .7, hi + .7, d)); }
float back(float x) { x = clamp(x, 0.0, 1.0) - 1.0; return 1.0 + 2.7 * x * x * x + 1.7 * x * x; }   // ends with a small overshoot

void main() {
    vec2 p = strip.xy + qt_TexCoord0 * strip.zw, h = size * .5, c = p - h, q = abs(c) - h;
    vec2 k = q + radius;
    float d = length(max(k, 0.0)) + min(max(k.x, k.y), 0.0) - radius;

    // s: way along the edge from its top-left end; L: that edge's length; cn: px to the nearest corner.
    bool side = q.x > q.y;
    float L = side ? size.y : size.x, s = clamp(side ? p.y : p.x, 0.0, L), cn = min(s, L - s);
    float edge = side ? (c.x > 0.0 ? 1.0 : 3.0) : (c.y > 0.0 ? 2.0 : 0.0);
    float around = edge < .5 ? s : edge < 1.5 ? size.x + s : edge < 2.5 ? size.x + size.y + (L - s) : 2.0 * size.x + size.y + (L - s);
    float whole = 2.0 * (size.x + size.y);
    float grow = 1.0 - pow(1.0 - clamp(t / .62, 0.0, 1.0), 3.0);
    vec3 col = a.rgb;
    float m = 0.0;

    if (kind < .5) {                       // plates slide in one after another and lock, with a flash along the seam
        float n = max(2.0, floor(L / 150.0 + .5)), w = L / n, id = floor(s / w), u = s - id * w;
        float late = .28 * hash(id + edge * 13.0), on = back((t - late) / .34), o = d - (1.0 - on) * 11.0;
        float notch = 2.0 + max(0.0, o - 3.0) * 1.2;                  // chamfered ends
        float body = band(o, 0.0, 7.0) * step(notch, min(u, w - u)) * step(late, t);
        float lit = smoothstep(late + .26, late + .34, t) * (1.0 - smoothstep(late + .36, late + .62, t));
        col = mix(a.rgb * (.62 + .38 * smoothstep(1.0, 6.5, o)), b.rgb, band(o, 0.0, 1.8) * .9);
        col = mix(col, vec3(1.0), lit * band(o, -.5, 3.0) * .7);
        m = max(body, lit * exp(-max(d, 0.0) * .28) * .8 * step(0.0, d + 1.0));
    } else if (kind < 1.5) {               // one loaded brush goes all the way round and runs dry
        float head = grow * (whole + 60.0), wet = 1.0 - .75 * around / whole;
        float wide = 5.5 * wet + 3.0 * noise(vec2(around * .013, 3.0)) + 1.0;
        float hair = noise(vec2(around * .035, d * 1.7)), dry = smoothstep(wet - .15, wet + .35, hair);
        m = band(d + 1.5 * (noise(vec2(around * .05, 9.0)) - .5), -1.0, wide) * (1.0 - dry) * smoothstep(0.0, 40.0, head - around);
        col = mix(a.rgb, b.rgb, .35 * hair);
    } else if (kind < 2.5) {               // frost creeps from the corners and grows needles outwards
        float reach = grow * L * .55, there = smoothstep(0.0, 60.0, reach - cn);
        float tall = 3.0 + 9.0 * pow(noise(vec2(around * .11, 1.0)), 2.0) + 3.0 * noise(vec2(around * .45, 5.0));
        float ice = band(d, -.5, tall * there), vein = noise(vec2(around * .3 + d * .7, d * .6));
        m = ice * (.5 + .5 * vein) + band(d, 0.0, 1.4) * there * .8;
        col = mix(a.rgb, vec3(1.0), smoothstep(.55, .95, vein));
        m = min(m, 1.0);
    } else if (kind < 3.5) {               // two gold lines run from the middle of the top to the middle of the bottom
        float half_ = whole * .5, mid = size.x * .5, w = abs(mod(around - mid + half_, whole) - half_);
        float head = grow * (half_ + 40.0), drawn = smoothstep(0.0, 6.0, head - w);
        float glint = exp(-abs(head - w) * .03) * drawn;
        float stud = 1.0 - smoothstep(5.0, 6.2, abs(cn - 34.0) + abs(d - 4.0));   // a lozenge near every corner
        m = max(max(band(d, -.3, 1.8), band(d, 4.6, 6.0)), stud) * drawn;
        col = mix(a.rgb * (.8 + .3 * smoothstep(0.0, 2.0, d)), vec3(1.0, .97, .85), min(1.0, glint));
    } else if (kind < 4.5) {               // a web line shoots from the corners, sags between its anchors and hums
        float n = max(2.0, floor(L / 95.0 + .5)), w = L / n, u = fract(s / w) - .5;
        float there = smoothstep(0.0, 24.0, grow * L * .56 - cn), hum = sin(t * 75.0) * (1.0 - grow) * 2.0;
        float sag = 1.5 + 34.0 * u * u + hum * cos(u * 3.14159);
        float line = 1.0 - smoothstep(.6, 1.7, abs(d - sag));
        float inner = 1.0 - smoothstep(.5, 1.4, abs(d - sag * .45));
        float tie = (1.0 - smoothstep(.5, 1.5, (.5 - abs(u)) * w)) * band(d, 0.0, 11.0);
        m = max(max(line, inner * .75), tie) * there;
        col = mix(b.rgb, a.rgb, smoothstep(2.0, 10.0, d));
    } else if (kind < 5.5) {               // rope is pulled tight between four wooden corner blocks
        float hit = back(t / .3), wood = step(cn, 30.0) * band(d - (1.0 - hit) * 9.0, -.5, 8.5);
        float there = smoothstep(0.0, 12.0, clamp((t - .12) / .42, 0.0, 1.0) * L * .56 - cn), y = (d - 3.6) / 3.4;
        float rope = step(abs(y), 1.0) * there, twist = .5 + .5 * sin((around + y * 5.0) * .62);
        vec3 fibre = a.rgb * (.45 + .6 * twist) * (1.0 - .45 * y * y);
        vec3 plank = b.rgb * (.6 + .5 * noise(vec2(cn * .12, d * 1.3))) * (1.0 - .5 * step(27.5, cn));
        float peg = 1.0 - smoothstep(1.6, 2.6, length(vec2(cn - 15.0, d - 4.0)));
        col = mix(mix(fibre, plank, wood), a.rgb, peg * wood);
        m = max(rope, wood);
    } else {                               // a thin ink line, thick where the pen pressed, bleeding a little
        float head = grow * (whole + 40.0), press = noise(vec2(around * .009, 2.0));
        float line = band(d, -.5, 1.2 + 3.6 * press * press), bleed = exp(-max(d, 0.0) * .5) * .3 * noise(vec2(around * .08, d * .5));
        m = max(line, bleed * step(-.5, d)) * smoothstep(0.0, 30.0, head - around);
        col = mix(a.rgb, b.rgb, smoothstep(.6, .9, press));
    }

    // Nothing on the content: only the border and the gap outside it.
    m *= smoothstep(-1.2, 0.0, d) * (1.0 - smoothstep(.74, 1.0, t));
    fragColor = vec4(col * m, m) * qt_Opacity;
}
