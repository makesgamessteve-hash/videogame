// Sky behind everything: day gradient, sunset glow, night with stars and moon, storm darkening.
#ifdef VERTEX
out vec2 v_ndc;
void main() {
    vec2 p = vec2(gl_VertexID == 1 ? 3.0 : -1.0, gl_VertexID == 2 ? 3.0 : -1.0);
    v_ndc = p;
    gl_Position = vec4(p, 1.0, 1.0);
}
#endif
#ifdef FRAGMENT
in vec2 v_ndc;
uniform mat4 u_inv_vp;
uniform float u_tod, u_storm, u_time;
uniform vec3 u_light_dir, u_fog_color;
out vec4 o_color;

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

void main() {
    vec4 a = u_inv_vp * vec4(v_ndc, -1.0, 1.0), b = u_inv_vp * vec4(v_ndc, 1.0, 1.0);
    vec3 dir = normalize(b.xyz / b.w - a.xyz / a.w);
    float day = clamp(sin((u_tod - 6.0) / 12.0 * 3.14159265) * 1.5 + 0.3, 0.0, 1.0);
    vec3 zenith = mix(vec3(0.01, 0.015, 0.04), vec3(0.25, 0.45, 0.85), day);
    vec3 horizon = mix(vec3(0.04, 0.05, 0.1), vec3(0.7, 0.8, 0.95), day);
    float dusk = clamp(1.0 - abs(day - 0.35) * 3.0, 0.0, 1.0);
    horizon = mix(horizon, vec3(1.0, 0.45, 0.2), dusk * 0.6);
    float h = clamp(dir.y, 0.0, 1.0);
    vec3 c = mix(horizon, zenith, pow(h, 0.5));
    vec3 to_light = -normalize(u_light_dir);
    float sd = max(dot(dir, to_light), 0.0);
    if (day > 0.2) c += vec3(1.0, 0.9, 0.7) * (pow(sd, 800.0) * 8.0 + pow(sd, 8.0) * 0.25) * day;
    else {
        c += vec3(0.8, 0.85, 1.0) * smoothstep(0.9993, 0.9996, sd) * 1.5;           // moon
        vec3 cell = floor(dir * 180.0);
        float star = step(0.997, hash(cell)) * (0.6 + 0.4 * sin(u_time * 2.0 + hash(cell + 1.0) * 6.28));
        c += vec3(star) * h * (1.0 - u_storm);
    }
    c = mix(c, vec3(0.08, 0.08, 0.12) * (0.3 + day), u_storm * 0.85);
    c = mix(c, u_fog_color, clamp(1.0 - h * 4.0, 0.0, 1.0) * 0.5);
    o_color = vec4(pow(c, vec3(1.0 / 2.2)), 1.0);
}
#endif
