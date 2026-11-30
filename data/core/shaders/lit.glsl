// Main surface shader. Variants: DEPTH_ONLY (pre-pass / sun shadow), CUBE_DEPTH (point-light shadow).
// Lighting: GGX specular + Lambert diffuse, sun shadow (PCF), one point-light cube shadow,
// SSAO on ambient, height fog, ACES tone mapping. Everything is two-sided.
#ifdef VERTEX
layout(location = 0) in vec3 a_pos;
layout(location = 1) in vec3 a_normal;
layout(location = 2) in vec2 a_uv;
uniform mat4 u_mvp;
uniform mat4 u_model;
uniform vec4 u_uvrect;
out vec3 v_normal;
out vec3 v_world;
out vec2 v_uv;
invariant gl_Position;
void main() {
    v_normal = transpose(inverse(mat3(u_model))) * a_normal;
    v_world = (u_model * vec4(a_pos, 1.0)).xyz;
    v_uv = u_uvrect.xy + a_uv * u_uvrect.zw;
    gl_Position = u_mvp * vec4(a_pos, 1.0);
}
#endif

#ifdef FRAGMENT
#define MAX_LIGHTS 8
#define F_ALPHA_TEST 2
#define F_UNLIT 8
in vec3 v_normal;
in vec3 v_world;
in vec2 v_uv;
uniform sampler2D u_tex;
uniform vec4 u_color;
uniform int u_flags;

#ifdef DEPTH_ONLY
uniform vec3 u_cube_light;
uniform float u_cube_far;
void main() {
    if ((u_flags & F_ALPHA_TEST) != 0 && texture(u_tex, v_uv).a * u_color.a < 0.5) discard;
#ifdef CUBE_DEPTH
    gl_FragDepth = length(v_world - u_cube_light) / u_cube_far;
#endif
}
#else
uniform float u_rough, u_metal, u_emissive;
uniform vec3 u_light_dir, u_light_color, u_ambient, u_eye;
uniform int u_nlights;
uniform vec3 u_lpos[MAX_LIGHTS];
uniform vec3 u_lcolor[MAX_LIGHTS];
uniform float u_lrange[MAX_LIGHTS];
uniform mat4 u_sun_vp;
uniform sampler2DShadow u_sun_shadow;
uniform samplerCubeShadow u_cube_shadow;
uniform vec3 u_cube_light;
uniform float u_cube_far;
uniform int u_has_cube;
uniform sampler2D u_ao;
uniform int u_has_ao;
uniform vec2 u_screen;
uniform vec3 u_fog_color;
uniform float u_fog_density, u_fog_height;
out vec4 o_color;

const float PI = 3.14159265;

vec3 brdf(vec3 n, vec3 v, vec3 l, vec3 albedo, float rough, float metal) {
    vec3 h = normalize(l + v);
    float nl = max(dot(n, l), 0.0), nv = max(dot(n, v), 1e-3), nh = max(dot(n, h), 0.0);
    float a = rough * rough, a2 = a * a;
    float d = a2 / (PI * pow(nh * nh * (a2 - 1.0) + 1.0, 2.0));
    float k = (rough + 1.0) * (rough + 1.0) / 8.0;
    float g = nv / (nv * (1.0 - k) + k) * nl / (nl * (1.0 - k) + k);
    vec3 f0 = mix(vec3(0.04), albedo, metal);
    vec3 f = f0 + (1.0 - f0) * pow(1.0 - max(dot(h, v), 0.0), 5.0);
    vec3 spec = d * g * f / (4.0 * nv * nl + 1e-4);
    vec3 diff = (1.0 - f) * (1.0 - metal) * albedo / PI;
    return (diff + spec) * nl * PI;
}

float sun_visibility(vec3 n) {
    vec4 p = u_sun_vp * vec4(v_world + n * 0.02, 1.0);
    vec3 c = p.xyz / p.w * 0.5 + 0.5;
    if (c.x < 0.0 || c.x > 1.0 || c.y < 0.0 || c.y > 1.0 || c.z > 1.0) return 1.0;
    vec2 texel = 1.0 / vec2(textureSize(u_sun_shadow, 0));
    float s = 0.0;
    for (int y = -1; y <= 1; y++)
        for (int x = -1; x <= 1; x++) s += texture(u_sun_shadow, vec3(c.xy + vec2(x, y) * texel, c.z - 0.0015));
    return s / 9.0;
}

float cube_visibility(vec3 n) {
    vec3 d = v_world + n * 0.03 - u_cube_light;
    return texture(u_cube_shadow, vec4(d, length(d) / u_cube_far - 0.004));
}

vec3 aces(vec3 x) {
    return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
}

void main() {
    vec4 tex = texture(u_tex, v_uv) * u_color;
    if ((u_flags & F_ALPHA_TEST) != 0 && tex.a < 0.5) discard;
    vec3 albedo = pow(tex.rgb, vec3(2.2));
    vec3 c;
    if ((u_flags & F_UNLIT) != 0) {
        c = albedo * (1.0 + u_emissive);
    } else {
        vec3 n = normalize(v_normal);
        vec3 v = normalize(u_eye - v_world);
        if (!gl_FrontFacing) n = -n;
        float ao = u_has_ao != 0 ? texture(u_ao, gl_FragCoord.xy / u_screen).r : 1.0;
        float hemi = 0.6 + 0.4 * n.y; // more sky light from above
        c = albedo * u_ambient * hemi * ao;
        c += brdf(n, v, -normalize(u_light_dir), albedo, u_rough, u_metal) * u_light_color * sun_visibility(n);
        for (int i = 0; i < MAX_LIGHTS; i++) {
            if (i >= u_nlights) break;
            vec3 d = u_lpos[i] - v_world;
            float dist = length(d);
            float att = clamp(1.0 - dist / u_lrange[i], 0.0, 1.0);
            att *= att;
            if (u_has_cube != 0 && u_lpos[i] == u_cube_light) att *= cube_visibility(n);
            c += brdf(n, v, d / dist, albedo, u_rough, u_metal) * u_lcolor[i] * att;
        }
        c += albedo * u_emissive;
    }
    // height fog: denser near the ground, thicker with distance
    float dist = length(v_world - u_eye);
    float fog = 1.0 - exp(-u_fog_density * dist * exp(-max(v_world.y, 0.0) / max(u_fog_height, 0.01)));
    c = mix(c, u_fog_color, clamp(fog, 0.0, 1.0));
    o_color = vec4(pow(aces(c), vec3(1.0 / 2.2)), 1.0);
}
#endif
#endif
