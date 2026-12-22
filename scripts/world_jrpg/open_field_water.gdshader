shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;
#include "res://scripts/world_jrpg/open_field_common.gdshaderinc"
#include "res://scripts/world_jrpg/open_field_water_surface.gdshaderinc"
// Still water, the lake and the sea: clear over the shallows and deepening by true absorption,
// wind waves of several sizes, mirrored sky and shores and, on the sea, surf rolling in.
// COLOR.r is the water depth / 8 baked from the height field, COLOR.g hands the surface over
// to a river ribbon flowing in over it, COLOR.b weighs the swell (0 where grids of different
// steps meet). UV.x is the distance (m) to the shore.
// Pattern scale: 1 for the lake, larger for the sea's swell.
uniform float wave_size = 1.0;
uniform float wave_height = 0.16;
// 1 rolls surf in toward the shore and swells the surface (the sea).
uniform float surf = 0.0;
varying vec3 world_position;
varying float depth;
varying float handover;
varying float shore;
varying float open_sea;

// The tide line slides up and down the sand, out of step along the shore.
float swash(vec2 p) {
    return sin(TIME * mix(0.55, 0.8, surf) + of_noise(p * 0.035) * 9.0) * mix(0.022, 0.075, surf);
}

// Rolling swell: y = height, xz = slope.
vec3 swell(vec2 p) {
    float t = TIME;
    vec2 a = vec2(-0.21, -0.10);
    vec2 b = vec2(-0.09, -0.27);
    vec2 c = vec2(-0.38, 0.13);
    vec3 wave = vec3(dot(p, a) - t * 0.95, dot(p, b) - t * 1.10 + 1.7, dot(p, c) - t * 1.45 + 4.0);
    vec3 height = vec3(0.17, 0.12, 0.06);
    vec3 s = cos(wave) * height;
    vec2 slope = a * s.x + b * s.y + c * s.z;
    return vec3(slope.x, dot(sin(wave), height), slope.y);
}

void vertex() {
    vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    depth = COLOR.r * 8.0;
    handover = COLOR.g;
    shore = UV.x;
    open_sea = smoothstep(4.0, 22.0, shore) * COLOR.b * surf * (1.0 - handover);
    float lift = swash(wp.xz) * (1.0 - smoothstep(3.0, 12.0, shore)) * (1.0 - handover) + swell(wp.xz).y * open_sea;
    VERTEX.y += lift;
    wp.y += lift;
    world_position = wp;
}

