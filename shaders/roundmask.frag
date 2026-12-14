#version 440
// Draws a texture (album art, pictures) inside a rounded rectangle or an ellipse, computed per
// pixel: it always fits the element exactly (at any zoom or screen scale), edges stay smooth,
// and every corner can have its own radius.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 radii;    // top-left, top-right, bottom-right, bottom-left, in item pixels
    vec2 size;     // item size, in item pixels
    float aa;      // item pixels per screen pixel (edge smoothing width)
    float ellipse; // 1 = ellipse instead of a rounded rectangle
};

layout(binding = 1) uniform sampler2D source;

float roundBox(vec2 p, vec2 halfSize, vec4 r)
{
    float rad = p.x < 0.0 ? (p.y < 0.0 ? r.x : r.w) : (p.y < 0.0 ? r.y : r.z);
    vec2 q = abs(p) - halfSize + rad;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - rad;
}

float ellipseDist(vec2 p, vec2 r)
{
    // Inigo Quilez's cheap ellipse distance: exact on circles, close enough elsewhere.
    float k0 = length(p / r);
    float k1 = max(length(p / (r * r)), 1e-5);
    return k0 * (k0 - 1.0) / k1;
}

void main()
{
    vec2 p = (qt_TexCoord0 - 0.5) * size;
    float d = ellipse > 0.5 ? ellipseDist(p, size * 0.5) : roundBox(p, size * 0.5, radii);
    float a = clamp(0.5 - d / max(aa, 1e-4), 0.0, 1.0);
    fragColor = texture(source, qt_TexCoord0) * a * qt_Opacity;
}
