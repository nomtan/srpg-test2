shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
#include "res://scripts/world_jrpg/open_field_common.gdshaderinc"
#include "res://scripts/world_jrpg/open_field_water_surface.gdshaderinc"
// The rivers' running surface (open_field_waterworks.gd): clear water over its bed, ripples
// carried along by the current and drawn out as it speeds up toward a fall, and white water
// boiling up below one.
// UV.x is meters across the river, UV.y the distance along the flow; UV2.x the half width of
// the channel, UV2.y the distance (m) below the last fall (large away from one).
// COLOR.r = depth / 8, g = approach to a fall's lip, b = fade at the spring and where the
// river meets still water.
// Flow speed in meters per second.
uniform float flow_speed = 1.7;
varying vec3 world_position;
varying vec4 data;
varying vec2 bank;

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    data = COLOR;
    bank = UV2;
}

void fragment() {
    vec3 eye = CAMERA_POSITION_WORLD;
    // Never seen from below, where it reaches out over a fall's lip.
    if (eye.y < world_position.y) discard;
    float t = TIME;
    vec2 p = world_position.xz;
    float depth = data.r * 8.0;
    float below = bank.y;
    float lip = data.g;
    float away = length(VERTEX);
    float side = abs(UV.x) / max(bank.x, 0.1);
    vec3 v = normalize(eye - world_position);

    // World directions of the river's own axes, from how UV lies on the ground.
    vec4 g = vec4(dFdx(p), dFdy(p));
    vec2 u = vec2(dFdx(UV.x), dFdy(UV.x));
    vec2 across = normalize(vec2(g.w * u.x - g.y * u.y, -g.z * u.x + g.x * u.y) * sign(g.x * g.w - g.y * g.z) + 1e-7);
    vec2 w = vec2(dFdx(UV.y), dFdy(UV.y));
    vec2 along = normalize(vec2(g.w * w.x - g.y * w.y, -g.z * w.x + g.x * w.y) * sign(g.x * g.w - g.y * g.z) + 1e-7);

    // The current: two phases cross-fade, so the faster middle never shears the pattern apart.
    float slow = 1.0 - 0.45 * side * side;
    float cycle = t * 0.25;
    float f0 = fract(cycle);
    float f1 = fract(cycle + 0.5);
    float blend = abs(f0 - 0.5) * 2.0;
    float run = flow_speed * 4.0 * (1.0 + lip * 0.6);
    vec2 qa = vec2(UV.x, UV.y - run * f0 * slow + floor(cycle) * 3.7);
    vec2 qb = vec2(UV.x + 3.3, UV.y - run * f1 * slow + floor(cycle + 0.5) * 3.7);
    float rush = max(smoothstep(0.35, 1.0, lip), 1.0 - smoothstep(1.0, 9.0, below));
    // Ripples: broad boils and a fine chop, combed out lengthwise.
    vec2 broad = vec2(1.0 / 9.0, 1.0 / 15.0);
    vec2 chop = vec2(1.0 / 2.9, 1.0 / 5.2);
    vec2 s = mix(texture(waves_tex, qa * broad).rg, texture(waves_tex, qb * broad).rg, blend) * 2.0 - 1.0;
    s += (mix(texture(waves_tex, qa * chop).rg, texture(waves_tex, qb * chop).rg, blend) * 2.0 - 1.0) * 0.7 * (1.0 - smoothstep(30.0, 90.0, away));
    s *= mix(0.13, 0.34, rush) * mix(0.5, 1.0, smoothstep(0.05, 0.6, depth));
    vec2 slope = across * s.x + along * s.y;
    vec3 rings = ws_ripples(p);
    slope += rings.xy * 1.7;
    vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));

    float path;
    float column;
    vec3 bed = ws_through(world_position, eye, slope, SCREEN_UV, VIEW_MATRIX, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, path, column);
    // Over the lip the ground is gone: judge the water by the channel, not by the drop behind it.
    path = min(path, (depth + 0.4) * 3.0 + (1.0 - smoothstep(0.2, 0.7, lip)) * 100.0);
    vec3 clear = exp(-absorption * path);

    // --- Foam, riding on the current ---
    vec2 fa = qa / vec2(3.0, 5.0);
    vec2 fb = qb / vec2(3.0, 5.0);
    float edge = (1.0 - smoothstep(0.02, 0.22, column)) * 0.42;
    float seam = smoothstep(0.55, 0.85, texture(foam_tex, vec2(UV.x / 26.0, (UV.y - t * flow_speed) / 60.0)).g);
    float amount = max(edge, seam * 0.24 * smoothstep(0.3, 0.8, depth));
    amount = max(amount, smoothstep(0.55, 1.0, lip) * 0.30);
    // Below a fall: a solid boil that tears into lace and rides away.
    float boil = 1.0 - smoothstep(-0.5, 7.5, below + (texture(foam_tex, p / 9.0 + t * 0.03).g - 0.5) * 4.0);
    amount = max(amount, boil * 0.98);
    float foam = mix(ws_foam(fa, amount), ws_foam(fb, amount), blend);
    foam = max(foam, ws_foam(p / 2.2, clamp(rings.z, 0.0, 1.0) * 0.62));

    float fresnel = ws_fresnel(dot(n, v)) * (1.0 - foam) * mix(1.0, 0.65, smoothstep(30.0, 250.0, away));
    vec3 mirror = vec3(0.0);
    if (fresnel > 0.025) {
        vec2 lean = slope * 0.6 * min(1.0, 0.22 / max(length(slope) * 0.6, 1e-4));
        vec3 calm = normalize(vec3(-lean.x, 1.0, -lean.y));
        mirror = ws_mirror(world_position, reflect(-v, calm), FRAGCOORD.xy, VIEW_MATRIX, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
    }
    // Air beaten into the water below a fall makes it milky.
    vec3 body = scatter * (1.0 - clear) + vec3(0.16, 0.24, 0.25) * boil * 0.5;
    ALBEDO = mix(body, of_to_linear(foam_color), foam);
    // Sky light scattered back out of the water keeps it clear in the shade too.
    vec3 glow = scatter * (1.0 - clear) * sky_color * 0.42;
    EMISSION = mix(glow + bed * clear * (1.0 - boil * 0.4), mirror, fresnel) * (1.0 - foam);
    // The ribbon melts away where it runs out into open water, and ends at the channel's
    // sides where it hangs over a lip.
    float melting = 1.0 - smoothstep(0.75, 1.0, data.b);
    float rim = 1.0 - smoothstep(mix(bank.x + 0.6, bank.x * 0.25, melting), bank.x + 1.5, abs(UV.x));
    float hanging = smoothstep(0.5, 0.8, lip) * smoothstep(0.5, 1.2, column - depth);
    rim *= 1.0 - hanging * smoothstep(bank.x - 0.5, bank.x + 0.1, abs(UV.x));
    ALPHA = smoothstep(0.0, 0.05, column) * smoothstep(0.0, 1.0, data.b) * rim;
    // The surface hides the falls and spray that are drawn after it and lie below it.
    if (ALPHA < 0.02) discard;
    ROUGHNESS = 0.14 + foam * 0.6;
    SPECULAR = 0.0;
    NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}

void light() {
    float ndl = dot(NORMAL, LIGHT);
    DIFFUSE_LIGHT += LIGHT_IS_DIRECTIONAL ? ws_light(LIGHT_COLOR, ndl, ATTENUATION) : LIGHT_COLOR * ATTENUATION * clamp(ndl, 0.0, 1.0) / PI;
    if (LIGHT_IS_DIRECTIONAL && ROUGHNESS < 0.5) SPECULAR_LIGHT += ws_glitter(LIGHT_COLOR, NORMAL, LIGHT, VIEW, ROUGHNESS, ATTENUATION);
}
