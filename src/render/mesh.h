#ifndef BS_MESH_H
#define BS_MESH_H
/* CPU-side triangle mesh; vertex = position(3) normal(3) uv(2). The renderer uploads it
   to the GPU lazily on first draw, so meshes can be built without a GL context. */
#define BS_VERTEX_FLOATS 8

typedef struct bs_mesh {
    float *verts;
    unsigned *indices;
    int nverts, nindices;
    unsigned vao, vbo, ibo; /* GPU handles, 0 until uploaded */
} bs_mesh;

bs_mesh *bs_mesh_create(const float *verts, int nverts, const unsigned *idx, int nidx);
bs_mesh *bs_mesh_cube(float half);
void bs_mesh_free(bs_mesh *m);
#endif
