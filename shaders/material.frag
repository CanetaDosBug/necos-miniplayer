#version 440
// Material for any shape: a glossy sheen across the top (glass, Aqua, Frutiger Aero), a 3D edge
// lit from the top-left (soft and rounded, or the hard two-tone edge of classic desktops), raised
// or sunken, and an inner glow. The shape's own alpha tells where its edges are, so it works for
// circles, clouds, stars or any SVG alike.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 texel;          // one texture pixel, in texture coordinates
    float pxScale;       // texture pixels per logical pixel
    float gloss;         // 0..1
    float glossSize;     // how far down the sheen reaches (fraction of the height)
    float bevel;         // 0..1
    float bevelSize;     // logical pixels
    float bevelHard;     // 0 = soft and rounded, 1 = hard two-tone edge
    float bevelSunken;   // 0 = raised, 1 = sunken
    float innerGlow;     // 0..1
    vec4 glowColor;      // straight rgba
    vec4 lightColor;     // straight rgba: the lit edge
    vec4 shadeColor;     // straight rgba: the edge in shadow
};

layout(binding = 1) uniform sampler2D source;

const float TAU = 6.2831853;

// Mean alpha on a ring around uv (how "inside" this point is) and the direction towards the inside.
void ring(vec2 uv, float radiusPx, out float mean, out vec2 inward)
{
    mean = 0.0;
    inward = vec2(0.0);
    vec2 r = texel * radiusPx * pxScale;
    for (int i = 0; i < 16; ++i) {
        float ang = float(i) / 16.0 * TAU;
        vec2 d = vec2(cos(ang), sin(ang));
        vec2 q = uv + d * r;
        // Past the edge of the texture is outside the shape (a rectangle fills its whole box).
        float s = (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) ? 0.0 : texture(source, q).a;
        mean += s;
        inward += d * s;
    }
    mean /= 16.0;
    inward /= 16.0;
}

void main()
{
    vec2 uv = qt_TexCoord0;
    vec4 c = texture(source, uv);
    if (c.a < 0.003) {
        fragColor = c * qt_Opacity;
        return;
    }
    vec3 rgb = c.rgb / c.a; // the layer is premultiplied

    // ---- 3D edge ----
    if (bevel > 0.001) {
        float m; vec2 inward;
        ring(uv, max(0.75, bevelSize), m, inward);
        // How close to the edge: 0 deep inside, rising towards it.
        float soft = clamp((1.0 - m) * 2.2, 0.0, 1.0);
        soft = soft * soft * (3.0 - 2.0 * soft);
        float hard = step(0.015, 1.0 - m);
        float k = mix(soft, hard, bevelHard);
        vec2 outward = -inward;
        float len = length(outward);
        vec2 n = len > 1e-4 ? outward / len : vec2(0.0);
        vec2 light = normalize(vec2(-0.62, -0.78)); // from the top-left (y points down)
        float facing = dot(n, light);
        if (bevelHard > 0.5) // classic edges: top and left lit, bottom and right in shadow
            facing = sign(facing) * step(0.2, abs(facing));
        float side = bevelSunken > 0.5 ? -1.0 : 1.0;
        float lit = max(0.0, facing * side) * k * bevel;
        float shade = max(0.0, -facing * side) * k * bevel;
        rgb = mix(rgb, lightColor.rgb, clamp(lit * lightColor.a, 0.0, 1.0));
        rgb = mix(rgb, shadeColor.rgb, clamp(shade * shadeColor.a, 0.0, 1.0));
    }

    // ---- inner glow ----
    if (innerGlow > 0.001) {
        float m; vec2 inward;
        ring(uv, 7.0, m, inward);
        float e = clamp((1.0 - m) * 2.0, 0.0, 1.0);
        rgb = mix(rgb, glowColor.rgb, clamp(e * innerGlow * glowColor.a, 0.0, 1.0));
    }

    // ---- glossy sheen ----
    if (gloss > 0.001) {
        // Kept a few pixels inside the shape, so a thin bright rim of the body shows around it.
        float m; vec2 inward;
        ring(uv, 2.5, m, inward);
        float inside = smoothstep(0.92, 1.0, m);
        // Its lower edge curves up towards the sides, like light reflected on a rounded surface.
        float x = uv.x * 2.0 - 1.0;
        float bottom = glossSize * (1.0 - 0.28 * x * x);
        float edgeAA = 1.5 * texel.y * pxScale + 0.004;
        float under = 1.0 - smoothstep(bottom - edgeAA, bottom + edgeAA, uv.y);
        float fade = mix(0.78, 0.14, clamp(uv.y / max(0.01, bottom), 0.0, 1.0));
        rgb = mix(rgb, vec3(1.0), clamp(under * inside * fade * gloss, 0.0, 1.0));
    }

    fragColor = vec4(rgb * c.a, c.a) * qt_Opacity;
}
