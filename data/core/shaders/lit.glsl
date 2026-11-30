// Lit mesh: simple sun + ambient, sRGB output. (M2 replaces this with the deferred PBR path.)
#ifdef VERTEX
layout(location = 0) in vec3 a_pos;
layout(location = 1) in vec3 a_normal;
layout(location = 2) in vec2 a_uv;
uniform mat4 u_mvp;
uniform mat4 u_model;
out vec3 v_normal;
out vec3 v_world;
void main() {
    v_normal = mat3(u_model) * a_normal;
    v_world = (u_model * vec4(a_pos, 1.0)).xyz;
    gl_Position = u_mvp * vec4(a_pos, 1.0);
}
#endif
#ifdef FRAGMENT
in vec3 v_normal;
in vec3 v_world;
uniform vec3 u_color;
uniform vec3 u_light_dir;
uniform vec3 u_light_color;
uniform vec3 u_ambient;
uniform vec3 u_eye;
out vec4 o_color;
void main() {
    vec3 n = normalize(v_normal);
    vec3 l = -normalize(u_light_dir);
    vec3 v = normalize(u_eye - v_world);
    vec3 h = normalize(l + v);
    vec3 albedo = pow(u_color, vec3(2.2));
    float diff = max(dot(n, l), 0.0);
    float spec = pow(max(dot(n, h), 0.0), 32.0) * 0.25 * diff;
    vec3 c = albedo * (u_ambient + u_light_color * diff) + u_light_color * spec;
    o_color = vec4(pow(c, vec3(1.0 / 2.2)), 1.0);
}
#endif
