#include "core/mathx.h"
#include <math.h>

bs_vec3 bs_v3(float x, float y, float z) { bs_vec3 v = {x, y, z}; return v; }
bs_vec3 bs_v3_add(bs_vec3 a, bs_vec3 b) { return bs_v3(a.x + b.x, a.y + b.y, a.z + b.z); }
bs_vec3 bs_v3_sub(bs_vec3 a, bs_vec3 b) { return bs_v3(a.x - b.x, a.y - b.y, a.z - b.z); }
bs_vec3 bs_v3_scale(bs_vec3 a, float s) { return bs_v3(a.x * s, a.y * s, a.z * s); }
float bs_v3_dot(bs_vec3 a, bs_vec3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
bs_vec3 bs_v3_cross(bs_vec3 a, bs_vec3 b) {
    return bs_v3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x);
}
float bs_v3_len(bs_vec3 a) { return sqrtf(bs_v3_dot(a, a)); }
bs_vec3 bs_v3_norm(bs_vec3 a) {
    float l = bs_v3_len(a);
    return l > 0 ? bs_v3_scale(a, 1.0f / l) : a;
}

bs_mat4 bs_m4_identity(void) {
    bs_mat4 r = {{1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1}};
    return r;
}

bs_mat4 bs_m4_mul(bs_mat4 a, bs_mat4 b) {
    bs_mat4 r;
    for (int c = 0; c < 4; c++)
        for (int row = 0; row < 4; row++) {
            float s = 0;
            for (int k = 0; k < 4; k++) s += a.m[k * 4 + row] * b.m[c * 4 + k];
            r.m[c * 4 + row] = s;
        }
    return r;
}

bs_mat4 bs_m4_translate(bs_vec3 t) {
    bs_mat4 r = bs_m4_identity();
    r.m[12] = t.x; r.m[13] = t.y; r.m[14] = t.z;
    return r;
}

bs_mat4 bs_m4_scale(bs_vec3 s) {
    bs_mat4 r = bs_m4_identity();
    r.m[0] = s.x; r.m[5] = s.y; r.m[10] = s.z;
    return r;
}

bs_mat4 bs_m4_rotate(bs_vec3 axis, float a) {
    bs_vec3 n = bs_v3_norm(axis);
    float c = cosf(a), s = sinf(a), t = 1 - c;
    bs_mat4 r = bs_m4_identity();
    r.m[0] = t * n.x * n.x + c;       r.m[4] = t * n.x * n.y - s * n.z; r.m[8]  = t * n.x * n.z + s * n.y;
    r.m[1] = t * n.x * n.y + s * n.z; r.m[5] = t * n.y * n.y + c;       r.m[9]  = t * n.y * n.z - s * n.x;
    r.m[2] = t * n.x * n.z - s * n.y; r.m[6] = t * n.y * n.z + s * n.x; r.m[10] = t * n.z * n.z + c;
    return r;
}

bs_mat4 bs_m4_perspective(float fovy, float aspect, float zn, float zf) {
    bs_mat4 r = {{0}};
    float f = 1.0f / tanf(fovy * 0.5f);
    r.m[0] = f / aspect;
    r.m[5] = f;
    r.m[10] = (zf + zn) / (zn - zf);
    r.m[11] = -1;
    r.m[14] = 2 * zf * zn / (zn - zf);
    return r;
}

bs_mat4 bs_m4_look_at(bs_vec3 eye, bs_vec3 target, bs_vec3 up) {
    bs_vec3 f = bs_v3_norm(bs_v3_sub(target, eye));
    bs_vec3 s = bs_v3_norm(bs_v3_cross(f, up));
    bs_vec3 u = bs_v3_cross(s, f);
    bs_mat4 r = bs_m4_identity();
    r.m[0] = s.x; r.m[4] = s.y; r.m[8] = s.z;
    r.m[1] = u.x; r.m[5] = u.y; r.m[9] = u.z;
    r.m[2] = -f.x; r.m[6] = -f.y; r.m[10] = -f.z;
    r.m[12] = -bs_v3_dot(s, eye);
    r.m[13] = -bs_v3_dot(u, eye);
    r.m[14] = bs_v3_dot(f, eye);
    return r;
}

bs_vec3 bs_m4_mul_point(bs_mat4 m, bs_vec3 p) {
    float x = m.m[0] * p.x + m.m[4] * p.y + m.m[8] * p.z + m.m[12];
    float y = m.m[1] * p.x + m.m[5] * p.y + m.m[9] * p.z + m.m[13];
    float z = m.m[2] * p.x + m.m[6] * p.y + m.m[10] * p.z + m.m[14];
    float w = m.m[3] * p.x + m.m[7] * p.y + m.m[11] * p.z + m.m[15];
    return w != 0 ? bs_v3(x / w, y / w, z / w) : bs_v3(x, y, z);
}
