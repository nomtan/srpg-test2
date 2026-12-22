// Shared look of the open field's natural water (lake, sea, rivers, falls): the bed seen
// bent and tinted through the water, the sky and the shore mirrored in it, sun glitter, foam,
// and the rings that walkers leave (open_field_water_touch.gd).
// Needs open_field_common.gdshaderinc included first.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
// RG = surface slope (0.5 = flat), B = height, A = fine noise.
uniform sampler2D waves_tex : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_black;
// R = foam lace, G = broad patches, B = bubbles, A = caustic net.
uniform sampler2D foam_tex : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_black;
// Light lost per meter of water, and the color of the light scattered back out of it.
uniform vec3 absorption = vec3(0.46, 0.15, 0.10);
uniform vec3 scatter : source_color = vec3(0.13, 0.42, 0.54);
// The sky mirrored in the water (set per time of day / weather).
uniform vec3 sky_color : source_color = vec3(0.72, 0.86, 0.95);
uniform vec3 sky_zenith : source_color = vec3(0.27, 0.49, 0.66);
uniform vec3 foam_color : source_color = vec3(0.93, 0.96, 0.97);
uniform float wetness = 0.0;
// Rings on the water: xy = world xz, z = age (s), w = strength.
const float RIPPLE_LIFE = 2.6;
uniform vec4 ripples[40];
uniform int ripple_count = 0;

