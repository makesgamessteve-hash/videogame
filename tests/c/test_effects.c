#include "utest.h"
#include "helpers.h"
#include "render/particles.h"
#include "render/voxel.h"
#include "render/render.h"
#include <math.h>
#include <string.h>

UTEST(particles, presets_and_lifecycle) {
    bs_particles ps;
    bs_particles_init(&ps, 0);
    ASSERT_EQ(BS_PK_SMOKE, bs_particles_kind("smoke"));
    ASSERT_EQ(-1, bs_particles_kind("lava"));
    for (int k = 0; k < BS_PK_COUNT; k++) ASSERT_EQ(10, bs_particles_emit(&ps, k, bs_v3(0, 0, 0), 10, 0.1f, NULL));
    ps.wind = bs_v3(1, 0, 0);
    float y0 = ps.p[0].pos.y;
    bs_particles_update(&ps, 0.1f);
    ASSERT_GT(ps.p[0].pos.y, y0); /* fire rises */
    float c[4], size;
    for (int i = 0; i < ps.count; i++) {
        bs_particle_look(&ps.p[i], c, &size);
        ASSERT_GE(c[3], 0.0f);
        ASSERT_GT(size, 0.0f);
    }
    for (int i = 0; i < 100; i++) bs_particles_update(&ps, 0.1f);
    ASSERT_EQ(0, ps.count); /* everything died */
    float tint[4] = {1, 0, 0, 1};
    ASSERT_EQ(BS_MAX_PARTICLES, bs_particles_emit(&ps, BS_PK_SMOKE, bs_v3(0, 0, 0), BS_MAX_PARTICLES + 5, 0, tint));
    ASSERT_EQ(0.0f, ps.p[0].color[1]);
    for (int i = 0; i < 40; i++) bs_particles_update(&ps, 0.1f); /* smoke grows; sizes stay positive */
    bs_particles_init(&ps, 3);
    bs_particles_emit(&ps, BS_PK_SMOKE, bs_v3(0, 0, 0), 1, 0, NULL);
    ps.p[0].grow = -10;
    bs_particles_update(&ps, 0.1f);
    ASSERT_GT(ps.p[0].size, 0.0f);
}

UTEST(particles, deterministic) {
    bs_particles a, b;
    bs_particles_init(&a, 99);
    bs_particles_init(&b, 99);
    bs_particles_emit(&a, BS_PK_MAGIC, bs_v3(1, 2, 3), 50, 0.5f, NULL);
    bs_particles_emit(&b, BS_PK_MAGIC, bs_v3(1, 2, 3), 50, 0.5f, NULL);
    ASSERT_TRUE(memcmp(a.p, b.p, sizeof(bs_particle) * 50) == 0);
}

/* minimal .vox writer for tests */
static size_t put32(unsigned char *p, unsigned v) { p[0] = v; p[1] = v >> 8; p[2] = v >> 16; p[3] = v >> 24; return 4; }
static size_t chunk(unsigned char *p, const char *id, const unsigned char *c, unsigned n, unsigned children) {
    memcpy(p, id, 4);
    put32(p + 4, n);
    put32(p + 8, children);
    memcpy(p + 12, c, n);
    return 12 + n;
}
static size_t make_vox(unsigned char *buf, int with_rgba, int frames, int n_vox, const unsigned char (*vox)[4]) {
    size_t o = 0;
    memcpy(buf, "VOX ", 4); o += 4;
    o += put32(buf + o, 150);
    o += chunk(buf + o, "MAIN", NULL, 0, 0);
    for (int f = 0; f < frames; f++) {
        unsigned char size[12], xyzi[4 + 4 * 16];
        put32(size, 2); put32(size + 4, 2); put32(size + 8, 2);
        o += chunk(buf + o, "SIZE", size, 12, 0);
        put32(xyzi, (unsigned)n_vox);
        memcpy(xyzi + 4, vox, (size_t)n_vox * 4);
        o += chunk(buf + o, "XYZI", xyzi, 4 + 4 * (unsigned)n_vox, 0);
    }
    unsigned char note[4] = {0};
    o += chunk(buf + o, "NOTE", note, 4, 0); /* unknown chunk: skipped */
    if (with_rgba) {
        unsigned char rgba[1024];
        for (int i = 0; i < 256; i++) { rgba[i * 4] = 200; rgba[i * 4 + 1] = 10; rgba[i * 4 + 2] = 20; rgba[i * 4 + 3] = 255; }
        o += chunk(buf + o, "RGBA", rgba, 1024, 0);
    }
    return o;
}

UTEST(voxel, parse_and_mesh_solid_cube) {
    unsigned char vox[8][4], buf[4096];
    for (int i = 0; i < 8; i++) { vox[i][0] = i & 1; vox[i][1] = i >> 1 & 1; vox[i][2] = i >> 2; vox[i][3] = 1; }
    size_t n = make_vox(buf, 1, 2, 8, (const unsigned char (*)[4])vox);
    char err[64] = "";
    bs_vox *v = bs_vox_parse(buf, n, err, sizeof err);
    ASSERT_TRUE(v != NULL);
    ASSERT_EQ(2, v->nframes);
    ASSERT_EQ(0xC80A14FFu, v->palette[0]);
    bs_mesh *m = bs_vox_mesh(&v->frames[0]);
    ASSERT_EQ(24, m->nverts);   /* 6 merged faces x 4 corners */
    ASSERT_EQ(36, m->nindices);
    for (int i = 0; i < m->nverts; i++) ASSERT_GE(m->verts[i * 8 + 1], 0.0f); /* pivot at the bottom */
    bs_mesh_free(m);
    bs_texture *pal = bs_vox_palette_texture(v);
    ASSERT_EQ(256, pal->w);
    ASSERT_GT(bs_texture_get(pal, 0, 3) >> 24, bs_texture_get(pal, 0, 0) >> 24); /* row 3 brighter than row 0 */
    bs_texture_free(pal);
    bs_vox_free(v);
}

