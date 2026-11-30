// Lit mesh: sun + up to 8 point lights + ambient, sRGB output. (M2 replaces this with deferred PBR.)
#ifdef VERTEX
layout(location = 0) in vec3 a_pos;
layout(location = 1) in vec3 a_normal;
layout(location = 2) in vec2 a_uv;
uniform mat4 u_mvp;
uniform mat4 u_model;
out vec3 v_normal;
out vec3 v_world;
void main() {
    v_normal = transpose(inverse(mat3(u_model))) * a_normal;
    v_world = (u_model * vec4(a_pos, 1.0)).xyz;
    gl_Position = u_mvp * vec4(a_pos, 1.0);
}
#endif
#ifdef FRAGMENT
#define MAX_LIGHTS 8
in vec3 v_normal;
in vec3 v_world;
uniform vec3 u_color;
uniform vec3 u_light_dir;
uniform vec3 u_light_color;
uniform vec3 u_ambient;
uniform vec3 u_eye;
uniform int u_nlights;
uniform vec3 u_lpos[MAX_LIGHTS];
uniform vec3 u_lcolor[MAX_LIGHTS];
uniform float u_lrange[MAX_LIGHTS];
out vec4 o_color;

vec3 shade(vec3 n, vec3 v, vec3 l, vec3 c, vec3 albedo) {
    float diff = max(dot(n, l), 0.0);
    float spec = pow(max(dot(n, normalize(l + v)), 0.0), 32.0) * 0.25 * diff;
    return (albedo * diff + spec) * c;
}

void main() {
    vec3 n = normalize(v_normal);
    vec3 v = normalize(u_eye - v_world);
    vec3 albedo = pow(u_color, vec3(2.2));
    vec3 c = albedo * u_ambient + shade(n, v, -normalize(u_light_dir), u_light_color, albedo);
    for (int i = 0; i < MAX_LIGHTS; i++) {
        if (i >= u_nlights) break;
        vec3 d = u_lpos[i] - v_world;
        float dist = length(d);
        float att = clamp(1.0 - dist / u_lrange[i], 0.0, 1.0);
        c += shade(n, v, d / dist, u_lcolor[i] * att * att, albedo);
    }
    o_color = vec4(pow(c, vec3(1.0 / 2.2)), 1.0);
}
#endif
