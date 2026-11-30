#include "utest.h"
#include "helpers.h"
#include "core/vfs.h"
#include "render/render.h"
#include <string.h>

UTEST(render, letterbox) {
    int o[4];
    bs_letterbox(1920, 1080, 480, 270, o);
    ASSERT_EQ(0, o[0]); ASSERT_EQ(0, o[1]); ASSERT_EQ(1920, o[2]); ASSERT_EQ(1080, o[3]);
    bs_letterbox(1000, 1000, 480, 270, o);
    ASSERT_EQ(1000, o[2]); ASSERT_EQ(562, o[3]); ASSERT_EQ(219, o[1]);
    bs_letterbox(2000, 500, 480, 270, o);
    ASSERT_EQ(500, o[3]); ASSERT_EQ(888, o[2]); ASSERT_EQ(556, o[0]);
}

UTEST(render, shader_compose) {
    char *v = bs_shader_compose("void main(){}", 0, 0);
    ASSERT_TRUE(strstr(v, "#version 330 core") == v);
    ASSERT_TRUE(strstr(v, "#define VERTEX") != NULL);
    SDL_free(v);
    char *f = bs_shader_compose("x", 1, 1);
    ASSERT_TRUE(strstr(f, "#version 300 es") == f);
    ASSERT_TRUE(strstr(f, "precision highp float") != NULL);
    ASSERT_TRUE(strstr(f, "#define FRAGMENT") != NULL);
    SDL_free(f);
}

UTEST(render, scene_list_grows) {
    bs_scene s;
    bs_scene_init(&s);
    bs_mesh *m = bs_mesh_cube(1);
    for (int i = 0; i < 100; i++) bs_scene_add(&s, m, bs_m4_identity(), 1, 0, 0);
    ASSERT_EQ(100, s.count);
    ASSERT_EQ(1.0f, s.items[99].color[0]);
    bs_scene_clear(&s);
    ASSERT_EQ(0, s.count);
    bs_mat4 p = bs_scene_proj(&s, 1.0f), v = bs_scene_view(&s);
    ASSERT_NE(0.0f, p.m[0]);
    ASSERT_NE(0.0f, v.m[0]);
    bs_scene_free(&s);
    bs_mesh_free(m);
    bs_mesh_free(NULL);
}

UTEST(render, cube_geometry) {
    bs_mesh *m = bs_mesh_cube(0.5f);
    ASSERT_EQ(24, m->nverts);
    ASSERT_EQ(36, m->nindices);
    for (int i = 0; i < m->nverts; i++)
        for (int a = 0; a < 3; a++) ASSERT_NEAR(0.5f, SDL_fabsf(m->verts[i * 8 + a]) , 0.5f + 1e-6f);
    /* every face is wound counter-clockwise when seen from outside */
    for (int t = 0; t < 12; t++) {
        float *p0 = &m->verts[m->indices[t * 3] * 8], *p1 = &m->verts[m->indices[t * 3 + 1] * 8],
              *p2 = &m->verts[m->indices[t * 3 + 2] * 8];
        bs_vec3 e1 = bs_v3(p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]);
        bs_vec3 e2 = bs_v3(p2[0] - p0[0], p2[1] - p0[1], p2[2] - p0[2]);
        bs_vec3 n = bs_v3_cross(e1, e2);
        ASSERT_GT(bs_v3_dot(n, bs_v3(p0[3], p0[4], p0[5])), 0.0f);
    }
    bs_mesh_free(m);
}

UTEST(render, gl_draws_lit_cube) {
    int es;
    if (!test_gl(&es)) { UTEST_SKIP("no GL"); }
    bs_vfs_reset();
    bs_vfs_mount(BS_SOURCE_DIR "/data/core");
    bs_renderer r;
    ASSERT_EQ(0, bs_render_init(&r, 48, 27, es));
    bs_scene s;
    bs_scene_init(&s);
    s.clear = bs_v3(0, 0, 1);
    s.eye = bs_v3(0, 0, 3);
    bs_mesh *m = bs_mesh_cube(0.5f);
    bs_scene_add(&s, m, bs_m4_identity(), 1, 0, 0);
    bs_render_frame(&r, &s, 64, 64);
    ASSERT_EQ(1, r.last_draws);
    ASSERT_EQ(0, s.count);
    unsigned char px[4];
    bs_render_read_pixel(&r, 24, 13, px); /* centre: red cube */
    ASSERT_GT(px[0], 10);
    ASSERT_LT(px[2], 10);
    bs_render_read_pixel(&r, 0, 0, px);   /* corner: blue clear colour */
    ASSERT_EQ(255, px[2]);
    bs_render_frame(&r, &s, 64, 64);      /* empty frame reuses uploaded mesh */
    ASSERT_EQ(0, r.last_draws);
    bs_mesh_free(m);
    bs_scene_free(&s);
    bs_render_shutdown(&r);
    bs_vfs_reset();
}

UTEST(render, gl_shader_errors) {
    int es;
    if (!test_gl(&es)) { UTEST_SKIP("no GL"); }
    char err[512] = "";
    ASSERT_EQ(0u, bs_shader_build("this is not glsl", es, err, sizeof err));
    ASSERT_NE(0, (int)strlen(err));
    /* compiles per stage but fails to link: the vertex stage has no main() */
    const char *bad_link =
        "#ifdef VERTEX\nvoid not_main(){}\n#endif\n"
        "#ifdef FRAGMENT\nout vec4 o; void main(){o=vec4(1.0);}\n#endif\n";
    err[0] = 0;
    ASSERT_EQ(0u, bs_shader_build(bad_link, es, err, sizeof err));
    const char *frag_only_bad = "#ifdef FRAGMENT\nnope\n#endif\nvoid main(){gl_Position=vec4(0.0);}\n";
    ASSERT_EQ(0u, bs_shader_build(frag_only_bad, es, err, sizeof err));
    bs_vfs_reset(); /* no data mounted: lit shader missing */
    bs_renderer r;
    ASSERT_EQ(-1, bs_render_init(&r, 8, 8, es));
}

UTEST(render, gl_incomplete_framebuffer) {
    int es;
    if (!test_gl(&es)) { UTEST_SKIP("no GL"); }
    bs_vfs_reset();
    bs_vfs_mount(BS_SOURCE_DIR "/data/core");
    bs_renderer r;
    ASSERT_EQ(-1, bs_render_init(&r, 0, 0, es)); /* zero-size attachments are incomplete */
    bs_vfs_reset();
}