// World position of the opaque scene at a screen point.
vec3 ws_scene(vec2 uv, mat4 inv_projection, mat4 inv_view) {
    float raw = textureLod(depth_tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    vec3 ndc = vec3(uv, raw) * 2.0 - 1.0;
#else
    vec3 ndc = vec3(uv * 2.0 - 1.0, raw);
#endif
    vec4 view = inv_projection * vec4(ndc, 1.0);
    return (inv_view * vec4(view.xyz / view.w, 1.0)).xyz;
}

vec3 ws_screen(vec2 uv) {
    vec3 c = textureLod(screen_tex, uv, 0.0).rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    // The Compatibility renderer's frame is already sRGB encoded.
    c = of_to_linear(c);
#endif
    return c;
}

// Slope of a wave pattern `size` m across, moving at `drift` m/s.
vec2 ws_wave(vec2 p, float size, vec2 drift) {
    return texture(waves_tex, (p - drift * TIME) / size).rg * 2.0 - 1.0;
}

// The bed (or whatever stands behind the water) through the surface. `slope` bends the sight;
// `path` returns the meters of water looked through, `column` those straight down.
vec3 ws_through(vec3 wp, vec3 eye, vec2 slope, vec2 uv, mat4 view, mat4 inv_projection, mat4 inv_view, out float path, out float column) {
    vec3 behind = ws_scene(uv, inv_projection, inv_view);
    path = length(behind - wp);
    column = max(wp.y - behind.y, 0.0);
    float away = length(eye - wp);
    // A steep little ring must not throw the sight all the way onto the bank.
    slope *= min(1.0, 0.35 / max(length(slope), 1e-4));
    vec2 bend = (mat3(view) * vec3(slope.x, 0.0, slope.y)).xy * 0.22 * min(path, 1.5) / max(away, 2.0);
    vec2 bent = clamp(uv + bend, vec2(0.002), vec2(0.998));
    vec3 there = ws_scene(bent, inv_projection, inv_view);
    // Only what lies beyond the surface bends; a leg in front of it stays put.
    if (dot(there - wp, wp - eye) > 0.0 && there.y < wp.y + 0.05) {
        uv = bent;
        path = length(there - wp);
        behind = there;
    }
    vec3 bed = ws_screen(uv);
    // Sunlight gathered by the waves dances on the shallow floor.
    float shallow = smoothstep(0.05, 0.4, column) * exp(-column * 0.7) * (1.0 - smoothstep(25.0, 60.0, away));
    if (shallow > 0.01) {
        float a = texture(foam_tex, behind.xz / 5.3 + TIME * vec2(0.021, 0.013)).a;
        float b = texture(foam_tex, behind.xz / 4.1 - TIME * vec2(0.017, 0.023) + 0.5).a;
        bed *= 1.0 + (min(a, b) * 1.5 - 0.15) * shallow;
    }
    return bed;
}

// What the surface mirrors: the scene where a short march along the ray meets it on screen,
// otherwise the sky.
vec3 ws_mirror(vec3 wp, vec3 ray, vec2 pixel, mat4 view, mat4 projection, mat4 inv_projection, mat4 inv_view) {
    ray.y = max(ray.y, 0.02);
    ray = normalize(ray);
    vec3 sky = mix(sky_color, sky_zenith, pow(ray.y, 0.45));
    float t = 0.5 + 0.5 * of_hash(pixel);
    float last = 0.0;
    for (int i = 0; i < 14; i++) {
        vec4 clip = projection * view * vec4(wp + ray * t, 1.0);
        vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
        if (clip.w <= 0.0 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) break;
        vec3 hit = ws_scene(uv, inv_projection, inv_view);
        float gap = -(view * vec4(hit, 1.0)).z;
        if (clip.w > gap && clip.w - gap < (t - last) * 1.5 + 1.0 && hit.y > wp.y) {
            float lo = last;
            float hi = t;
            for (int k = 0; k < 4; k++) {
                float mid = (lo + hi) * 0.5;
                vec4 c = projection * view * vec4(wp + ray * mid, 1.0);
                vec2 u = c.xy / c.w * 0.5 + 0.5;
                if (c.w > -(view * vec4(ws_scene(u, inv_projection, inv_view), 1.0)).z) { hi = mid; uv = u; } else lo = mid;
            }
            vec2 rim = smoothstep(vec2(0.0), vec2(0.12), uv) * smoothstep(vec2(0.0), vec2(0.12), 1.0 - uv);
            return mix(sky, ws_screen(uv), rim.x * rim.y);
        }
        last = t;
        t = t * 1.45 + 0.3;
    }
    return sky;
}

float ws_fresnel(float facing) { return 0.02 + 0.98 * pow(1.0 - clamp(facing, 0.0, 1.0), 5.0); }

// Foam covering `amount` (0..1) of the surface: thin torn lace first, then a solid froth.
float ws_foam(vec2 uv, float amount) {
    float lace = texture(foam_tex, uv).r * 0.7 + texture(foam_tex, uv * 2.7 + 0.31).r * 0.3;
    float edge = 1.02 - amount;
    return smoothstep(edge, edge + 0.38, lace) * smoothstep(0.0, 0.08, amount);
}

// Rings spreading from everything that moves in the water: xy = slope, z = froth.
vec3 ws_ripples(vec2 p) {
    vec3 sum = vec3(0.0);
    for (int i = 0; i < ripple_count; i++) {
        vec4 r = ripples[i];
        vec2 d = p - r.xy;
        float l = length(d);
        float radius = 0.12 + r.z * 1.25;
        if (l > radius + 0.7) continue;
        float fade = max(1.0 - r.z / RIPPLE_LIFE, 0.0);
        float band = l - radius;
        float ring = exp(-band * band * 16.0) * fade * fade * r.w;
        sum.xy += d / max(l, 0.05) * cos(band * 13.0) * ring;
        // Froth where the body broke the surface, and a little on young crests.
        sum.z += (exp(-l * l * 7.0) * max(1.0 - r.z * 1.3, 0.0) + ring * max(cos(band * 13.0), 0.0) * 0.5 * max(1.0 - r.z * 0.6, 0.0)) * r.w;
    }
    // Raindrops.
    if (wetness > 0.0) {
        for (int k = 0; k < 2; k++) {
            vec2 q = p * (1.6 + float(k) * 0.9) + float(k) * 7.7;
            vec2 cell = floor(q);
            float phase = fract(TIME * 1.1 + of_hash(cell));
            vec2 d = fract(q) - 0.5 - (vec2(of_hash(cell + floor(TIME * 1.1 + of_hash(cell))), of_hash(cell + 9.1)) - 0.5) * 0.4;
            float l = length(d);
            float band = (l - phase * 0.35) * 16.0;
            sum.xy += d / max(l, 0.02) * exp(-band * band) * (1.0 - phase) * wetness * 0.5;
        }
    }
    return sum;
}

// Sunlight entering the water: scattered inside it, so shadows on it stay soft and light.
vec3 ws_light(vec3 light_color, float ndl, float attenuation) {
    return light_color * mix(0.45, 1.0, attenuation) * clamp(ndl * 0.6 + 0.4, 0.0, 1.0) / PI;
}

// Sun glitter: a GGX lobe on the wave normal.
vec3 ws_glitter(vec3 light_color, vec3 n, vec3 l, vec3 v, float roughness, float attenuation) {
    float ndl = max(dot(n, l), 0.0);
    if (ndl <= 0.0) return vec3(0.0);
    vec3 h = normalize(v + l);
    float a = roughness * roughness;
    float ndh = max(dot(n, h), 0.0);
    float d = ndh * ndh * (a * a - 1.0) + 1.0;
    float lobe = a * a / (PI * d * d);
    return light_color * attenuation * min(lobe * ws_fresnel(dot(v, h)) * ndl * 0.25, 4.0);
}
