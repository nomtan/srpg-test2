shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Spray billboards at the foot of the falls (open_field_waterworks.gd): clumps of white water
// torn out of a noise field and worn away as they age, fine drops, and drifting mist.
// Particle COLOR.a is the life left, COLOR.r a random seed per particle.
uniform sampler2D cells_tex : repeat_enable, filter_linear_mipmap, hint_default_black;
uniform vec3 lit : source_color = vec3(1.0);
uniform vec3 dim : source_color = vec3(0.66, 0.82, 0.89);
// The light on the scene (set per time of day / weather).
uniform vec3 tint : source_color = vec3(1.0);
// 0 = clump of spray, 1 = droplet, 2 = soft mist.
uniform int kind = 0;
uniform float opacity = 1.0;
varying float seed;
varying float life;

void vertex() {
    float size = length(MODEL_MATRIX[0]);
    // Drops are drawn out along their fall.
    float tall = kind == 1 ? 2.2 : 1.0;
    mat4 billboard = mat4(normalize(INV_VIEW_MATRIX[0]) * size, normalize(INV_VIEW_MATRIX[1]) * size * tall, normalize(INV_VIEW_MATRIX[2]) * size, MODEL_MATRIX[3]);
    MODELVIEW_MATRIX = VIEW_MATRIX * billboard;
    seed = COLOR.r;
    life = COLOR.a;
}

void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    float r = length(p);
    float dome = max(1.0 - r * r, 0.0);
    vec2 patch_uv = vec2(seed * 7.3, seed * 3.1);
    if (kind == 1) {
        ALBEDO = mix(lit, dim, 0.15) * tint;
        ALPHA = (1.0 - smoothstep(0.5, 1.0, r)) * opacity;
    } else if (kind == 2) {
        float cloud = texture(cells_tex, UV * 0.16 + patch_uv).b;
        ALBEDO = lit * tint;
        ALPHA = dome * dome * (0.35 + cloud * 0.9) * sin(clamp(life, 0.0, 1.0) * PI) * opacity;
    } else {
        float lumps = texture(cells_tex, UV * 0.34 + patch_uv).b;
        float grain = texture(cells_tex, UV * 0.42 + patch_uv * 1.7).a;
        // The noise alone draws the outline; the dome only keeps it inside the quad.
        float body = lumps * 0.50 + grain * 0.50;
        float dense = body - mix(0.62, 0.22, clamp(life * 1.4, 0.0, 1.0)) - r * r * 0.42;
        ALBEDO = mix(lit, dim, smoothstep(0.35, 0.75, body + p.y * 0.25) * 0.30) * tint;
        ALPHA = smoothstep(0.0, 0.55, dense) * smoothstep(0.0, 0.9, dome) * opacity;
    }
}
