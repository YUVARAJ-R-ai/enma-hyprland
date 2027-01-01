#version 440
// How a panel arrives in each world. `source` is the finished panel as a picture; p runs 0..1 once.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float p;
    float kind;
    float pad;
    vec2 size;
    vec4 edge;
    vec4 paper;     // the panel's ground, for the parchment roll
};
layout(binding = 1) uniform sampler2D source;

float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float eo(float x) { x = clamp(x, 0., 1.); return 1. - pow(1. - x, 4.); }
vec4 over(vec4 a, vec4 b) { return b + a * (1. - b.a); }

void main() {
    vec2 uv = qt_TexCoord0, q = uv * size, h = size * .5;
    int k = int(kind + .5);
    vec4 o = vec4(0);
    if (k == 0) {                       // plates swing shut from the collar outwards
        vec2 n = max(floor(size / vec2(150., 130.)), vec2(1.)), s = size / n, id = floor(q / s), l = fract(q / s) - .5, c = (id + .5) * s;
        float dl = length((c - vec2(h.x, 0.)) / size) * .48 + h1(id) * .10, t = clamp((p - dl) / .40, 0., 1.), e = eo(t), w = max(cos((1. - e) * 1.5708), .02);
        float side = c.x < h.x ? .5 : -.5;                       // hinge on the side that faces the middle
        float x = (l.x - side) / w + side;
        if (t > 0. && abs(x) <= .5) {
            o = texture(source, (id + vec2(x, l.y) + .5) / n);
            float seam = smoothstep(.485, .5, max(abs(x), abs(l.y)));
            o.rgb += vec3(1., .72, .34) * o.a * (seam * .8 + .28 * (1. - e)) * (1. - smoothstep(.75, 1., t));
        }
    } else if (k == 1 || k == 6) {      // painted on in a few broad strokes
        float rows = max(2., floor(size.y / 130.)), r = q.y / size.y * rows, i = floor(r), x = mod(i, 2.) < 1. ? uv.x : 1. - uv.x;
        float dry = vn(vec2(x * 5. + i * 9., q.y * .55)) * .6 + vn(vec2(q.x * .03, q.y * .22)) * .4;
        float g = p * 1.75 - (x * .62 + i / rows * .42 + dry * .34), a = smoothstep(0., .05, g);
        o = texture(source, uv) * a;
        o.rgb *= 1. - .6 * (1. - smoothstep(.0, .22, g)) * (1. - p);
    } else if (k == 2) {                // unrolls downwards
        float e = eo(p * .92 + .08), y = mix(pad + 14., size.y, e), rl = mix(15., 9., e);
        if (q.y < y) { o = texture(source, uv); o.rgb *= 1. - .5 * exp(-(y - q.y) / 16.) * (1. - smoothstep(.85, 1., p)); }
        float v = (q.y - y) / rl, x = abs(q.x - h.x) - (h.x - pad + 8.);
        if (abs(v) < 1. && x < 0.) { float a = smoothstep(0., -1.2, x) * (1. - smoothstep(.85, 1., p)); vec3 c = paper.rgb * (.42 + .62 * sqrt(1. - v * v) - .12 * v); o = over(o, vec4(c, 1.) * a); }
    } else if (k == 3) {                // a gold line is drawn across, the lacquer follows it
        float d = p * 1.5 - (uv.x * .62 + uv.y * .38) - (1. - p) * .06 * sin(uv.y * 9.);
        o = texture(source, uv) * smoothstep(0., .03, d);
        o.rgb += vec3(1., .75, .25) * o.a * exp(-max(d, 0.) * 26.) * .8;
    } else {                            // lines shoot to the edges, the panel fills between them
        float f = eo((p - .18) / .82), y = mix(0., size.y + 40., f), bow = (1. - f) * 60. * (1. - pow(abs(uv.x * 2. - 1.), 2.));
        o = texture(source, uv) * smoothstep(1., -1., q.y - y + bow);
        float g = eo(p / .35);
        for (int i = 0; i < 5; i++) {
            vec2 a = vec2(h.x, pad), b = vec2(pad + (size.x - 2. * pad) * float(i) / 4., size.y - pad), v = (b - a) * g;
            float t = clamp(dot(q - a, v) / max(dot(v, v), 1.), 0., 1.);
            o = over(o, vec4(.95, .97, 1., 1.) * smoothstep(1.8, .7, length(q - a - v * t)) * (1. - smoothstep(.55, .95, p)));
        }
    }
    fragColor = o * qt_Opacity;
}
