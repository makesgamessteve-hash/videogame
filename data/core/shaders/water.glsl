// Water surface: moving normals from summed waves, refraction of the scene behind it,
// fresnel reflection of a sky tint, sun glint, depth-based colour and soft shore edge.
#ifdef VERTEX
layout(location = 0) in vec3 a_pos;
layout(location = 1) in vec3 a_normal;
layout(location = 2) in vec2 a_uv;
uniform mat4 u_mvp;
uniform mat4 u_model;
out vec3 v_world;
void main() {
    v_world = (u_model * vec4(a_pos, 1.0)).xyz;
    gl_Position = u_mvp * vec4(a_pos, 1.0);
}
#endif
#ifdef FRAGMENT
in vec3 v_world;
uniform sampler2D u_scene, u_depth;
uniform vec2 u_screen;
uniform float u_time, u_tod, u_storm;
uniform vec3 u_eye, u_light_dir, u_light_color, u_ambient, u_color;
uniform mat4 u_inv_vp;
out vec4 o_color;

vec3 world_at(vec2 uv) {
    vec4 p = u_inv_vp * vec4(uv * 2.0 - 1.0, texture(u_depth, uv).r * 2.0 - 1.0, 1.0);
    return p.xyz / p.w;
}

void main() {
    vec2 p = v_world.xz;
    float t = u_time * (1.0 + u_storm * 2.0);
    vec2 g = vec2(cos(p.x * 3.1 + t * 1.3) + cos(p.x * 1.7 - p.y * 2.3 + t * 0.9),
                  sin(p.y * 2.7 - t * 1.1) + sin(p.y * 4.1 + p.x * 1.3 + t * 1.7)) * (0.06 + u_storm * 0.1);
    vec3 n = normalize(vec3(g.x, 1.0, g.y));
    vec3 v = normalize(u_eye - v_world);
    vec2 uv = gl_FragCoord.xy / u_screen;
    vec2 ruv = clamp(uv + n.xz * 0.03, 0.001, 0.999);
    float depth = max(v_world.y - world_at(ruv).y, 0.0);
    if (depth <= 0.0) { ruv = uv; depth = max(v_world.y - world_at(uv).y, 0.0); }
    vec3 below = pow(texture(u_scene, ruv).rgb, vec3(2.2));
    vec3 deep = pow(u_color, vec3(2.2)) * (u_ambient + u_light_color * 0.3);
    vec3 refr = mix(below, deep, clamp(depth * 1.2, 0.0, 0.85));
    float day = clamp(sin((u_tod - 6.0) / 12.0 * 3.14159265) * 1.5 + 0.3, 0.0, 1.0);
    vec3 sky = mix(vec3(0.02, 0.03, 0.07), vec3(0.45, 0.6, 0.85), day) * (1.0 - u_storm * 0.7);
    float fres = 0.04 + 0.96 * pow(1.0 - max(dot(n, v), 0.0), 5.0);
    vec3 h = normalize(-normalize(u_light_dir) + v);
    vec3 glint = u_light_color * pow(max(dot(n, h), 0.0), 120.0) * 2.0;
    vec3 c = mix(refr, sky, fres) + glint;
    float edge = smoothstep(0.0, 0.08, depth);
    c = mix(c, vec3(0.9), (1.0 - smoothstep(0.0, 0.03, depth)) * 0.4); // foam at the shore
    o_color = vec4(pow(c, vec3(1.0 / 2.2)), edge);
}
#endif