void fragment() {
    vec2 p = world_position.xz;
    float t = TIME;
    float away = length(VERTEX);
    vec3 eye = CAMERA_POSITION_WORLD;
    vec3 v = normalize(eye - world_position);

    // Waves: gusts roughen some stretches and leave others calm; the shallows lie quieter.
    float gust = texture(foam_tex, p / (210.0 * wave_size) + t * 0.0016).g;
    float power = wave_height * mix(0.55, 1.35, gust) * mix(0.45, 1.0, smoothstep(0.1, 1.6, depth));
    vec2 slope = ws_wave(p, 31.0 * wave_size, vec2(1.1, 0.7)) * 0.9;
    slope += ws_wave(p.yx, 13.0 * wave_size, vec2(-0.5, 0.9)).yx * 0.8;
    slope += ws_wave(p, 4.7 * wave_size, vec2(0.55, -0.25)) * 0.55 * (1.0 - smoothstep(40.0, 120.0, away));
    slope *= power;
    slope += swell(p).xz * open_sea;
    vec3 rings = ws_ripples(p);
    slope += rings.xy * 1.7;
    vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));

    float path;
    float column;
    vec3 bed = ws_through(world_position, eye, slope, SCREEN_UV, VIEW_MATRIX, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, path, column);
    vec3 clear = exp(-absorption * path);

    // --- Foam ---
    float foam = clamp(rings.z, 0.0, 1.0);
    foam = ws_foam(p / 2.2, foam * 0.62);
    // A thin broken line where the water laps at the land.
    float lap = (1.0 - smoothstep(0.02, mix(0.10, 0.22, surf), column)) * (1.0 - smoothstep(0.3, 0.9, depth));
    foam = max(foam, ws_foam(p / 3.4 + t * 0.012, lap * mix(0.38, 0.70, surf)));
    float crest_shade = 0.0;
    if (surf > 0.0) {
        // Surf: crests stand up near the beach, break into froth and leave lace behind them.
        vec2 bend = texture(foam_tex, p / 95.0 + t * 0.0012).gg - 0.5;
        float wander = bend.x * 10.0 + (texture(waves_tex, p / 23.0).b - 0.5) * 2.2;
        float phase = (shore + wander) / 9.0 + t * 0.15;
        float crest = fract(phase);
        float set_id = floor(phase);
        float near_shore = 1.0 - smoothstep(5.0, 22.0, shore);
        float stretch = textureLod(foam_tex, p / 120.0 + vec2(set_id * 0.37, set_id * 0.61), 2.0).g;
        float strength = near_shore * smoothstep(0.30, 0.62, stretch + near_shore * 0.25) * smoothstep(0.05, 0.4, column);
        float face = smoothstep(0.0, 0.03, crest) * (1.0 - smoothstep(0.03, 0.22, crest));
        float trail = smoothstep(0.02, 0.08, crest) * (1.0 - smoothstep(0.08, 0.80, crest));
        foam = max(foam, ws_foam(p / 4.6 + bend * 0.2, strength * max(face * 0.95, trail * 0.58)));
        crest_shade = strength * smoothstep(0.80, 1.0, crest);
        // Whitecaps where gusts catch the open sea.
        float caps = smoothstep(0.62, 0.90, texture(waves_tex, p / 47.0 - t * vec2(0.022, 0.012)).b) * smoothstep(0.50, 0.75, gust);
        foam = max(foam, ws_foam(p / 7.0, caps * 0.50 * smoothstep(2.0, 5.0, depth)) * 0.8);
    }
    foam *= 1.0 - handover;

    float fresnel = ws_fresnel(dot(n, v)) * (1.0 - foam);
    // Far waves are finer than a pixel: they show less of the horizon than flat water would.
    fresnel *= mix(1.0, 0.62, smoothstep(30.0, 300.0, away));
    vec3 mirror = vec3(0.0);
    if (fresnel > 0.025) {
        // Mirrored shapes smear less than the full wave slope would throw them.
        vec2 lean = slope * 0.55 * min(1.0, 0.22 / max(length(slope) * 0.55, 1e-4));
        vec3 calm = normalize(vec3(-lean.x, 1.0, -lean.y));
        mirror = ws_mirror(world_position, reflect(-v, calm), FRAGCOORD.xy, VIEW_MATRIX, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
    }
    // Light through the thin water of a rising crest.
    vec3 body = scatter * (1.0 - clear) * (1.0 + crest_shade * 0.9 + clamp(slope.x + slope.y, -0.2, 0.3) * 0.9);
    ALBEDO = mix(body, of_to_linear(foam_color), foam);
    // Sky light scattered back out of the water keeps it clear in the shade too.
    vec3 glow = scatter * (1.0 - clear) * sky_color * 0.42;
    EMISSION = mix(glow + bed * clear, mirror, fresnel) * (1.0 - foam);
    // The river's ribbon melts away on top of this surface, which only ends under its middle.
    ALPHA = smoothstep(0.0, 0.05, column) * (1.0 - smoothstep(0.92, 1.0, handover));
    ROUGHNESS = mix(0.10, 0.22, smoothstep(20.0, 250.0, away)) + foam * 0.6;
    SPECULAR = 0.0;
    NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}

void light() {
    float ndl = dot(NORMAL, LIGHT);
    DIFFUSE_LIGHT += LIGHT_IS_DIRECTIONAL ? ws_light(LIGHT_COLOR, ndl, ATTENUATION) : LIGHT_COLOR * ATTENUATION * clamp(ndl, 0.0, 1.0) / PI;
    if (LIGHT_IS_DIRECTIONAL && ROUGHNESS < 0.5) SPECULAR_LIGHT += ws_glitter(LIGHT_COLOR, NORMAL, LIGHT, VIEW, ROUGHNESS, ATTENUATION);
}
