shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://scripts/world_jrpg/open_field_common.gdshaderinc"
#include "res://scripts/world_jrpg/open_field_rock_face.gdshaderinc"
// Crags along the mesa cliffs and beside the waterfalls (Props.mesh("crag")): the terrain's
// rock, with moss and turf where soil gathers. COLOR.r is baked ambient occlusion.
uniform float moss = 1.0;
uniform float wetness = 0.0;
uniform float snow_cover = 0.0;
varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    // MODEL_NORMAL_MATRIX leaves out an instance's uneven scale, which these stretched blocks have.
    world_normal = normalize(inverse(transpose(mat3(MODEL_MATRIX))) * NORMAL);
}

void fragment() {
    vec3 n = normalize(world_normal);
    vec2 p = world_position.xz;
    vec3 bumped;
    vec3 color = rf_rock(world_position, n, length(VERTEX), bumped);
    color *= mix(0.62, 1.0, COLOR.r);
    float ragged = (of_noise(p * 1.3 + world_position.y) - 0.5) * 0.30 + (of_noise(p * 5.0) - 0.5) * 0.14;
    // Moss creeps over ledges first, turf only takes the flats.
    vec3 green = of_season_grass(of_grass_tinted(p, of_biome(p).rgb), p);
    float lie = bumped.y * 0.55 + n.y * 0.45 + ragged;
    float creep = smoothstep(0.42, 0.72, lie) * moss;
    color = mix(color, mix(color * green * 1.6, green * 0.72, 0.5), creep * 0.45);
    float turf = smoothstep(0.74, 0.90, lie) * moss;
    color = mix(color, green * (0.80 + of_noise(p * 6.0) * 0.25), turf);
    color = mix(color, vec3(0.93, 0.95, 0.98), clamp(snow_cover * 1.25, 0.0, 1.0) * smoothstep(0.45, 0.65, lie));
    color *= 1.0 - wetness * 0.25;
    ALBEDO = of_to_linear(color);
    ROUGHNESS = mix(0.92, 0.45, wetness);
    SPECULAR = 0.3;
    NORMAL = normalize((VIEW_MATRIX * vec4(normalize(mix(bumped, n, turf * 0.7)), 0.0)).xyz);
}

void light() {
    float ndl = dot(NORMAL, LIGHT);
    DIFFUSE_LIGHT += LIGHT_IS_DIRECTIONAL ? rf_light(LIGHT_COLOR, ndl, ATTENUATION) : LIGHT_COLOR * clamp(ndl, 0.0, 1.0) * ATTENUATION / PI;
}
