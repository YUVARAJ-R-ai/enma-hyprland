// The stage every scene stands on: the picture's background becomes the world's drawing, the scene plays on it,
// and the character stands in front (near parts of the depth map). A scene supplies behind(), infront() and lamp().
void main() {
    vec2 uv = qt_TexCoord0, q = (uv - .5) * vec2(aspect, 1.);
    vec2 im = aspect > 1.6 ? vec2(uv.x, (uv.y - .5) * 1.6 / aspect + .5) : vec2((uv.x - .5) * aspect / 1.6 + .5, uv.y);
    vec3 pic = texture(image, im).rgb, c = pic;
    float in_ = 1., edge = 9.;
    if (reveal < 1.) { edge = length(q - at.xy) - reveal * 2.3 + .15; in_ = smoothstep(.05, -.05, edge + (fbm(q * 7.) - .47) * .10); }
    if (in_ > 0.) {
        vec4 d = texture(depthMap, im);
        float m = smoothstep(cut.x, cut.y, d.r);
        vec3 s = vec3(0.);
        if (m < .996) {
            float z = 1. - .55 * smoothstep(.35, 1.05, length(q / vec2(aspect, 1.)) * 1.5);
            s = mix(ground.rgb, drawing.rgb, d.g * .30 * z);
            s = mix(s, pic * .92, at.w);
            s = behind(q, s);
        }
        s = mix(s, pic * (1. + lamp(q)), m);
        // the lower edge sinks into the ground, so the title and the controls always read
        float low = smoothstep(.04, .46, q.y + .16 * smoothstep(.25, -.75, q.x / aspect * 1.6));
        s = mix(s, ground.rgb, low * .92);
        s = infront(q, s, m);
        c = mix(pic, s, in_);
        c = mix(c, drawing.rgb, exp(-abs(edge) * 46.) * .8 * smoothstep(1., .75, reveal));
    }
    fragColor = vec4(c, 1.) * qt_Opacity;
}
