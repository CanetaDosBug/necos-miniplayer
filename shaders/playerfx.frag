#version 440
// Whole-player effects for song changes (and a few click effects): the player is drawn into a
// texture for the length of the effect and comes back out through one of these.
//   1 glitch      sliced rows shifted sideways, with a red/cyan split
//   2 pixelate    big pixels that sharpen back
//   3 zoomblur    a quick zoom blur from the middle
//   4 flash       a flash of color
//   5 colorwave   a band of shifted hue sweeping across
//   6 shine       a glassy reflection sweeping across (Aero)
//   7 wave        a wavy wobble that settles
//   8 split       the colors drift apart and back
//   9 flicker     the light stutters off and on, like a neon tube starting up

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float mode;
    float progress;   // 0..1
    float strength;   // 0.2..2
    vec4 tint;        // straight rgba
    vec2 texel;       // one texture pixel
    float aspect;     // width / height
    float seed;
};

layout(binding = 1) uniform sampler2D source;

float hash(float n) { return fract(sin(n * 91.3458 + seed * 47.13) * 47453.5453); }

vec3 hueShift(vec3 c, float a)
{
    const vec3 k = vec3(0.57735);
    float ca = cos(a);
    return c * ca + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - ca);
}

void main()
{
    vec2 uv = qt_TexCoord0;
    // Rises and falls once over the effect.
    float env = sin(3.14159265 * clamp(progress, 0.0, 1.0)) * strength;
    int m = int(mode + 0.5);
    vec4 c;

    if (m == 1) { // glitch
        float rows = 14.0;
        float row = floor(uv.y * rows);
        float step8 = floor(progress * 10.0);
        float h = hash(row + step8 * 13.0);
        float shift = (h > 0.55 ? (h - 0.55) * 0.18 : 0.0) * env * sign(hash(row * 3.1 + step8) - 0.5);
        vec2 q = vec2(uv.x + shift, uv.y);
        float split = 0.012 * env;
        vec4 base = texture(source, q);
        float r = texture(source, q + vec2(split, 0.0)).r;
        float b = texture(source, q - vec2(split, 0.0)).b;
        c = vec4(r, base.g, b, base.a);
    } else if (m == 2) { // pixelate
        float block = max(1.0, 1.0 + 22.0 * env);
        vec2 cell = texel * block;
        c = texture(source, (floor(uv / cell) + 0.5) * cell);
    } else if (m == 3) { // zoom blur
        vec2 dir = uv - vec2(0.5);
        c = vec4(0.0);
        for (int i = 0; i < 10; ++i)
            c += texture(source, vec2(0.5) + dir * (1.0 - 0.14 * env * float(i) / 9.0));
        c /= 10.0;
    } else if (m == 4) { // flash
        c = texture(source, uv);
        c.rgb = mix(c.rgb, tint.rgb * c.a, clamp(env * 0.7 * tint.a, 0.0, 1.0));
    } else if (m == 5) { // color wave
        c = texture(source, uv);
        float band = exp(-pow((uv.x - (progress * 1.4 - 0.2)) * 4.0, 2.0));
        if (c.a > 0.0)
            c.rgb = hueShift(c.rgb / c.a, band * strength * 3.0) * c.a;
    } else if (m == 6) { // shine
        c = texture(source, uv);
        float d = (uv.x * aspect + uv.y * 0.6) / (aspect + 0.6);
        float pos = progress * 1.5 - 0.25;
        float band = smoothstep(0.09, 0.0, abs(d - pos)) * 0.55 + smoothstep(0.02, 0.0, abs(d - pos - 0.06)) * 0.35;
        c.rgb += vec3(band * strength) * c.a;
    } else if (m == 7) { // wave
        float a = 0.018 * env;
        vec2 q = uv + vec2(sin(uv.y * 18.0 + progress * 20.0) * a, sin(uv.x * 14.0 + progress * 16.0) * a * 0.6);
        c = texture(source, q);
    } else if (m == 8) { // color split
        vec2 dir = (uv - vec2(0.5)) * 0.03 * env;
        vec4 base = texture(source, uv);
        c = vec4(texture(source, uv + dir).r, base.g, texture(source, uv - dir).b, base.a);
    } else if (m == 9) { // flicker: dark for a few uneven moments, then steady
        c = texture(source, uv);
        float t = clamp(progress, 0.0, 1.0);
        float slot = floor(t * 16.0);
        float off = (t < 0.7 && (slot == 0.0 || slot == 3.0 || hash(slot) > 0.55)) ? 1.0 : 0.0;
        c.rgb *= 1.0 - off * clamp(0.8 * strength, 0.0, 0.92);
    } else {
        c = texture(source, uv);
    }
    fragColor = c * qt_Opacity;
}
