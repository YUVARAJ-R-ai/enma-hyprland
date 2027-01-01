#version 440
// The wallpaper as its own line drawing, growing as a ring from the bottom centre (approved mockup).
// Transparent outside the ring, so the windows underneath are swept over.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float rd;         // 0 = nothing, 1 = everything
    vec2 size;
    vec4 ground;
    vec4 drawing;
    float asp;
    float light;      // 1 when the ground is paper: dark lines, no glow
};
layout(binding = 1) uniform sampler2D map;   // red = nearness, green = lines

float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float a = .5, s = 0.; for (int i = 0; i < 4; i++) { s += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 7.3; a *= .5; } return s; }

void main() {
    vec2 u = qt_TexCoord0;
    float a = size.x / size.y;
    vec2 q = vec2((u.x - .5) * a, .5 - u.y);
    float r = length(q - vec2(0., -.46)) - rd * 1.75 + .22;
    if (rd < 1. && r > .12) { fragColor = vec4(0.); return; }
    float inside = rd >= 1. ? 1. : smoothstep(.04, -.04, r + (fbm(q * 7.) - .47) * .08);
    vec2 v = a > asp ? vec2(u.x, (u.y - .5) * asp / a + .5) : vec2((u.x - .5) * a / asp + .5, u.y);
    vec2 d = texture(map, (v - .5) / (1.03 + .03 * rd) + .5).rg;
    float strength = d.g * (.45 + .55 * d.r) * mix(.62, .55, light) * (.34 + .66 * exp(-pow((u.x - .52) / .17, 2.)));
    vec3 c = mix(ground.rgb, drawing.rgb, strength) + (1. - light) * drawing.rgb * .035 * exp(-dot(q, q) * 3.);
    float edge = exp(-abs(r) * 46.) * .8 * smoothstep(1., .75, rd);
    fragColor = vec4(mix(c * inside, drawing.rgb, edge), mix(inside, 1., edge)) * qt_Opacity;
}
