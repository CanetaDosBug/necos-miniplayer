#version 440
// How a picture is printed or shown: greys, two inks, the round dots of a newspaper, the lines of
// an engraving, a 1-bit screen, big pixels or teletext blocks. The pattern is measured in the
// element's own pixels, so it stays put and looks the same on every screen; each dot, line and
// block takes the average of the picture around it (from the smaller copies of the texture).

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 ink;       // premultiplied, like every color here
    vec4 paper;
    vec2 size;      // the element, in its own pixels
    float mode;     // 1 greys, 2 two inks, 3 dots, 4 lines, 5 dither, 6 pixels, 7 mosaic
    float cell;     // one dot, line or block, in the element's pixels
    float angle;    // radians
    float contrast;
    float levels;   // of each color, for the pixels
    float texels;   // texture pixels in one of the element's pixels
    vec2 tones;     // how light the picture's black and its white are
};

layout(binding = 1) uniform sampler2D source;

vec4 average(vec2 p)
{
    return textureLod(source, clamp(p / size, 0.0, 1.0), max(0.0, log2(cell * texels) - 0.5));
}

vec3 stronger(vec3 c) { return clamp(((c - tones.x) / max(0.1, tones.y - tones.x) - 0.5) * contrast + 0.5, 0.0, 1.0); }

// (where the picture is transparent there is nothing to print: as light as paper)
vec3 plain(vec4 c) { return c.a > 0.004 ? stronger(c.rgb / c.a) : vec3(1.0); }

float light(vec4 c) { return dot(plain(c), vec3(0.299, 0.587, 0.114)); }

// Dots on a turned grid, bigger where it is darker. In the dark they grow into each other.
float dots(vec2 p, float pix)
{
    float c = cos(angle), s = sin(angle);
    mat2 turn = mat2(c, -s, s, c);
    vec2 q = p * turn / cell;
    vec2 first = floor(q - 0.5);
    float ink = 0.0;
    for (int i = 0; i < 4; ++i) {
        vec2 mid = first + vec2(mod(float(i), 2.0), floor(float(i) / 2.0)) + 0.5;
        float dark = 1.0 - light(average(turn * mid * cell + size * 0.5));
        // (the radius that covers that share of the square; past 0.785 the dots overlap)
        float r = dark < 0.785 ? sqrt(dark / 3.14159) : 0.7071 - 0.45 * sqrt(1.0 - dark);
        float px = r * cell / pix;
        ink += clamp((r - distance(q, mid)) * cell / pix + 0.5, 0.0, 1.0) * min(1.0, px * px * 3.14159);
    }
    return min(1.0, ink);
}

// Parallel lines, thicker where it is darker.
float line(vec2 p, float turned, float pix, float from, float to)
{
    vec2 across = vec2(-sin(turned), cos(turned));
    float v = dot(p, across) / cell;
    float mid = floor(v) + 0.5;
    float dark = 1.0 - light(average(p + across * (mid - v) * cell + size * 0.5));
    float thick = clamp((dark - from) / (1.0 - from), 0.0, 1.0) * to;
    float d = abs(v - mid), k = cell / pix;
    // (the next line counts too, so that full black has no seams)
    return clamp((thick * 0.5 - d) * k + 0.5, 0.0, 1.0) * min(1.0, thick * k) + clamp((thick * 0.5 - 1.0 + d) * k + 0.5, 0.0, 1.0) * step(0.5, thick);
}

// The order in which the squares of an 8 × 8 screen turn dark (0..1).
float bayer(vec2 i)
{
    float v = 0.0, k = 1.0;
    for (int n = 0; n < 3; ++n) {
        vec2 b = mod(floor(i), 2.0);
        v += k * fract(b.x * 0.5 + b.y * 0.75);
        k *= 0.25;
        i *= 0.5;
    }
    return v + 1.0 / 128.0;
}

