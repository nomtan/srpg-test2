shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://scripts/world_jrpg/open_field_common.gdshaderinc"
#include "res://scripts/world_jrpg/open_field_rock_face.gdshaderinc"
// Vertex COLOR carries material weights: r = dirt path, g = shore sand, b = cobbled plaza,
// a = crop field.
// Biome tint and wetness come from biome_map; grass, slope dirt/rock (by slope/altitude),
// snow and lake/river/sea beds are resolved per pixel. UV.x is the water depth over the
// vertex (negative above water).
uniform float wetness = 0.0;
uniform float snow_cover = 0.0;
// Aerial perspective color for distant terrain (set per time of day / weather).
uniform vec3 haze_color = vec3(0.60, 0.73, 0.88);
varying vec3 world_position;
varying vec3 world_normal;
varying float water_depth;
varying float rocky;

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
    water_depth = UV.x;
}

void fragment() {
    vec2 p = world_position.xz;
    vec3 n = normalize(world_normal);
    float fine = of_noise(p * 1.7);
    vec4 biome = of_biome(p);
    vec3 color = of_meadow(p, biome.rgb);
    vec2 q = p + vec2(of_noise(p * 0.017), of_noise(p * 0.017 + 9.0)) * 40.0;
    vec3 dirt = mix(vec3(0.80, 0.71, 0.56), vec3(0.67, 0.58, 0.45), of_noise(p * 0.6)) * (0.92 + fine * 0.14);
    vec2 surface = of_biome_surface(p);
    // Rocky biomes expose stone outcrops through the turf.
    float outcrop_noise = of_noise(q * 0.09 + 23.0) * 0.65 + of_noise(p * 0.5 - 8.0) * 0.35;
    float outcrop = smoothstep(0.8 - surface.r * 0.32, 0.88 - surface.r * 0.32, outcrop_noise) * step(0.01, surface.r);
    vec3 stone = mix(vec3(0.55, 0.57, 0.60), vec3(0.72, 0.73, 0.74), of_noise(p * 0.7 + 3.0)) * (0.88 + fine * 0.18);
    color = mix(color, stone, outcrop * 0.7);
    color = mix(color, dirt, smoothstep(0.15, 0.85, COLOR.r));
    // Shore sand, with pebbles where the lakeshore biome is wet.
    float pebble = smoothstep(0.80, 0.84, of_noise(p * 5.0) * 0.75 + fine * 0.25) * max(biome.a, step(0.0, water_depth) * 0.5);
    vec3 sand = mix(vec3(0.87, 0.81, 0.63), vec3(0.62, 0.62, 0.60), pebble) * (0.94 + fine * 0.1);
    // Sand thins out into the turf.
    float beach = smoothstep(0.30, 0.62, COLOR.g + (of_noise(p * 0.9 + 5.0) - 0.5) * 0.35 + (fine - 0.5) * 0.18);
    color = mix(color, sand, beach);
    vec2 cell = p * 1.3 + vec2(0.0, floor(p.x * 1.3) * 0.5);
    vec2 edge = abs(fract(cell) - 0.5);
    float grout = smoothstep(0.42, 0.48, max(edge.x, edge.y));
    vec3 cobble = mix(vec3(0.76, 0.73, 0.66), vec3(0.62, 0.60, 0.56), of_hash(floor(cell)));
    color = mix(color, mix(cobble, vec3(0.45, 0.47, 0.40), grout), COLOR.b);
    // Crop fields: furrowed soil under rows of green or ripening crops.
    float rows = smoothstep(0.05, 0.45, sin(p.x * 3.2) * 0.5 + 0.5);
    vec3 crop = mix(vec3(0.50, 0.66, 0.28), vec3(0.80, 0.74, 0.40), smoothstep(0.35, 0.65, of_noise(p * 0.03)));
    vec3 farm = mix(mix(crop, vec3(0.56, 0.46, 0.33), 0.55), crop, rows) * (0.93 + fine * 0.12);
    color = mix(color, farm, COLOR.a);
    // Slope material: grass on the flat, worn earth and scree on medium slopes, bare rock
    // on steep faces. Noise breaks the bands up so they never follow contour lines.
    float breakup = (of_noise(p * 0.35 + world_position.y * 0.1) - 0.5) * 0.12;
    vec3 facet = n;
    vec3 rock = vec3(0.5);
    // Only slopes and high ground can show rock; the flats skip its texture lookups.
    if (n.y < 0.97 || world_position.y > 74.0) rock = rf_rock(world_position, n, length(VERTEX), facet);
    float open_ground = (1.0 - COLOR.g) * (1.0 - COLOR.b) * (1.0 - COLOR.a);
    float medium = (1.0 - smoothstep(0.80, 0.94, n.y + breakup)) * open_ground;
    // Worn earth shows through the turf in patches, stones among them.
    vec3 scree = mix(dirt * 0.92, rock, smoothstep(0.50, 0.72, of_noise(p * 0.8 + 7.0)));
    float worn = of_noise(p * 0.33 + 31.0) * 0.6 + of_noise(p * 1.3 + 3.0) * 0.4;
    color = mix(color, scree, smoothstep(-0.10, 0.16, medium * 0.75 - worn) * 0.8);
    // Turf breaks up over the edge of the rock and holds on to its ledges.
    float ragged = breakup + (of_noise(p * 1.9 + world_position.y * 0.6) - 0.5) * 0.10;
    float steep = (1.0 - smoothstep(0.62, 0.76, n.y + ragged + (facet.y - n.y) * 0.30)) * (1.0 - COLOR.g * smoothstep(0.35, 0.6, n.y));
    float alpine = smoothstep(88.0, 112.0, world_position.y + (of_noise(p * 0.05) - 0.5) * 20.0);
    float bare = max(steep, alpine * (1.0 - smoothstep(0.9, 0.98, n.y) * 0.4));
    color = mix(color, rock, bare);
    float snow = smoothstep(150.0, 172.0, world_position.y + (of_noise(p * 0.07) - 0.5) * 30.0) * smoothstep(0.4, 0.7, n.y);
    // Snow lies on the faces turned up.
    float lie = facet.y + (of_noise(p * 0.11) - 0.5) * 0.35;
    snow = max(snow * smoothstep(0.35, 0.55, lie), smoothstep(120.0, 170.0, world_position.y) * smoothstep(0.60, 0.76, lie));
    // Snow weather blankets the ground fully (no meadow green left under the snowed grass);
    // only steep faces stay bare rock.
    snow = max(snow, clamp(snow_cover * 1.25, 0.0, 1.0) * smoothstep(0.35, 0.75, n.y));
    color = mix(color, vec3(0.93, 0.95, 0.98), snow);
    // Sand and stone darken where the waves have just been, and turn sea green below.
    float soaked = smoothstep(-0.16, -0.04, water_depth + (fine - 0.5) * 0.06);
    color *= mix(vec3(1.0), vec3(0.80, 0.80, 0.82), soaked);
    color = mix(color, vec3(0.30, 0.50, 0.50), smoothstep(0.0, 6.0, water_depth) * 0.85);
    // Biome wetness: wetland and lakeshore ground is darker, cooler and glossier.
    float damp = biome.a * (1.0 - snow);
    color *= mix(vec3(1.0), vec3(0.82, 0.88, 0.90), damp);
    color *= 1.0 - wetness * 0.2;
    if (biome_debug > 0.5) {
        // Flat biome colors with a faint biome_cell m battle-cell grid near the camera.
        vec2 g = abs(fract(p / biome_cell) - 0.5);
        float line = smoothstep(0.46, 0.49, max(g.x, g.y)) * (1.0 - smoothstep(20.0, 60.0, length(VERTEX)));
        vec3 flat_color = (p.x < 0.0 || p.y < 0.0 || p.x > biome_extent || p.y > biome_extent) ? vec3(0.3) : of_biome_debug(p);
        color = mix(flat_color * (0.7 + 0.3 * n.y), vec3(0.05), line * 0.5);
    }
    vec3 grid_glow = vec3(0.0);
    of_grid_overlay(p, fwidth(p), color, grid_glow);
    // Distant ridges cool and lift toward the haze so the ranges layer into depth.
    float aerial = smoothstep(140.0, 900.0, length(VERTEX)) * (1.0 - biome_debug);
    color = mix(color, haze_color, aerial * 0.55);
    ALBEDO = of_to_linear(color);
    EMISSION = of_to_linear(haze_color) * aerial * 0.18 + of_to_linear(grid_glow);
    ROUGHNESS = mix(0.95, 0.45, max(wetness, damp * 0.6));
    SPECULAR = 0.25;
    rocky = bare;
    NORMAL = normalize((VIEW_MATRIX * vec4(normalize(mix(n, facet, max(bare, medium * 0.4) * (1.0 - snow * 0.7))), 0.0)).xyz);
}

