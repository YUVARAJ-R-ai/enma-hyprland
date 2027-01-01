#version 440
// An app icon in the world's colours: its darks, middles and lights along one ramp, so its shape stays.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 low;
    vec4 mid;
    vec4 high;
};
layout(binding = 1) uniform sampler2D source;
void main() {
    vec4 p = texture(source, qt_TexCoord0);
    float l = sqrt(dot(p.rgb / max(p.a, .001), vec3(.299, .587, .114)));   // sqrt: most icons are mid-dark, and would sink into the plate
    l = clamp((l - .25) / .72, 0., 1.);
    vec3 c = l < .5 ? mix(low.rgb, mid.rgb, l * 2.) : mix(mid.rgb, high.rgb, l * 2. - 1.);
    fragColor = vec4(c, 1.) * p.a * qt_Opacity;
}
