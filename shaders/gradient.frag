#version 440
// Paints a gradient through the alpha of `source` (e.g. a white stroke): gradient and spinning
// neon borders without a second texture or a thresholded mask, so edges keep their anti-aliasing.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 c1;      // straight (non-premultiplied) rgba
    vec4 c2;
    vec4 c3;
    float conic;  // 0 = linear, top-left to bottom-right; 1 = conic around the center
    float three;  // 1 = three color stops
    float angle;  // conic rotation, radians
    float aspect; // width / height
};

layout(binding = 1) uniform sampler2D source;

vec4 ramp2(vec4 a, vec4 b, float t) { return mix(a, b, clamp(t, 0.0, 1.0)); }

void main()
{
    float alpha = texture(source, qt_TexCoord0).a;
    vec4 c;
    if (conic > 0.5) {
        vec2 d = (qt_TexCoord0 - 0.5) * vec2(aspect, 1.0);
        float t = fract((atan(-d.y, d.x) - angle) / 6.2831853);
        if (three > 0.5)
            c = t < 1.0 / 3.0 ? ramp2(c1, c2, t * 3.0) : t < 2.0 / 3.0 ? ramp2(c2, c3, t * 3.0 - 1.0) : ramp2(c3, c1, t * 3.0 - 2.0);
        else
            c = t < 0.5 ? ramp2(c1, c2, t * 2.0) : ramp2(c2, c1, t * 2.0 - 1.0);
    } else {
        float a2 = aspect * aspect;
        float t = (qt_TexCoord0.x * a2 + qt_TexCoord0.y) / (a2 + 1.0);
        c = three > 0.5 ? (t < 0.5 ? ramp2(c1, c2, t * 2.0) : ramp2(c2, c3, t * 2.0 - 1.0)) : ramp2(c1, c2, t);
    }
    fragColor = vec4(c.rgb * c.a, c.a) * alpha * qt_Opacity;
}
