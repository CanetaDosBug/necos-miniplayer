#version 440
// Neco's Miniplayer image effects: chroma key + hue + saturation + brightness.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 keyColor;
    float tolerance;
    float softness;
    float chroma;
    float hue;
    float saturation;
    float brightness;
};

layout(binding = 1) uniform sampler2D source;

// Hue rotation around the gray axis (Rodrigues' formula).
vec3 hueRotate(vec3 c, float a)
{
    const vec3 k = vec3(0.57735);
    float ca = cos(a);
    return c * ca + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - ca);
}

void main()
{
    vec4 px = texture(source, qt_TexCoord0); // premultiplied
    float a = px.a;
    vec3 rgb = a > 0.0 ? px.rgb / a : vec3(0.0);
    if (chroma > 0.5) {
        float d = distance(rgb, keyColor.rgb);
        a *= smoothstep(tolerance, tolerance + softness + 0.0001, d);
    }
    rgb = hueRotate(rgb, hue);
    float l = dot(rgb, vec3(0.299, 0.587, 0.114));
    rgb = clamp(mix(vec3(l), rgb, saturation) + brightness, 0.0, 1.0);
    fragColor = vec4(rgb * a, a) * qt_Opacity;
}
