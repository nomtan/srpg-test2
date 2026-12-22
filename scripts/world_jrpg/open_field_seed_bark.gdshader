shader_type spatial;
render_mode specular_disabled;
#include "res://scripts/world_jrpg/open_field_common.gdshaderinc"
// Trunks and branches of the seed-driven trees (tools/vegetation/build_seed_trees.py).
// Every tree grows its own bark, picked by where it stands: one of four scanned barks (pine
// plates, willow ridges, smooth cherry, cracked elm), its own tone, coarseness and twist of the
// grain, with moss and lichen climbing some of the trunks.
// Vertex COLOR: rgb = painted sRGB bark brown (dull brown foot -> deep umber limbs).
// UV: u around the branch, v along it.
uniform sampler2D bark_a : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D bark_b : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D bark_c : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D bark_d : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D bark_a_normal : filter_linear_mipmap_anisotropic, repeat_enable, hint_normal;
uniform sampler2D bark_b_normal : filter_linear_mipmap_anisotropic, repeat_enable, hint_normal;
uniform sampler2D bark_c_normal : filter_linear_mipmap_anisotropic, repeat_enable, hint_normal;
uniform sampler2D bark_d_normal : filter_linear_mipmap_anisotropic, repeat_enable, hint_normal;
uniform float relief = 1.0;
uniform float wrap_low = -0.35;
uniform float wrap_high = 0.9;
uniform float shade_level = 0.55;
uniform vec3 shade_tint : source_color = vec3(0.8, 0.86, 1.0);
uniform float shadow_strength = 0.8;
uniform float fill = 0.08;
uniform float wetness = 0.0;
// 0 = summer, 0.8 = snow weather (open_field_world sets it): snow settles on upward faces.
uniform float snow_cover = 0.0;
varying vec3 world_normal;
varying vec3 world_position;
varying float above_root;
varying flat vec4 tree;

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
    above_root = world_position.y - MODEL_MATRIX[3].y;
    vec2 root = floor(MODEL_MATRIX[3].xz * 8.0);
    tree = vec4(of_hash(root), of_hash(root + 17.3), of_hash(root + 41.9), of_hash(root + 73.1));
}

void fragment() {
    // Whole repeats around the trunk keep the seam closed; the twist does too.
    vec2 uv = vec2(UV.x, UV.y * mix(0.65, 1.15, tree.y));
    uv.x += uv.y * (tree.z - 0.5) * 0.5 + tree.w;
    vec2 gx = dFdx(uv);
    vec2 gy = dFdy(uv);
    vec3 color;
    vec3 bump;
    if (tree.x < 0.28) {
        color = textureGrad(bark_a, uv, gx, gy).rgb;
        bump = textureGrad(bark_a_normal, uv, gx, gy).xyz;
    } else if (tree.x < 0.56) {
        color = textureGrad(bark_b, uv, gx, gy).rgb;
        bump = textureGrad(bark_b_normal, uv, gx, gy).xyz;
    } else if (tree.x < 0.76) {
        color = textureGrad(bark_c, uv, gx, gy).rgb;
        bump = textureGrad(bark_c_normal, uv, gx, gy).xyz;
    } else {
        color = textureGrad(bark_d, uv, gx, gy).rgb;
        bump = textureGrad(bark_d_normal, uv, gx, gy).xyz;
    }
    // The painted brown still darkens the limbs toward the crown.
    color *= mix(vec3(1.0), clamp(COLOR.rgb / 0.42, 0.0, 1.2), 0.22);
    // Each tree's own tone: grey, reddish or pale.
    color *= mix(vec3(0.94, 1.00, 1.04), vec3(1.12, 1.0, 0.86), tree.w) * mix(0.92, 1.32, tree.z);
    // More depth between the ridges, so the grain reads from a few meters away.
    color = max(color + (dot(color, vec3(0.333)) - 0.42) * 0.22, vec3(0.03));
    // Moss gathers low on the trunk and on its shaded side; lichen dots the rest.
    float patchy = of_noise(vec2(world_position.x + world_position.z, world_position.y) * 2.3) * 0.6 + of_noise(world_position.xy * 7.0 + world_position.z) * 0.4;
    float mossy = smoothstep(0.35, 0.95, tree.y) * (1.0 - smoothstep(0.3, 2.6, above_root - patchy * 1.6)) + smoothstep(0.55, 1.0, tree.z) * 0.35 * smoothstep(0.1, 0.8, -world_normal.z);
    color = mix(color, vec3(0.30, 0.36, 0.15) * (0.6 + color.g), clamp(mossy, 0.0, 1.0) * smoothstep(0.35, 0.62, patchy) * 0.8);
    color *= mix(0.72, 1.0, smoothstep(-0.1, 0.7, above_root));
    color *= 1.0 - wetness * 0.25;
    color = mix(color, vec3(0.9, 0.93, 0.97), snow_cover * smoothstep(0.35, 0.85, world_normal.y));
    ALBEDO = of_to_linear(color);
    EMISSION = ALBEDO * fill;
    ROUGHNESS = 1.0;
    // Relief from the scan, in the frame the texture lies in (the meshes carry no tangents).
    vec3 px = dFdx(VERTEX);
    vec3 py = dFdy(VERTEX);
    vec3 a = cross(py, NORMAL);
    vec3 b = cross(NORMAL, px);
    vec3 tangent = a * gx.x + b * gy.x;
    vec3 along = a * gx.y + b * gy.y;
    float size = inversesqrt(max(max(dot(tangent, tangent), dot(along, along)), 1e-12));
    vec2 tilt = (bump.xy * 2.0 - 1.0) * relief * (1.0 - smoothstep(20.0, 60.0, length(VERTEX)));
    NORMAL = normalize(NORMAL + (tangent * tilt.x - along * tilt.y) * size);
}

void light() {
    float lit = smoothstep(wrap_low, wrap_high, dot(NORMAL, LIGHT));
    vec3 sun = LIGHT_COLOR / PI;
    if (LIGHT_IS_DIRECTIONAL) {
        lit *= mix(1.0, ATTENUATION, shadow_strength);
        DIFFUSE_LIGHT += mix(shade_level * shade_tint, vec3(1.0), lit) * sun;
    } else {
        DIFFUSE_LIGHT += lit * ATTENUATION * sun;
    }
}
