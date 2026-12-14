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
        // Whole turns per loop (time goes 0..1 over 10 minutes): about 0.3 rad/s, like before.
        float sx = 6.2831853 * floor(28.0 + 7.0 * fract(fi * 0.618));
        float sy = 6.2831853 * floor(22.0 + 5.0 * fract(fi * 0.382));
        float r0 = (0.095 + 0.035 * sin(fi * 3.1 + 0.5)) * blobSize;
        // Each blob drifts only as far as its loudest size still fits in the box, with some extra
        // room for the swelling that happens when blobs merge near the edge.
        vec2 room = max(vec2(0.5 * aspect, 0.5) - vec2(r0 * (1.0 + react) * 1.45), vec2(0.0));
        vec2 c = vec2(sin(time * sx + fi * 1.7), cos(time * sy + fi * 2.3)) * room;
        float band = mod(fi, 3.0) < 0.5 ? bass : (mod(fi, 3.0) < 1.5 ? mid : treble);
        float r = r0 * (1.0 + react * (0.55 * bass + 0.45 * band));
        vec2 d = p - c;
        f += r * r / max(dot(d, d), 1e-5);
    }
    // Blobs that merge can still reach the sides: there they round off like lava touching the
    // glass, instead of being cut flat by the edge of the box.
    float wall = min(min(qt_TexCoord0.x, 1.0 - qt_TexCoord0.x) * aspect, min(qt_TexCoord0.y, 1.0 - qt_TexCoord0.y));
    f *= smoothstep(0.0, 0.06, wall);
    // Antialias over one screen pixel wherever the surface is (the field is steep around small
    // blobs and shallow around merged ones, so a fixed width would blur some edges).
    // The field spikes at each blob's center: clamp it first, or the derivative blows up there.
    float fc = min(f, 4.0);
    float fw = max(fwidth(fc) * 0.85, 0.002);
    float body = smoothstep(1.0 - fw, 1.0 + fw, fc);
    vec4 col = mix(c1, c2, qt_TexCoord0.y);
    vec4 outCol = vec4(col.rgb * col.a, col.a) * body;
    if (edge.a > 0.0) {
        // A thin ring just outside the surface.
        float ring = smoothstep(1.0 - edgeWidth - aa, 1.0 - edgeWidth, f) * (1.0 - body);
        outCol += vec4(edge.rgb * edge.a, edge.a) * ring;
    }
    fragColor = outCol * qt_Opacity;
}