// The engine's own shading (Burley diffuse, GGX gloss on wet ground) for the soil and turf,
// rf_light on bare rock.
void light() {
    float ndl = dot(NORMAL, LIGHT);
    float lit = clamp(ndl, 0.0, 1.0);
    float ndv = max(dot(NORMAL, VIEW), 0.0001);
    vec3 h = normalize(VIEW + LIGHT);
    float ldh = clamp(dot(LIGHT, h), 0.0, 1.0);
    float grazing = 2.0 * ldh * ldh * ROUGHNESS - 0.5;
    float burley = (1.0 + grazing * pow(1.0 - ndv, 5.0)) * (1.0 + grazing * pow(1.0 - lit, 5.0)) * lit / PI;
    vec3 plain = LIGHT_COLOR * ATTENUATION * burley;
    DIFFUSE_LIGHT += LIGHT_IS_DIRECTIONAL ? mix(plain, rf_light(LIGHT_COLOR, ndl, ATTENUATION), rocky) : plain;
    if (ROUGHNESS < 0.9 && lit > 0.0) {
        float a = ROUGHNESS * ROUGHNESS;
        float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
        float q = ndh * ndh * (a * a - 1.0) + 1.0;
        float gloss = a * a / (PI * q * q) * 0.5 / mix(2.0 * lit * ndv, lit + ndv, a);
        SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * gloss * (0.02 + 0.98 * pow(1.0 - ldh, 5.0)) * lit;
    }
}
