#version 440
// A hanging banner: dyed cloth with folds and a notched end, unrolling downwards.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float t;
    float dye;        // 0..3
    float hot;        // 1 = gold border: this one waits for the owner
};
void main() {
    vec2 p = qt_TexCoord0 * size;
    float k = floor(dye + .5), x = abs(p.x - size.x * .5) / (size.x * .5), end = size.y * t - 34. * (1. - x), d = min(end - p.y, size.x * .5 * (1. - x));
    vec3 c = k < .5 ? vec3(.427, .078, .067) : k < 1.5 ? vec3(.114, .227, .290) : k < 2.5 ? vec3(.153, .251, .184) : vec3(.227, .208, .278);
    float g = (p.x + p.y * .176) / (size.x + size.y * .176);
    float f = g < .34 ? mix(0., .067, smoothstep(.20, .34, g)) : g < .52 ? mix(.067, -.133, (g - .34) / .18) : g < .70 ? mix(-.133, .067, (g - .52) / .18) : mix(.067, -.2, (g - .70) / .30);
    c = f > 0. ? mix(c, vec3(1.), f) : c * (1. + f);
    c *= .97 + .05 * step(.5, fract(p.y * .5)) * step(.5, fract(p.x * .5));   // weave
    c = mix(c, vec3(.851, .659, .306), hot * smoothstep(3.6, 2.6, d));
    fragColor = vec4(c, 1.) * smoothstep(0., 1., d) * qt_Opacity;
}
