#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float waveWidth;
    float waveHeight;
    float frameWidth;
    float spread;
    float rise;
    vec4 tint;
};

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float mist(vec2 p) {
    vec2 cell = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), u.x),
               mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), u.x), u.y);
}

void main() {
    vec2 pixel = vec2(qt_TexCoord0.x * waveWidth, (1.0 - qt_TexCoord0.y) * waveHeight);
    float inset = frameWidth * 0.5;
    float edge = waveWidth * 0.5 - inset;
    float radius = min(15.0, edge * 0.5);
    vec2 p = vec2(abs(pixel.x - waveWidth * 0.5), pixel.y);
    vec2 corner = vec2(edge - radius, inset + radius);
    float distanceToRail;
    float along;
    if (p.x < corner.x && p.y < corner.y) {
        distanceToRail = abs(p.y - inset);
        along = p.x;
    } else if (p.y >= corner.y) {
        distanceToRail = abs(p.x - edge);
        along = corner.x + radius * 1.570796 + p.y - corner.y;
    } else {
        vec2 delta = p - corner;
        distanceToRail = abs(length(delta) - radius);
        along = corner.x + radius * atan(max(0.0, delta.x), -delta.y);
    }

    float cornerEnd = corner.x + radius * 1.570796;
    float front = mix(min(110.0, cornerEnd), cornerEnd, spread) + rise * min(88.0, waveHeight - corner.y);
    // Slowly drifting, overlapping puffs: density and thickness vary together.
    float broad = mist(pixel / vec2(61.0, 14.0) + vec2(-spread * 1.9, rise * 0.5));
    float fine = mist(pixel / vec2(24.0, 8.0) + vec2(spread * 0.7, 3.0));
    float cloud = mix(broad, fine, 0.32);
    float drift = 28.0 * (cloud - 0.5);
    float fill = 1.0 - smoothstep(front - 68.0, front + 28.0, along + drift);
    float crest = 1.0 - smoothstep(0.0, 115.0, abs(along - front + 32.0 + drift));
    float thickness = mix(5.0, 20.0, cloud);
    float feather = exp(-pow(distanceToRail / thickness, 2.0));
    float grain = hash(floor(pixel)) - 0.5;
    float density = 0.17 + cloud * 0.58 + crest * 0.21 + grain * 0.06;
    float ceiling = 1.0 - smoothstep(waveHeight - 25.0, waveHeight, p.y);
    float alpha = clamp(fill * feather * density * ceiling * qt_Opacity, 0.0, 1.0);
    vec3 color = mix(tint.rgb, vec3(0.85, 1.0, 0.92), crest * cloud * 0.75);
    fragColor = vec4(color * alpha, alpha);
}
