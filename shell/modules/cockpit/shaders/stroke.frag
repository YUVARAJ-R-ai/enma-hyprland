#version 440
// One brush stroke as a gauge: 150 bristles, each running dry at its own length.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float value;      // 0..1 of the width
    float t;          // how far the brush has moved
    float seed;
    vec4 ink;
};
float h(float n) { return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453); }
void main() {
    vec2 u = qt_TexCoord0;
    float L = max(value, .02), x = u.x / L, bow = sin(x * 3.1416) * .05 - .03 * x;   // the hand's arc
    float row = (u.y + bow - .13) / .75, sum = 0.;
    for (int k = -1; k <= 1; k++) {
        float i = floor(row * 95.) + float(k), v = (i + .5) / 95.;
        if (v < 0. || v > 1.) continue;
        float e = 1. - pow(abs(v * 2. - 1.), 3.) * .05, end = (.62 + .38 * pow(h(i), .6)) * e, start = (.007 + .010 * h(i + 300.) + abs(v * 2. - 1.) * .010) / L;
        float dry = 1. - .55 * smoothstep(.45, 1., x / end) * step(.35, h(floor(x * 60.) + i * 7.));
        float line = smoothstep(1.35, .55, abs(row * 95. - i - .5) / (.45 + .55 * h(i + 90.)));
        sum = max(sum, line * (.62 + .38 * h(i + 500.)) * dry * smoothstep(end, end - .012 / L, x) * smoothstep(start - .003 / L, start, x));
    }
    float body = .86 * smoothstep(.0, .05, row) * smoothstep(1., .95, row) * smoothstep(.75, .30, x) * smoothstep(.010 / L, .028 / L, x);
    sum = max(sum, body);
    fragColor = ink * sum * step(u.x, t) * qt_Opacity;
}
