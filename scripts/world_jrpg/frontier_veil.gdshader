shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#include "res://scripts/world_jrpg/open_field_common.gdshaderinc"
// The torn veil across the ring of 蝕環の門: slow smoke wound toward the middle, darkest
// there and ragged on the side the ring is broken.
void fragment() {
    vec2 q = UV * 2.0 - 1.0;
    float r = length(q);
    float a = atan(q.y, q.x);
    float wind = a * 2.0 + 3.5 / (r + 0.35) - TIME * 0.10;
    vec2 flow = vec2(cos(wind), sin(wind)) * (r * 3.0 + 0.6);
    float smoke = of_noise(flow * 1.3 + 7.0) * 0.6 + of_noise(flow * 3.1 - TIME * 0.05) * 0.4;
    float rim = smoothstep(0.55, 0.98, r);
    vec3 c = mix(vec3(0.035, 0.012, 0.045), vec3(0.42, 0.035, 0.10), smoothstep(0.42, 0.78, smoke));
    c += vec3(1.0, 0.16, 0.24) * pow(smoke, 3.0) * rim * 1.1;
    float torn = smoothstep(0.10, 0.75, of_noise(q * 3.0 + 4.0) + (1.0 - rim) * 0.7);
    ALBEDO = of_to_linear(sqrt(c));
    ALPHA = (1.0 - smoothstep(0.93, 1.0, r)) * mix(0.62, 0.94, smoke) * torn;
}
