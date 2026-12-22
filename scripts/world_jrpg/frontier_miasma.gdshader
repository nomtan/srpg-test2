shader_type spatial;
render_mode cull_back, specular_disabled;
#include "res://scripts/world_jrpg/open_field_common.gdshaderinc"
// Pools of settled miasma: a dark crust drifting over a crimson glow, brightest where it
// laps the shore. COLOR.r = depth / 8, UV.x = distance to the shore (m).
varying vec3 wp;
varying float shore;

void vertex() {
    wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    shore = UV.x;
    VERTEX.y += sin(TIME * 0.6 + wp.x * 0.21 + wp.z * 0.17) * 0.05;
}

void fragment() {
    vec2 p = wp.xz;
    float t = TIME * 0.045;
    vec2 warp = vec2(of_noise(p * 0.11 + t), of_noise(p * 0.11 - t + 31.0)) * 3.2;
    float plates = of_noise(p * 0.28 + warp);
    float seam = 1.0 - smoothstep(0.0, 0.13, abs(plates - 0.5));
    float glow = seam * (0.55 + 0.45 * of_noise(p * 0.07 - t * 2.0)) + exp(-shore * 0.75) * 0.8;
    vec3 crust = mix(vec3(0.055, 0.030, 0.060), vec3(0.15, 0.07, 0.13), of_noise(p * 0.9 + warp));
    ALBEDO = of_to_linear(crust);
    EMISSION = mix(vec3(0.55, 0.015, 0.075), vec3(1.25, 0.17, 0.24), glow * glow) * glow;
    ROUGHNESS = 0.5;
}
