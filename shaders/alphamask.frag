#version 440
// A picture cut out by a shape: the shape (any outline, drawn once in white) or an image decides
// the alpha, keeping its anti-aliased edges.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
};

layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D maskSource;

void main()
{
    fragColor = texture(source, qt_TexCoord0) * texture(maskSource, qt_TexCoord0).a * qt_Opacity;
}
