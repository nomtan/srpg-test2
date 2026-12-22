// Shared helpers for the cel-shaded (anime) water of the open field. The shapes are cut out of
// the soft fields baked by tools/bake_toon_nature_textures.py: hard edged up close, melting
// away through the mipmaps far off instead of crawling.
// Needs open_field_common.gdshaderinc (of_noise) included first.
uniform sampler2D cells_tex : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_black;
uniform sampler2D flow_tex : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_black;
// The sky's horizon color, mirrored at grazing angles (set per time of day / weather).
uniform vec3 sky_color : source_color = vec3(0.72, 0.86, 0.95);
uniform vec3 foam_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 foam_shade : source_color = vec3(0.70, 0.88, 0.95);
uniform float wetness = 0.0;
// Directional light kept in cast shadows.
uniform float shade = 0.6;

// Hard step with a pixel-wide antialiased edge, so shapes stay crisp at any distance.
float tw_step(float edge, float x) {
    float w = fwidth(x) * 0.75 + 0.0001;
    return smoothstep(edge - w, edge + w, x);
}

// Water squirming over a slow warp: bright where two drifting cell nets nearly touch, so
// the loops keep opening, closing and breaking into brush strokes.
float tw_net(vec2 uv, float t) {
    vec2 warp = (texture(cells_tex, uv * 0.35 + vec2(t * 0.004, -t * 0.003)).ba - 0.5) * vec2(0.10, 0.02);
    float a = texture(cells_tex, uv + warp + vec2(t * 0.011, t * 0.006)).r;
    float b = texture(cells_tex, uv * 0.83 - warp + vec2(-t * 0.009, t * 0.010) + 0.37).g;
    return a * 0.55 + b * 0.45;
}

// World position of the opaque scene behind this pixel.
vec3 tw_scene(sampler2D depth_tex, vec2 uv, mat4 inv_projection, mat4 inv_view) {
    float raw = textureLod(depth_tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    vec3 ndc = vec3(uv, raw) * 2.0 - 1.0;
#else
    vec3 ndc = vec3(uv * 2.0 - 1.0, raw);
#endif
    vec4 view = inv_projection * vec4(ndc, 1.0);
    return (inv_view * vec4(view.xyz / view.w, 1.0)).xyz;
}

// Rain: hard little rings.
float tw_rain(vec2 p, float t) {
    vec2 cell = floor(p * 0.9);
    float phase = fract(t * 1.3 + of_hash(cell));
    float ring = abs(length(fract(p * 0.9) - 0.5) - phase * 0.45);
    return wetness * (1.0 - tw_step(0.03, ring)) * (1.0 - phase) * 0.8;
}

// The key light with half its tint taken out, so the water stays a clean blue at dusk.
vec3 tw_light(vec3 light_color) { return mix(vec3(dot(light_color, vec3(0.30, 0.59, 0.11))), light_color, 0.5); }

// Banded directional light: full light or a flat shade, with crisp cast shadows.
vec3 tw_diffuse(vec3 light_color, float attenuation) {
    return tw_light(light_color) * mix(shade, 1.0, smoothstep(0.40, 0.60, attenuation)) * 0.50 / PI;
}

// The sun's path broken into hard four-pointed sparkles that blink one by one.
vec3 tw_glint(vec3 light_color, vec3 normal, vec3 light, vec3 view, float attenuation, vec2 p, float t) {
    float facing = max(dot(reflect(-light, normal), view), 0.0);
    vec2 q = p * vec2(0.9, 0.9);
    vec2 cell = floor(q);
    float seed = of_hash(cell + 3.7);
    vec2 f = abs(fract(q) - 0.5 - (vec2(seed, fract(seed * 7.3)) - 0.5) * 0.5);
    float blink = max(sin(t * (1.5 + seed * 2.0) + seed * 40.0), 0.0);
    float size = 0.30 * blink * smoothstep(0.80, 0.99, facing + (seed - 0.5) * 0.12);
    float star = step(sqrt(f.x) + sqrt(f.y), sqrt(size));
    return light_color * star * step(0.02, size) * smoothstep(0.40, 0.60, attenuation) * 1.2;
}
