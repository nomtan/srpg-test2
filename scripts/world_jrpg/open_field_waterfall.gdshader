shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
#include "res://scripts/world_jrpg/open_field_common.gdshaderinc"
#include "res://scripts/world_jrpg/open_field_water_surface.gdshaderinc"
// A waterfall sheet (open_field_waterworks.gd). It begins on the river, a few meters above the
// lip, as the very same clear water, fades in over the ribbon, bends over the edge and whitens
// with air as it speeds up. It hangs in heavy falls with thin veils between them where the wet
// rock shows through, frays at the sides and dissolves into spray at the foot.
// UV.x is meters across from the middle, UV.y the time (s) the water has been falling (negative
// before the lip), so an even scroll accelerates like real water. UV2.x = across (-1..1), UV2.y
// = how far down the drop (0..1). COLOR.r > 0.5 marks the loose strands hung in front, COLOR.g
// is the drop height / 16, COLOR.b the river's fade, COLOR.a the fade-in over the river.
uniform sampler2D flow_tex : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_black;
uniform sampler2D cells_tex : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_black;
// Thin water, water in the folds between strands, and white water in the light.
uniform vec3 veil : source_color = vec3(0.30, 0.44, 0.48);
uniform vec3 fold : source_color = vec3(0.60, 0.71, 0.75);
uniform vec3 white_water : source_color = vec3(0.90, 0.94, 0.95);
varying vec4 data;
varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
    data = COLOR;
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = NORMAL;
}

void fragment() {
    float t = TIME;
    vec3 eye = CAMERA_POSITION_WORLD;
    vec3 v = normalize(eye - world_position);
    float down = UV2.y;
    float front = step(0.5, data.r);
    float shift = front * 0.43 + data.g * 3.0;
    float fall = UV.y - t;
    // Strands waver sideways, more the farther they have dropped.
    float sway = (texture(cells_tex, vec2(UV.x / 11.0 + shift, fall * 0.16)).b - 0.5) * 0.9 * down;
    float x = UV.x + sway;
    // Where the river's weight goes over: heavy falls and thin veils, wandering slowly.
    float heavy = texture(cells_tex, vec2(UV.x / 13.0 + shift, t * 0.012)).b;
    float strand = texture(flow_tex, vec2(x / 6.0 + shift, fall * 0.30)).g;
    float fibre = texture(flow_tex, vec2(x / 4.2 + shift * 1.7, fall * 0.55)).r;
    float thread = texture(flow_tex, vec2(x / 1.9 + shift * 2.3, fall * 0.80)).r;
    // Gusts of white water that drop as one, ragged below and trailing above.
    float clump = texture(cells_tex, vec2(x / 7.0 + shift, fall * 0.42)).b;
    float froth = texture(foam_tex, vec2(x / 3.0 + shift, fall * 0.55)).r;
    float water = heavy * 0.30 + strand * 0.24 + fibre * 0.18 + thread * 0.10 + clump * 0.18;
    float relief = strand * 0.30 + fibre * 0.26 + thread * 0.14 + clump * 0.14 + froth * 0.16;

    // How much air the water has taken in: none on the river, streaks at the bend, all white
    // well before the foot. Thick strands turn first.
    float air = smoothstep(0.0, 0.34, down + (relief - 0.5) * 0.45 * smoothstep(0.0, 0.06, down));

    // Clear water: the river's own look, on the bent surface.
    vec3 n = normalize(world_normal);
    if (dot(n, v) < 0.0) n = -n;
    vec2 q = vec2(UV.x, fall);
    vec2 s = texture(waves_tex, q / vec2(9.0, 9.0)).rg * 2.0 - 1.0 + (texture(waves_tex, q / vec2(2.9, 3.4)).rg * 2.0 - 1.0) * 0.7;
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), n) + vec3(1e-5, 0.0, 0.0));
    if (n.y > 0.98) right = vec3(1.0, 0.0, 0.0);
    vec3 up = cross(n, right);
    n = normalize(n - right * (s.x * 0.26 + (fibre - 0.5) * 0.5 * down) - up * s.y * 0.14);
    float path;
    float column;
    vec3 bed = ws_through(world_position, eye, s * 0.2, SCREEN_UV, VIEW_MATRIX, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, path, column);
    // The sheet thins from the river's depth to a hand's breadth.
    float thick = mix(2.2, 0.5, smoothstep(0.0, 0.25, down));
    vec3 clear = exp(-absorption * min(path, thick));
    float fresnel = ws_fresnel(dot(n, v)) * (1.0 - air);
    vec3 mirror = vec3(0.0);
    if (fresnel > 0.025) {
        vec3 ray = reflect(-v, n);
        mirror = mix(sky_color, sky_zenith, pow(max(ray.y, 0.0), 0.45)) * smoothstep(-0.5, 0.1, ray.y);
    }

    // White water.
    vec3 white = mix(veil, fold, smoothstep(0.26, 0.46, water));
    white = mix(white, white_water, smoothstep(0.40, 0.64, relief * 0.65 + water * 0.35 + down * 0.05));
    float burst = smoothstep(0.72, 1.0, down + (clump - 0.5) * 0.30 + (strand - 0.5) * 0.15);
    white = mix(white, white_water, burst * 0.8);
    float cover = mix(0.35, 0.97, smoothstep(0.30, 0.50, water + 0.05 * (1.0 - down)));
    cover = max(cover, burst * 0.92);

    float alpha = mix(1.0, cover, air) * mix(data.a, 1.0, front);
    // The sides fray into single strands.
    float rim = abs(UV2.x) + ((strand - 0.5) * 0.30 * (0.35 + down) + (fibre - 0.5) * 0.22 * down) * smoothstep(0.0, 0.1, down);
    alpha *= 1.0 - smoothstep(mix(0.90, 0.74, down), mix(1.0, 0.94, down), rim);
    // Loose strands: only the thickest hang free in front.
    float loose = smoothstep(0.52, 0.68, relief) * smoothstep(0.10, 0.32, down) * 0.85;
    alpha = mix(alpha, loose * (1.0 - smoothstep(0.75, 0.92, rim)), front);
    air = max(air, front);
    white = mix(white, white_water, front * 0.6);
    // It lands in its own spray instead of ending in a line.
    alpha *= 1.0 - smoothstep(0.93, 1.0, down) * 0.6;

    ALBEDO = mix(scatter * (1.0 - clear), white, air);
    EMISSION = mix(bed * clear, mirror, fresnel) * (1.0 - air);
    ALPHA = alpha * clamp(data.b, 0.0, 1.0);
    ROUGHNESS = mix(0.14, 0.9, air);
    SPECULAR = 0.0;
    NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}

void light() {
    // White water passes light on: it never goes dark on its shaded side.
    float lit = mix(0.62, 1.0, clamp(dot(NORMAL, LIGHT) * 0.6 + 0.4, 0.0, 1.0)) * mix(0.45, 1.0, ATTENUATION);
    if (!LIGHT_IS_DIRECTIONAL) lit = ATTENUATION * 0.5;
    DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
    if (LIGHT_IS_DIRECTIONAL && ROUGHNESS < 0.5) SPECULAR_LIGHT += ws_glitter(LIGHT_COLOR, NORMAL, LIGHT, VIEW, ROUGHNESS, ATTENUATION);
}
