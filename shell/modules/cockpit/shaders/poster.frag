#version 440
// A wanted poster: old paper with browned edges and a shadow. `pad` is the room around it.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float pad;
    float hot;
};
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float box(vec2 p, vec2 h) { vec2 q = abs(p) - h; return length(max(q, 0.)) + min(max(q.x, q.y), 0.); }
void main() {
    vec2 p = (qt_TexCoord0 - .5) * size, h = size * .5 - pad;
    float d = box(p, h), g = clamp(dot(p / h, vec2(.34, .94)) * .5 + .5, 0., 1.);
    vec3 c = mix(vec3(.925, .827, .627), vec3(.812, .659, .420), g) * (.95 + .07 * vn(p / 23.) + .04 * vn(p * vec2(.4, 1.1)));
    c *= 1. - .30 * exp(d / 13.);
    float sh = .6 * exp(-max(box(p - vec2(0., 9.), h - 5.), 0.) / 9.) * smoothstep(0., -pad * .4, max(abs(p.x) - size.x * .5, abs(p.y) - size.y * .5));
    vec4 o = vec4(0., 0., 0., sh);
    float edge = smoothstep(4.6, 3.6, d) * hot;
    o = mix(o, vec4(.784, .196, .122, 1.), edge);
    o = mix(o, vec4(c, 1.), smoothstep(.6, -.6, d));
    fragColor = o * qt_Opacity;
}