UTEST(voxel, ao_and_shapes) {
    bs_vox *v = bs_vox_new(4, 4, 4, 1);
    bs_vox_frame *f = &v->frames[0];
    ASSERT_TRUE(bs_vox_mesh(f) == NULL); /* empty */
    bs_vox_set(f, 0, 0, 0, 3);
    bs_vox_set(f, 1, 0, 0, 3);
    bs_vox_set(f, 1, 1, 0, 3);
    bs_vox_set(f, 1, 1, 1, 5); /* different colour: separate faces */
    bs_vox_set(f, 9, 9, 9, 1); /* outside: ignored */
    ASSERT_EQ(0, bs_vox_get(f, -1, 0, 0));
    bs_mesh *m = bs_vox_mesh(f);
    ASSERT_GT(m->nverts, 24);
    int dark = 0;
    for (int i = 0; i < m->nverts; i++) if (m->verts[i * 8 + 7] < 0.75f) dark++; /* some corners occluded */
    ASSERT_GT(dark, 0);
    bs_mesh_free(m);
    bs_vox_free(v);
    bs_vox_free(NULL);
}

UTEST(voxel, rejects_bad_files) {
    char err[64];
    ASSERT_TRUE(bs_vox_parse("nope", 4, err, sizeof err) == NULL);
    ASSERT_STREQ("not a .vox file", err);
    unsigned char vox[1][4] = {{0, 0, 0, 1}}, buf[4096];
    size_t n = make_vox(buf, 0, 1, 1, (const unsigned char (*)[4])vox);
    bs_vox *v = bs_vox_parse(buf, n, NULL, 0); /* no RGBA: default palette */
    ASSERT_TRUE(v != NULL);
    bs_vox_free(v);
    ASSERT_TRUE(bs_vox_parse(buf, n - 30, err, sizeof err) == NULL); /* truncated inside XYZI */
    buf[51] = 0x7F; /* XYZI content size larger than the file */
    ASSERT_TRUE(bs_vox_parse(buf, n, err, sizeof err) == NULL);
    ASSERT_STREQ("chunk exceeds file", err);
    unsigned char only[64];
    size_t o = 0;
    memcpy(only, "VOX ", 4); o += 4; o += put32(only + o, 150);
    ASSERT_TRUE(bs_vox_parse(only, o, err, sizeof err) == NULL);
    ASSERT_STREQ("no voxel data", err);
    unsigned char badsize[12] = {0};
    o = 8 + chunk(only + 8, "SIZE", badsize, 12, 0);
    ASSERT_TRUE(bs_vox_parse(only, o, err, sizeof err) == NULL);
    ASSERT_STREQ("bad SIZE", err);
    unsigned char xyzi[4];
    put32(xyzi, 1000);
    o = 8 + chunk(only + 8, "XYZI", xyzi, 4, 0);
    ASSERT_TRUE(bs_vox_parse(only, o, err, sizeof err) == NULL); /* XYZI before SIZE */
    unsigned char rgba[8] = {0};
    o = 8 + chunk(only + 8, "RGBA", rgba, 8, 0);
    ASSERT_TRUE(bs_vox_parse(only, o, err, sizeof err) == NULL);
    ASSERT_STREQ("bad RGBA", err);
}

UTEST(scene, sky_billboard_sun) {
    bs_scene s;
    bs_scene_init(&s);
    bs_scene_sky(&s, 12, 0);
    ASSERT_LT(s.light_dir.y, -0.5f); /* noon sun from above */
    float day = s.light_color.x;
    bs_scene_sky(&s, 0, 0);
    ASSERT_LT(s.light_color.x, day); /* moonlight is dimmer */
    bs_scene_sky(&s, 0, 1);
    bs_mat4 placed = bs_m4_mul(bs_m4_translate(bs_v3(1, 0, 0)), bs_m4_scale(bs_v3(2, 2, 2)));
    bs_mat4 bb = bs_billboard_model(&placed, bs_v3(1, 0, 5));
    bs_vec3 front = bs_m4_mul_point(bb, bs_v3(0, 0, 1));
    ASSERT_NEAR(1.0f, front.x, 1e-4f); /* faces the eye */
    ASSERT_GT(front.z, 1.0f);
    bs_mat4 vp = bs_sun_matrix(bs_v3(0, -1, 0), bs_v3(0, 0, 0), 5);
    bs_vec3 c = bs_m4_mul_point(vp, bs_v3(4, 0, 0));
    ASSERT_NEAR(0.8f, fabsf(c.x) + fabsf(c.y), 1e-3f);
    bs_mat4 vp2 = bs_sun_matrix(bs_v3(0.3f, -0.9f, 0), bs_v3(0, 0, 0), 5);
    ASSERT_NE(0, memcmp(vp.m, vp2.m, sizeof vp.m));
    bs_water w = {0};
    for (int i = 0; i < BS_MAX_WATER; i++) ASSERT_EQ(i, bs_scene_water(&s, &w));
    ASSERT_EQ(-1, bs_scene_water(&s, &w));
    bs_scene_free(&s);
}
