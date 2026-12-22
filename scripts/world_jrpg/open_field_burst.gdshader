shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// A wave breaking on a sea cliff (open_field_waterworks.gd, _burst_mesh). One mesh holds the
// whole splash and this shader throws it, so every part answers to the same wave: a sheet of
// white water climbs the rock, stretches, tears into fingers and drops back, drops fly off it,
// a haze hangs behind and foam spreads over the water at its foot.
// VERTEX is the launch point on the waterline (x along the wall), NORMAL points out to sea,
// COLOR holds four random numbers, UV2.x the part (0 sheet, 1 drop, 2 haze, 3 foam).
// UV is (random offset, 0 foot..1 crest) on the sheet, (0, 0 rock..1 sea) on the foam and the
// quad's corner on drops and haze. UV2.y is the splash's own seed.
uniform sampler2D cells_tex : repeat_enable, filter_linear_mipmap, hint_default_black;
uniform sampler2D flow_tex : repeat_enable, filter_linear_mipmap, hint_default_black;
uniform vec3 lit : source_color = vec3(1.0);
uniform vec3 dim : source_color = vec3(0.60, 0.78, 0.86);
// The light on the scene (set per time of day / weather).
uniform vec3 tint : source_color = vec3(1.0);
const float GRAVITY = 7.0;
const float HALF_WIDTH = 5.5;
varying vec2 along;
varying vec4 state;
varying flat vec2 id;

float hash(float n) { return fract(sin(n * 91.345) * 4758.5453); }

void vertex() {
    float part = UV2.x;
    float seed = UV2.y;
    float period = 4.6 + seed * 2.6;
    float clock = TIME + seed * 53.0;
    float wave = mod(floor(clock / period), 512.0);
    float pick = hash(wave + seed * 17.0);
    // The wave strikes at one spot and runs outward along the wall.
    float heart = (hash(wave * 1.7 + seed * 5.0) - 0.5) * 4.0;
    float x = VERTEX.x;
    float away = abs(x - heart);
    float t = mod(clock, period) - 0.1 - away * 0.13;
    float envelope = (1.0 - smoothstep(0.5, 5.0, away)) * (1.0 - smoothstep(HALF_WIDTH - 1.5, HALF_WIDTH, abs(x)));
    // Launch speed: broad surges with thinner fingers between them.
    float surge = textureLod(cells_tex, vec2(x / 14.0 + pick * 7.0, seed), 2.0).b;
    float finger = textureLod(flow_tex, vec2(x / 16.0 + pick * 3.0, seed), 3.0).r;
    float speed = mix(5.4, 9.2, pick) * (0.25 + 0.75 * envelope) * (0.62 + 0.38 * surge + 0.25 * (finger - 0.5));
    float flight = 2.0 * speed / GRAVITY;
    float s = max(t, 0.0);
    vec3 p = VERTEX;
    along = vec2(x, UV.y);
    id = vec2(part, pick);
    if (part < 0.5) {
        // The foot leaves slower than the crest, so the sheet stretches as it climbs.
        float throw = mix(0.12, 1.0, UV.y);
        float climb = speed * throw * s - 0.5 * GRAVITY * s * s;
        p.y += max(climb, -0.3);
        // What has landed stays where it fell.
        p += NORMAL * (0.15 + (0.35 + 0.75 * COLOR.r) * throw * min(s, flight * throw));
        state = vec4(s / flight, step(0.0, t) * smoothstep(0.02, 0.25, envelope), UV.x, climb);
        POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(p, 1.0);
    } else if (part < 1.5) {
        // Drops tear off the sheet a little after it leaves, and are drawn out by their speed.
        float start = COLOR.a * 0.35;
        float age = max(t - start, 0.0);
        vec3 v = vec3((COLOR.r - 0.5) * 2.6, speed * mix(0.55, 1.22, COLOR.g), 0.0) + NORMAL * mix(0.3, 2.4, COLOR.b);
        p += v * age + vec3(0.0, -0.5 * GRAVITY * age * age, 0.0);
        v.y -= GRAVITY * age;
        vec3 center = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz;
        vec3 heading = (MODELVIEW_MATRIX * vec4(v, 0.0)).xyz;
        vec2 dir = normalize(heading.xy + vec2(0.0, 0.0001));
        float size = mix(0.018, 0.055, COLOR.a * COLOR.g) * step(0.001, age) * step(-0.1, p.y - VERTEX.y) * smoothstep(0.05, 0.3, envelope);
        vec2 corner = (UV * 2.0 - 1.0) * size * vec2(1.0, 1.0 + length(heading.xy) * 0.35);
        center.xy += dir * corner.y + vec2(-dir.y, dir.x) * corner.x;
        state = vec4(0.0, 1.0, 0.0, 0.0);
        POSITION = PROJECTION_MATRIX * vec4(center, 1.0);
    } else if (part < 2.5) {
        // Haze: slowed by the air, it hangs where the crest was and drifts out.
        float rise = speed * 0.30 * (1.0 - exp(-s * 2.2));
        p += vec3((COLOR.r - 0.5) * s * 0.5, rise * mix(0.4, 1.3, COLOR.g), 0.0) + NORMAL * (0.5 + s * 0.35);
        vec3 center = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz;
        center.xy += (UV * 2.0 - 1.0) * mix(0.9, 1.5, COLOR.b) * (0.5 + 0.6 * (1.0 - exp(-s * 1.8)));
        state = vec4(s / 2.6, step(0.0, t) * envelope * smoothstep(0.0, 0.25, s) * (1.0 - smoothstep(0.7, 2.6, s)), COLOR.a, 0.0);
        POSITION = PROJECTION_MATRIX * vec4(center, 1.0);
    } else {
        // Foam pushed out over the water, just above it.
        p += NORMAL * UV.y * 2.8 * (0.35 + 0.65 * (1.0 - exp(-s * 1.4)));
        p.y += 0.10;
        state = vec4(s / 3.6, step(0.0, t) * smoothstep(0.0, 0.4, envelope), 0.0, 0.0);
        POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(p, 1.0);
    }
}

