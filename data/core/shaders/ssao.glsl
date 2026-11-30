// Screen-space ambient occlusion from depth only (8 taps in a spiral, view-space range check).
#ifdef VERTEX
void main() {
    vec2 p = vec2(gl_VertexID == 1 ? 3.0 : -1.0, gl_VertexID == 2 ? 3.0 : -1.0);
    gl_Position = vec4(p, 0.0, 1.0);
}
#endif
#ifdef FRAGMENT
uniform sampler2D u_depth;
uniform mat4 u_inv_proj;
uniform vec2 u_screen;
out vec4 o_color;

vec3 view_pos(vec2 uv) {
    float d = texture(u_depth, uv).r * 2.0 - 1.0;
    vec4 p = u_inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
    return p.xyz / p.w;
}

void main() {
    vec2 uv = gl_FragCoord.xy / u_screen;
    vec3 p = view_pos(uv);
    if (texture(u_depth, uv).r >= 1.0) { o_color = vec4(1.0); return; }
    vec3 n = normalize(cross(dFdx(p), dFdy(p)));
    float occ = 0.0, radius = 0.35;
    float px = radius / max(-p.z, 0.1) * u_screen.y * 0.9;
    for (int i = 0; i < 8; i++) {
        float a = float(i) * 2.39996 + fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5);
        float r = (float(i) + 1.0) / 8.0;
        vec2 o = vec2(cos(a), sin(a)) * r * px / u_screen;
        vec3 q = view_pos(uv + o);
        vec3 d = q - p;
        float l = length(d);
        occ += max(dot(n, d / max(l, 1e-4)) - 0.1, 0.0) * smoothstep(radius * 2.0, 0.0, l);
    }
    o_color = vec4(vec3(clamp(1.0 - occ / 8.0 * 1.6, 0.0, 1.0)), 1.0);
}
#endif
