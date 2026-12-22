// Natural cliff rock shared by the terrain's steep faces and the crags: scanned stone projected
// from three sides in world space, big fractured blocks with a fine-grained surface over them,
// weathered by broad warm and cool layers and rain streaks.
// Needs open_field_common.gdshaderinc included first.
uniform sampler2D rock_color : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D rock_normal : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler2D rock_detail_color : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D rock_detail_normal : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;

// Color (sRGB) of one stone texture at `size` m per tile; `tilt` gets its world-space bump.
// The gradients come from outside, so the sides that do not show can be skipped.
vec3 rf_layer(sampler2D color_map, sampler2D normal_map, vec3 wp, vec3 dx, vec3 dy, vec3 n, vec3 w, float size, inout vec3 tilt, float strength) {
    vec3 c = vec3(0.0);
    wp /= size;
    dx /= size;
    dy /= size;
    if (w.x > 0.0) {
        float s = sign(n.x);
        vec2 uv = vec2(-wp.z * s, -wp.y);
        vec2 gx = vec2(-dx.z * s, -dx.y);
        vec2 gy = vec2(-dy.z * s, -dy.y);
        c += textureGrad(color_map, uv, gx, gy).rgb * w.x;
        vec2 b = textureGrad(normal_map, uv, gx, gy).xy * 2.0 - 1.0;
        tilt += vec3(0.0, b.y, -b.x * s) * w.x * strength;
    }
    if (w.z > 0.0) {
        float s = sign(n.z);
        vec2 uv = vec2(wp.x * s, -wp.y) + 0.37;
        vec2 gx = vec2(dx.x * s, -dx.y);
        vec2 gy = vec2(dy.x * s, -dy.y);
        c += textureGrad(color_map, uv, gx, gy).rgb * w.z;
        vec2 b = textureGrad(normal_map, uv, gx, gy).xy * 2.0 - 1.0;
        tilt += vec3(b.x * s, b.y, 0.0) * w.z * strength;
    }
    if (w.y > 0.0) {
        vec2 uv = wp.xz + 0.71;
        c += textureGrad(color_map, uv, dx.xz, dy.xz).rgb * w.y;
        vec2 b = textureGrad(normal_map, uv, dx.xz, dy.xz).xy * 2.0 - 1.0;
        tilt += vec3(b.x, 0.0, -b.y) * w.y * strength;
    }
    return c;
}

// The rock's color (sRGB) at world point wp with smooth normal n, `away` m from the camera.
// `bumped` returns the world normal with the stone's relief in it.
vec3 rf_rock(vec3 wp, vec3 n, float away, out vec3 bumped) {
    vec3 dx = dFdx(wp);
    vec3 dy = dFdy(wp);
    vec3 w = pow(abs(n), vec3(5.0));
    w /= w.x + w.y + w.z;
    w = max(w - 0.06, vec3(0.0));
    w /= w.x + w.y + w.z;
    // A slow warp bends the blocks' joints, so the tiling never lines up.
    vec3 bent = wp + (vec3(of_noise(wp.zy * 0.05), of_noise(wp.xz * 0.05 + 7.0), of_noise(wp.xy * 0.05 + 13.0)) - 0.5) * 5.0;
    float far = smoothstep(50.0, 170.0, away);
    vec3 tilt = vec3(0.0);
    vec3 c = vec3(0.0);
    if (far < 1.0) c = rf_layer(rock_color, rock_normal, bent, dx, dy, n, w, 13.0, tilt, 1.0 - far) * (1.0 - far);
    // Great slabs: the whole look far off, light and shade over the blocks near by.
    vec3 slab_tilt = vec3(0.0);
    vec3 slabs = rf_layer(rock_color, rock_normal, bent + 21.0, dx, dy, n, w, 47.0, slab_tilt, 1.0);
    c = mix(c * mix(vec3(1.0), slabs / 0.46, 0.35), slabs, far);
    tilt += slab_tilt * mix(0.55, 1.0, far);
    float near = 1.0 - smoothstep(14.0, 45.0, away);
    if (near > 0.0) {
        vec3 fine = rf_layer(rock_detail_color, rock_detail_normal, wp, dx, dy, n, w, 2.6, tilt, 0.7 * near);
        c *= mix(vec3(1.0), fine / 0.44, 0.65 * near);
    }
    // Weathering: warm and cool beds, a few dark rain streaks, pale worn edges on top.
    float bed = of_noise(vec2(wp.y * 0.22 + of_noise(wp.xz * 0.05) * 3.0, 3.0));
    c *= mix(vec3(0.92, 0.96, 1.02), vec3(1.05, 1.00, 0.94), bed);
    float streak = of_noise(vec2((wp.x + wp.z) * 0.55, wp.y * 0.045)) * of_noise(wp.xz * 0.11 + 5.0);
    c *= 1.0 - smoothstep(0.32, 0.62, streak) * 0.32 * (1.0 - w.y);
    c *= 0.88 + 0.26 * of_noise(wp.xz * 0.035 + wp.y * 0.03);
    // Open joints stay readable: sky light reaches into them.
    c = c * 1.16 + 0.045;
    bumped = normalize(n + (tilt - n * dot(tilt, n)) * 0.80);
    return c;
}

// Only the fine grain of the stone (1 = its mean), for dressed blocks.
vec3 rf_grain(vec3 wp, vec3 n, float away, out vec3 bumped) {
    vec3 w = pow(abs(n), vec3(5.0));
    w /= w.x + w.y + w.z;
    float near = 1.0 - smoothstep(20.0, 60.0, away);
    vec3 tilt = vec3(0.0);
    vec3 grain = rf_layer(rock_detail_color, rock_detail_normal, wp, dFdx(wp), dFdy(wp), n, w, 2.2, tilt, 0.5 * near) / 0.46;
    bumped = normalize(n + (tilt - n * dot(tilt, n)));
    return mix(vec3(1.0), grain, 0.75 * near);
}

// Sunlight on rock: never quite black in shade, where the open sky still lights it.
vec3 rf_light(vec3 light_color, float ndl, float attenuation) {
    return light_color * mix(0.20, 1.0, clamp(ndl, 0.0, 1.0) * attenuation) / PI;
}
