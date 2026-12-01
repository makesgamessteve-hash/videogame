#ifndef KITE_VEC3_H
#define KITE_VEC3_H
#include "render/texture.h"
/* The KITE-32 vector chip: flat-shaded triangle meshes with a z-buffer, 3D lines and points, for
   space and flight games. x is right, y is up, z is forward; angles are radians. A rotation by
   (yaw, pitch, roll) turns around y, then x, then z. Faces are counter-clockwise seen from outside. */
#define V3_MAX_MESHES 64
#define V3_MAX_INST 512
#define V3_MAX_PRIMS 2048

typedef struct { float *v; int nv, cv; int *f; int nf, cf; } v3_mesh;    /* f: a, b, c, colour */
typedef struct { int mesh; float m[9], p[3], s; } v3_inst;
typedef struct { float a[3], b[3]; unsigned c; int line; } v3_prim;       /* line or point (b unused) */

typedef struct {
    v3_mesh mesh[V3_MAX_MESHES];
    int nmesh;
    float cam[3], rot[9], fov;          /* rot columns: right, up, forward */
    float light[3];
    v3_inst inst[V3_MAX_INST];
    int ninst;
    v3_prim prim[V3_MAX_PRIMS];
    int nprim;
    int vx, vy, vw, vh;
    float *zbuf;
    int zw, zh;
} kite_v3;

void  v3_init(kite_v3 *v);
void  v3_free(kite_v3 *v);
void  v3_rotation(float yaw, float pitch, float roll, float out[9]);
int   v3_new_mesh(kite_v3 *v);                                /* -1 when full */
int   v3_vert(kite_v3 *v, int mesh, float x, float y, float z); /* index of the vertex, -1 on bad mesh */
int   v3_face(kite_v3 *v, int mesh, int a, int b, int c, int colour);
void  v3_camera(kite_v3 *v, float x, float y, float z, float yaw, float pitch, float roll);
void  v3_draw(kite_v3 *v, int mesh, float x, float y, float z, float yaw, float pitch, float roll, float scale);
void  v3_line(kite_v3 *v, const float a[3], const float b[3], unsigned c);
void  v3_point(kite_v3 *v, const float a[3], unsigned c);
/* Screen position of a world point; returns 0 when it is behind the camera or off the view. */
int   v3_project(const kite_v3 *v, const bs_texture *screen, const float p[3], float *sx, float *sy);
/* Draw everything queued (palette maps colour numbers to RGBA), then clear the queue. */
void  v3_render(kite_v3 *v, bs_texture *screen, const unsigned *palette, int npal, int wire);
#endif
