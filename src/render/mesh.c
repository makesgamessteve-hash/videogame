#include "render/mesh.h"
#include "render/render.h"
#include <SDL3/SDL.h>

bs_mesh *bs_mesh_create(const float *verts, int nverts, const unsigned *idx, int nidx) {
    bs_mesh *m = SDL_calloc(1, sizeof *m);
    size_t vb = sizeof(float) * BS_VERTEX_FLOATS * (size_t)nverts, ib = sizeof(unsigned) * (size_t)nidx;
    m->verts = SDL_malloc(vb);
    m->indices = SDL_malloc(ib);
    SDL_memcpy(m->verts, verts, vb);
    SDL_memcpy(m->indices, idx, ib);
    m->nverts = nverts;
    m->nindices = nidx;
    return m;
}

bs_mesh *bs_mesh_cube(float h) {
    static const float n[6][3] = {{1,0,0},{-1,0,0},{0,1,0},{0,-1,0},{0,0,1},{0,0,-1}};
    float v[24 * BS_VERTEX_FLOATS];
    unsigned idx[36];
    for (int f = 0; f < 6; f++) {
        /* two tangent axes spanning the face */
        float u[3] = {n[f][1], n[f][2], n[f][0]};
        float w[3] = {n[f][1] * u[2] - n[f][2] * u[1], n[f][2] * u[0] - n[f][0] * u[2],
                      n[f][0] * u[1] - n[f][1] * u[0]};
        static const float c[4][2] = {{-1,-1},{1,-1},{1,1},{-1,1}};
        for (int k = 0; k < 4; k++) {
            float *p = &v[(f * 4 + k) * BS_VERTEX_FLOATS];
            for (int a = 0; a < 3; a++) {
                p[a] = h * (n[f][a] + c[k][0] * u[a] + c[k][1] * w[a]);
                p[3 + a] = n[f][a];
            }
            p[6] = (c[k][0] + 1) * 0.5f;
            p[7] = (c[k][1] + 1) * 0.5f;
        }
        static const unsigned q[6] = {0, 1, 2, 0, 2, 3};
        for (int k = 0; k < 6; k++) idx[f * 6 + k] = (unsigned)f * 4 + q[k];
    }
    return bs_mesh_create(v, 24, idx, 36);
}

void bs_mesh_free(bs_mesh *m) {
    if (!m) return;
    bs_render_release_mesh(m);
    SDL_free(m->verts);
    SDL_free(m->indices);
    SDL_free(m);
}
