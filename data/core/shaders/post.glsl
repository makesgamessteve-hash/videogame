// Post-processing. u_mode 0: bloom bright pass, 1: separable blur, 2: final composite
// (light shafts ray-marched through the sun shadow map, bloom, vignette, optional dither).
#ifdef VERTEX
void main() {
    vec2 p = vec2(gl_VertexID == 1 ? 3.0 : -1.0, gl_VertexID == 2 ? 3.0 : -1.0);
    gl_Position = vec4(p, 0.0, 1.0);
}
#endif
#ifdef FRAGMENT
uniform int u_mode, u_dither;
uniform vec2 u_dir;
uniform sampler2D u_src, u_bloom, u_depth;
uniform sampler2DShadow u_sun_shadow;
uniform mat4 u_inv_vp, u_sun_vp;
uniform vec3 u_eye, u_light_dir, u_light_color;
uniform float u_shafts, u_bloom_strength, u_exposure, u_storm, u_comfort;
out vec4 o_color;

void main() {
    vec2 size = vec2(textureSize(u_src, 0));
    if (u_mode == 0) {
        vec2 uv = gl_FragCoord.xy * 2.0 / size;
        vec3 c = texture(u_src, uv).rgb;
        float l = max(c.r, max(c.g, c.b));
        o_color = vec4(c * smoothstep(0.72, 1.0, l), 1.0);
        return;
    }
    vec2 uv = gl_FragCoord.xy / vec2(u_mode == 1 ? size : size);
    if (u_mode == 1) {
        uv = gl_FragCoord.xy / size;
        vec3 c = texture(u_src, uv).rgb * 0.227;
        c += (texture(u_src, uv + u_dir * 1.385).rgb + texture(u_src, uv - u_dir * 1.385).rgb) * 0.316;
        c += (texture(u_src, uv + u_dir * 3.231).rgb + texture(u_src, uv - u_dir * 3.231).rgb) * 0.070;
        o_color = vec4(c, 1.0);
        return;
    }
    vec3 c = texture(u_src, uv).rgb;
    c += texture(u_bloom, uv).rgb * u_bloom_strength;
    if (u_shafts > 0.0) {
        float d = texture(u_depth, uv).r;
        vec4 w = u_inv_vp * vec4(uv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
        vec3 end = w.xyz / w.w;
        vec3 ray = end - u_eye;
        float len = min(length(ray), 25.0);
        vec3 dir = normalize(ray);
        float lit = 0.0;
        float jitter = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5);
        for (int i = 0; i < 16; i++) {
            vec3 p = u_eye + dir * len * (float(i) + jitter) / 16.0;
            vec4 s = u_sun_vp * vec4(p, 1.0);
            vec3 sc = s.xyz / s.w * 0.5 + 0.5;
            lit += (sc.x > 0.0 && sc.x < 1.0 && sc.y > 0.0 && sc.y < 1.0) ? texture(u_sun_shadow, sc) : 1.0;
        }
        float phase = pow(max(dot(dir, -normalize(u_light_dir)), 0.0), 6.0) * 0.8 + 0.1;
        c += u_light_color * (lit / 16.0) * phase * u_shafts * min(len / 25.0, 1.0) * 0.35 * (1.0 - u_storm * 0.5);
    }
    c *= u_exposure;
    vec2 q = uv - 0.5;
    c *= 1.0 - dot(q, q) * 0.45; // lens vignette
    c *= 1.0 - smoothstep(0.08, 0.25, dot(q, q)) * u_comfort; // VR comfort: darken the edges while moving
    if (u_dither != 0) {
        int x = int(gl_FragCoord.x) & 3, y = int(gl_FragCoord.y) & 3;
        int bayer[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
        float t = (float(bayer[y * 4 + x]) + 0.5) / 16.0 - 0.5;
        c = floor(c * 15.0 + t + 0.5) / 15.0;
    }
    o_color = vec4(c, 1.0);
}
#endif
