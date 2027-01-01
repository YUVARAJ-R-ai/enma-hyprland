// Shared by every scene. Coordinates: q = middle of the screen, y down, 1 = the screen's height.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;        // seconds of sound so far (stands still when paused)
    float flow;     // the same, but it runs faster on loud bass
    float pr;       // song progress
    float bass;
    float treb;
    float live;     // 0 still scene, 1 sound is moving it
    float reveal;   // 0 wallpaper, 1 scene
    float aspect;
    float px;       // one pixel in stage units
    float count;    // beats so far
    float drop;     // seconds since the last drop
    vec4 at;        // centre x, y, size, how much of the picture stays in the background
    vec4 cut;       // nearness where the character begins and is full; z = how much the night darkens them
    vec4 agesA;     // seconds since the last beats, newest first
    vec4 agesB;
    mat4 s0;        // 32 bars
    mat4 s1;
    vec4 ground;
    vec4 drawing;
    vec4 hot;
    vec4 accent;
    vec4 over;
};
layout(binding = 1) uniform sampler2D image;
layout(binding = 2) uniform sampler2D depthMap;

const float TAU = 6.2831853;
float h1(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float a = .5, s = 0.; for (int i = 0; i < 4; i++) { s += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 7.3; a *= .5; } return s; }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }
float eo(float x) { x = clamp(x, 0., 1.); return 1. - pow(1. - x, 4.); }
float bar(int i) { i = clamp(i, 0, 31); return i < 16 ? s0[i & 3][i >> 2] : s1[i & 3][(i - 16) >> 2]; }
float sp(float x) { x = clamp(x, 0., 1.) * 31.; float i = floor(x), f = x - i; return mix(bar(int(i)), bar(int(i) + 1), f * f * (3. - 2. * f)); }
float age(int i) { return i < 4 ? agesA[i] : agesB[i - 4]; }
float line(float d, float w) { return smoothstep(w + px, w - px * .5, abs(d)); }   // crisp stroke, w = half width
