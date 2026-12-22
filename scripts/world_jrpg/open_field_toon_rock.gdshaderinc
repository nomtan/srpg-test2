// Cel-painted cliff rock shared by the terrain's steep faces and the crags: cut stone faces in
// three flat tones, ink in the joints and worn light edges, over broad strata. Projected from
// the sides in world space, so nothing smears down a cliff.
// Needs open_field_common.gdshaderinc included first.
uniform sampler2D rock_tex : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
// Toward the sun (or moon); the painted light follows it.
uniform vec3 sun_dir = vec3(0.35, 0.75, 0.55);
uniform vec3 rock_light : source_color = vec3(0.78, 0.76, 0.73);
uniform vec3 rock_mid : source_color = vec3(0.62, 0.61, 0.62);
uniform vec3 rock_dark : source_color = vec3(0.47, 0.48, 0.56);
uniform vec3 rock_ink : source_color = vec3(0.30, 0.30, 0.39);

// One texture scale: xy = facet tilt along (across, down), z = painted tone, w = line; the
// across axis of the winning side is returned in `across`.
vec4 tr_side(vec3 wp, vec3 n, float size, float pick) {
    vec4 a = texture(rock_tex, vec2(wp.z * sign(n.x), -wp.y * 0.8) / size);
    vec4 b = texture(rock_tex, vec2(-wp.x * sign(n.z), -wp.y * 0.8) / size + 0.37);
    return mix(b, a, pick);
}

// The rock's color (sRGB) at world point wp with smooth normal n, `away` m from the camera.
// `facet` returns the cut face's world normal.
vec3 tr_rock(vec3 wp, vec3 n, float away, out vec3 facet) {
    // Texture size steps up with distance, cross-faded, so far ranges keep readable slabs.
    float wobble = of_noise(wp.xz * 0.06 + wp.y * 0.05);
    vec2 flat_n = abs(n.xz) + 0.0001;
    float pick = smoothstep(-0.12, 0.12, flat_n.x - flat_n.y + (wobble - 0.5) * 0.25);
    float far = smoothstep(45.0, 140.0, away);
    float farther = smoothstep(260.0, 620.0, away);
    // A broad warp and a second cut of the stone in every other patch hide the tiling.
    vec3 bent = wp + (vec3(of_noise(wp.zy * 0.045), of_noise(wp.xz * 0.045 + 7.0), of_noise(wp.xy * 0.045 + 13.0)) - 0.5) * 7.0;
    vec4 s = tr_side(bent, n, 15.0, pick);
    float recut = smoothstep(0.47, 0.53, of_noise(wp.xz * 0.07 + wp.y * 0.09 + 19.0));
    if (recut > 0.0 && far < 1.0) s = mix(s, tr_side(bent.zyx * vec3(-1.0, 1.0, 1.0) + 41.0, n, 24.0, 1.0 - pick), recut);
    if (far > 0.0) s = mix(s, tr_side(wp + 5.0, n, 44.0, pick), far);
    if (farther > 0.0) s = mix(s, tr_side(wp + 9.0, n, 210.0, pick), farther);
    // Slabs of the big faces modulate the close-up ones.
    vec4 big = tr_side(wp + 21.0, n, 47.0, pick);
    vec2 tilt = (s.xy * 2.0 - 1.0) + (big.xy * 2.0 - 1.0) * 0.7 * (1.0 - far);
    vec3 across = mix(vec3(-sign(n.z), 0.0, 0.0), vec3(0.0, 0.0, sign(n.x)), pick);
    facet = normalize(n + (across * tilt.x - vec3(0.0, 1.0, 0.0) * tilt.y) * 0.85);

    // Mostly each face against its neighbors, so a cliff turned from the sun keeps its tones.
    float broad = dot(n, sun_dir);
    float light = (dot(facet, sun_dir) - broad) * 0.60 + broad * 0.24 + (s.z - 0.5) * 0.36 + (big.z - 0.5) * 0.24 + 0.27;
    float w = 0.035 + 0.10 * far;
    vec3 c = mix(rock_dark, rock_mid, smoothstep(0.17 - w, 0.17 + w, light));
    c = mix(c, rock_light, smoothstep(0.52 - w, 0.52 + w, light));
    // Strata: wide warm and cool layers with a wandering edge.
    float layer = of_noise(vec2(wp.y * 0.30 + wobble * 2.4, 3.0)) * 0.7 + of_noise(vec2(wp.y * 0.95 + wobble * 3.0, 11.0)) * 0.3;
    c *= mix(vec3(0.94, 0.95, 1.0), vec3(1.03, 1.0, 0.95), smoothstep(0.47, 0.51, layer));
    // Ink joints and worn edges.
    float ink = clamp((0.5 - s.w) * 2.0, 0.0, 1.0);
    float worn = clamp((s.w - 0.5) * 2.0, 0.0, 1.0);
    c = mix(c, rock_ink, smoothstep(0.25, 0.65, ink) * (0.75 - 0.45 * far));
    c = mix(c, min(c * 1.28, vec3(0.97, 0.95, 0.90)), smoothstep(0.25, 0.6, worn) * (0.8 - 0.5 * far));
    return c;
}

// Key light on painted rock. The tones above already carry light and shade, so faces turned
// from the sun take it evenly (no black cliffs, no shadow acne at grazing faces); cast
// shadows fall, as one crisp flat tone, only on faces turned toward it.
vec3 tr_key(vec3 light_color, float ndl, float attenuation) {
    float cast_shadow = mix(1.0, smoothstep(0.35, 0.65, attenuation), smoothstep(0.12, 0.40, ndl));
    vec3 clean = mix(vec3(dot(light_color, vec3(0.30, 0.59, 0.11))), light_color, 0.6);
    return clean * mix(0.42, 0.80, cast_shadow) / PI;
}
