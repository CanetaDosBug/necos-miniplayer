#version 440
// Glow / drop shadow: a blurred, tinted copy of an element's silhouette, drawn *behind* the
// element. The element itself is never turned into a texture, so its text and edges stay crisp.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 tint;      // straight (non-premultiplied) rgba
    vec2 spread;    // blur radius, in texture coordinates
    float lodBias;  // picks the mip level that matches the radius
    vec4 outline;  // radius and shadow offset, in texture coordinates
    float strength; // alpha gain (thin neon strokes need > 1 to glow visibly)
};

layout(binding = 1) uniform sampler2D source;

void main()
{
    // Three rings of eight taps over a mipmapped texture: every tap is already an average, so a
    // handful of them gives a smooth, gaussian-looking falloff at a tiny cost.
    float a = texture(source, qt_TexCoord0, lodBias).a * 0.2;
    float total = 0.2;
    for (int ring = 1; ring <= 3; ++ring) {
        float r = float(ring) / 3.0;
        float w = exp(-2.2 * r * r);
        float turn = ring == 2 ? 0.3926991 : 0.0; // stagger the middle ring
        for (int i = 0; i < 8; ++i) {
            float ang = float(i) * 0.7853982 + turn;
            a += texture(source, qt_TexCoord0 + vec2(cos(ang), sin(ang)) * spread * r, lodBias).a * w;
            total += w;
        }
    }
    a = clamp(a / total * strength, 0.0, 1.0) * tint.a;
    // A crisp contour under the lettering, in the same ink as the soft shadow.
    if (outline.x > 0.0) {
        for (int i = 0; i < 32; ++i) {
            float ang = float(i) * 0.19634954;
            vec2 uv = qt_TexCoord0 + outline.zw + vec2(cos(ang), sin(ang)) * outline.xy;
            a = max(a, texture(source, uv).a * tint.a);
        }
    }
    fragColor = vec4(tint.rgb * a, a) * qt_Opacity;
}
