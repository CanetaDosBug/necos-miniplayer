#version 440
// A water ripple across the whole player: the picture refracts as a ring travels out from a
// point (a pressed button, or the center when the song changes) and fades away. The highlight is
// only added where the player has pixels, so no ring floats over transparent areas.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 tint;       // straight rgba
    vec2 center;     // uv
    float progress;  // 0..1
    float aspect;    // width / height
    float reach;     // final ring radius, in height units
    float strength;  // 0..1
};

layout(binding = 1) uniform sampler2D source;

void main()
{
    vec2 d = (qt_TexCoord0 - center) * vec2(aspect, 1.0);
    float dist = length(d);
    float r = progress * reach;
    float x = (dist - r) / 0.09;
    float wave = exp(-x * x) * (1.0 - progress) * strength;
    vec2 dir = dist > 1e-4 ? d / dist : vec2(0.0);
    vec2 offset = dir * wave * 0.022 / vec2(aspect, 1.0);
    vec4 c = texture(source, qt_TexCoord0 - offset);
    vec4 glow = vec4(tint.rgb * tint.a, tint.a) * wave * 0.32 * c.a;
    fragColor = (c + glow) * qt_Opacity;
}
