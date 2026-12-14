#version 440
// Liquid / lava lamp: soft blobs (metaballs) that drift, swell with the music and merge into one
// another when they meet.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 c1;          // straight rgba, top
    vec4 c2;          // straight rgba, bottom
    vec4 edge;        // outline color (alpha 0 = none)
    float time;
    float count;      // number of blobs, 2..8
    float blobSize;   // 0.5..2
    float bass;
    float mid;
    float treble;
    float react;      // how much the sound swells the blobs
    float aspect;     // width / height
    float aa;         // field softness
    float edgeWidth;  // outline thickness, in field units
};

void main()
{
    vec2 p = (qt_TexCoord0 - 0.5) * vec2(aspect, 1.0);
    float f = 0.0;
    for (int i = 0; i < 8; ++i) {
        float fi = float(i);
        if (fi >= count)
            break;
        float sx = 0.29 + 0.07 * fract(fi * 0.618);
        float sy = 0.23 + 0.05 * fract(fi * 0.382);
        vec2 c = vec2(sin(time * sx + fi * 1.7) * 0.34 * aspect, cos(time * sy + fi * 2.3) * 0.32);
        float band = mod(fi, 3.0) < 0.5 ? bass : (mod(fi, 3.0) < 1.5 ? mid : treble);
        float r = (0.095 + 0.035 * sin(fi * 3.1 + 0.5)) * blobSize * (1.0 + react * (0.55 * bass + 0.45 * band));
        vec2 d = p - c;
        f += r * r / max(dot(d, d), 1e-5);
    }
    float body = smoothstep(1.0 - aa, 1.0 + aa, f);
    vec4 col = mix(c1, c2, qt_TexCoord0.y);
    vec4 outCol = vec4(col.rgb * col.a, col.a) * body;
    if (edge.a > 0.0) {
        // A thin ring just outside the surface.
        float ring = smoothstep(1.0 - edgeWidth - aa, 1.0 - edgeWidth, f) * (1.0 - body);
        outCol += vec4(edge.rgb * edge.a, edge.a) * ring;
    }
    fragColor = outCol * qt_Opacity;
}
