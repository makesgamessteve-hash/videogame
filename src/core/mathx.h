#ifndef BS_MATHX_H
#define BS_MATHX_H
/* Minimal 3D math: column-major 4x4 matrices (OpenGL convention). */
typedef struct { float x, y, z; } bs_vec3;
typedef struct { float m[16]; } bs_mat4;

bs_vec3 bs_v3(float x, float y, float z);
bs_vec3 bs_v3_add(bs_vec3 a, bs_vec3 b);
bs_vec3 bs_v3_sub(bs_vec3 a, bs_vec3 b);
bs_vec3 bs_v3_scale(bs_vec3 a, float s);
float   bs_v3_dot(bs_vec3 a, bs_vec3 b);
bs_vec3 bs_v3_cross(bs_vec3 a, bs_vec3 b);
float   bs_v3_len(bs_vec3 a);
bs_vec3 bs_v3_norm(bs_vec3 a);

bs_mat4 bs_m4_identity(void);
bs_mat4 bs_m4_mul(bs_mat4 a, bs_mat4 b);
bs_mat4 bs_m4_translate(bs_vec3 t);
bs_mat4 bs_m4_scale(bs_vec3 s);
bs_mat4 bs_m4_rotate(bs_vec3 axis, float radians);
bs_mat4 bs_m4_perspective(float fovy_rad, float aspect, float znear, float zfar);
bs_mat4 bs_m4_look_at(bs_vec3 eye, bs_vec3 target, bs_vec3 up);
bs_vec3 bs_m4_mul_point(bs_mat4 m, bs_vec3 p);
#endif