void fragment() {
    float part = id.x;
    float age = state.x;
    float shade = 0.0;
    float alpha = 0.0;
    if (part < 0.5) {
        // The pattern rides on the water, so it stretches and falls with the sheet.
        vec2 q = vec2(along.x + state.z, along.y);
        float strand = texture(flow_tex, vec2(q.x / 5.0 + id.y * 3.0, q.y * 0.22 + id.y)).r;
        float clump = texture(cells_tex, vec2(q.x / 6.0 + along.y * 0.05, q.y * 0.50) + id.y * 5.0).b;
        float grain = texture(cells_tex, vec2(q.x / 5.0 - along.y * 0.06, q.y * 0.62) + id.y * 2.0).a;
        float body = strand * 0.20 + clump * 0.42 + grain * 0.38;
        float wear = along.y * 0.20 + smoothstep(0.55, 1.0, along.y) * 0.30 + smoothstep(0.25, 1.05, age) * 0.42;
        float dense = body - wear - 0.10;
        alpha = smoothstep(0.0, 0.13, dense) * 0.95;
        // Gone once it is back in the sea.
        alpha *= smoothstep(-0.12, 0.06, state.w) * (1.0 - smoothstep(0.85, 1.05, age));
        // Thin water is bluer than thick.
        shade = 1.0 - smoothstep(0.06, 0.32, dense + (grain - 0.5) * 0.12);
    } else if (part < 1.5) {
        float r = length(UV * 2.0 - 1.0);
        alpha = 1.0 - smoothstep(0.55, 1.0, r);
        shade = 0.15;
    } else if (part < 2.5) {
        vec2 c = UV * 2.0 - 1.0;
        float puff = texture(cells_tex, UV * 0.22 + state.z * 7.0 + vec2(0.0, age * 0.04)).b;
        float fine = texture(cells_tex, UV * 0.55 + state.z * 3.0).b;
        float dome = max(1.0 - dot(c, c), 0.0);
        alpha = dome * dome * smoothstep(0.25, 0.85, puff * 0.6 + fine * 0.4) * 0.60;
        shade = 0.25;
    } else {
        float lace = texture(cells_tex, vec2(along.x / 4.5, along.y * 0.55 - age * 0.12) + id.y * 3.0).r;
        float bits = texture(cells_tex, vec2(along.x / 2.8, along.y * 0.9) + id.y).a;
        float cover = (1.0 - along.y) * (1.0 - smoothstep(0.15, 1.0, age));
        float edge = 1.0 - cover * 0.75;
        alpha = smoothstep(edge - 0.04, edge + 0.06, lace * 0.75 + bits * 0.25) * smoothstep(0.0, 0.15, cover) * 0.9;
        shade = 0.2;
    }
    alpha *= state.y;
    if (alpha < 0.004) discard;
    ALBEDO = mix(lit, dim, shade) * tint;
    ALPHA = alpha;
}
