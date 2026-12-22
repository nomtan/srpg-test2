shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "res://scripts/world_jrpg/open_field_common.gdshaderinc"
#include "res://scripts/world_jrpg/open_field_rock_face.gdshaderinc"
// Boulders, cliff slabs and ruin masonry: scanned stone with moss on upward faces.
// COLOR.r is baked ambient occlusion (missing vertex colors default to white).
uniform vec4 stone : source_color = vec4(0.55, 0.58, 0.63, 1.0);
uniform float moss = 0.7;
// 1 = natural rock with the cliffs' fractures, 0 = dressed stone with only its grain.
uniform float craggy = 0.0;
uniform float wetness = 0.0;
uniform float snow_cover = 0.0;
varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize(inverse(transpose(mat3(MODEL_MATRIX))) * NORMAL);
}

void fragment() {
    vec3 n = normalize(world_normal);
    if (!FRONT_FACING) n = -n;
    vec3 wp = world_position;
    float away = length(VERTEX);
    vec3 bumped = n;
    vec3 surface;
    if (craggy > 0.5) surface = rf_rock(wp, n, away, bumped) / 0.52;
    else surface = rf_grain(wp, n, away, bumped);
    vec3 color = stone.rgb * of_to_linear(surface) * (0.86 + of_noise(wp.xz * 0.9 + wp.y * 0.7) * 0.24) * mix(0.6, 1.0, COLOR.r);
    float lie = mix(n.y, bumped.y, 0.5) + (of_noise(wp.xz * 3.1) - 0.5) * 0.25;
    float top = smoothstep(0.55, 0.85, lie) * moss * smoothstep(0.3, 0.6, of_noise(wp.xz * 0.5 + 3.0) + 0.25);
    color = mix(color, of_to_linear(of_season_grass(of_grass_tinted(wp.xz, of_biome(wp.xz).rgb), wp.xz)) * 0.8 * (0.7 + surface.g * 0.3), top * 0.85);
    color = mix(color, vec3(0.82, 0.88, 0.93), snow_cover * smoothstep(0.5, 0.9, lie));
    color *= 1.0 - wetness * 0.25;
    ALBEDO = color;
    ROUGHNESS = mix(0.9, 0.4, wetness);
    SPECULAR = 0.3;
    NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);
}