// Teletext: 2 × 3 blocks share two of eight pure colors, one for the lighter ones and one for the
// darker ones. What counts as light is measured on the whole picture (its smallest copy): a pale
// cover isn't one white square, nor a dark one a black one.
vec3 mosaic(vec2 i)
{
    vec2 corner = floor(i / vec2(2.0, 3.0)) * vec2(2.0, 3.0);
    vec3 mean = vec3(0.0);
    for (int n = 0; n < 6; ++n)
        mean += plain(average((corner + vec2(mod(float(n), 2.0), floor(float(n) / 2.0)) + 0.5) * cell)) / 6.0;
    const vec3 eye = vec3(0.299, 0.587, 0.114);
    float middle = dot(mean, eye);
    vec3 bright = vec3(0.0), deep = vec3(0.0);
    float brights = 0.0;
    for (int n = 0; n < 6; ++n) {
        vec3 c = plain(average((corner + vec2(mod(float(n), 2.0), floor(float(n) / 2.0)) + 0.5) * cell));
        float up = step(middle, dot(c, eye));
        bright += c * up;
        deep += c * (1.0 - up);
        brights += up;
    }
    bright /= max(1.0, brights);
    deep = brights > 5.5 ? bright : deep / (6.0 - brights);
    float mine = step(middle, dot(plain(average((i + 0.5) * cell)), eye));
    vec3 halfway = vec3(mix(0.5, light(textureLod(source, vec2(0.5), 16.0)), 0.8));
    return mix(step(halfway, deep), step(halfway, bright), mine);
}

vec4 block(vec2 i)
{
    i = clamp(i, vec2(0.0), ceil(size / cell) - 1.0);
    vec4 c = average((i + 0.5) * cell);
    float solid = step(0.5, c.a);
    if (mode < 5.5)
        return (light(c) > bayer(i) ? paper : ink) * solid;
    if (mode < 6.5)
        return vec4(floor(plain(c) * (levels - 1.0) + 0.5) / (levels - 1.0), 1.0) * solid;
    return vec4(mosaic(i), 1.0) * solid;
}

// Square blocks. A screen pixel that falls on the edge between two takes a share of both, so that
// they all look the same size when they don't measure a whole number of pixels.
vec4 blocks(vec2 p, float pix)
{
    vec2 q = p / cell, i = floor(q), f = q - i;
    vec2 other = i + sign(f - 0.5);
    vec2 w = clamp(0.5 - min(f, 1.0 - f) * cell / pix, 0.0, 0.5);
    vec4 c = block(i);
    if (w.x > 0.01)
        c = mix(c, block(vec2(other.x, i.y)), w.x);
    if (w.y > 0.01) {
        vec4 d = block(vec2(i.x, other.y));
        if (w.x > 0.01)
            d = mix(d, block(other), w.x);
        c = mix(c, d, w.y);
    }
    return c;
}

void main()
{
    vec2 p = qt_TexCoord0 * size;
    float pix = max(0.0001, length(vec2(dFdx(p.x), dFdy(p.x)))); // one pixel of the screen
    vec4 here = texture(source, qt_TexCoord0);
    vec4 c;
    if (mode < 1.5)
        c = vec4(vec3(light(here)), 1.0) * here.a;
    else if (mode < 2.5)
        c = mix(ink, paper, light(here)) * here.a;
    else if (mode < 3.5)
        c = mix(paper, ink, dots(p - size * 0.5, pix)) * here.a;
    else if (mode < 4.5) {
        // The darkest parts get a second set of lines across the first.
        float a = line(p - size * 0.5, angle, pix, 0.0, 0.85);
        float b = line(p - size * 0.5, angle + 1.2, pix, 0.6, 1.0);
        c = mix(paper, ink, clamp(1.0 - (1.0 - a) * (1.0 - b), 0.0, 1.0)) * here.a;
    } else
        c = blocks(p, pix);
    fragColor = c * qt_Opacity;
}
