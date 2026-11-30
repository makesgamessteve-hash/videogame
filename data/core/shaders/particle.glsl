// Soft round particles: fade where they meet geometry (depth copy) and toward their rim.
#ifdef VERTEX
layout(location = 0) in vec3 a_pos;
layout(location = 1) in vec2 a_corner;
layout(location = 2) in vec4 a_color;
uniform mat4 u_vp;
out vec2 v_corner;
out vec4 v_color;
out float v_z;
void main() {
    v_corner = a_corner;
    v_color = a_color;
    gl_Position = u_vp * vec4(a_pos, 1.0);
    v_z = gl_Position.w;
}
#endif
#ifdef FRAGMENT
in vec2 v_corner;
in vec4 v_color;
in float v_z;
uniform sampler2D u_depth;
uniform vec2 u_screen, u_near_far;
out vec4 o_color;
void main() {
    float r = dot(v_corner, v_corner);
    if (r > 1.0) discard;
    float d = texture(u_depth, gl_FragCoord.xy / u_screen).r * 2.0 - 1.0;
    float n = u_near_far.x, f = u_near_far.y;
    float scene_z = 2.0 * n * f / (f + n - d * (f - n));
    float soft = clamp((scene_z - v_z) * 8.0, 0.0, 1.0);
    o_color = vec4(v_color.rgb, v_color.a * (1.0 - r) * soft);
}
#endif
