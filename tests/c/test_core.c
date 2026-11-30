#include "utest.h"
#include "helpers.h"
#include "core/log.h"
#include "core/loop.h"
#include "core/mathx.h"
#include "core/vfs.h"
#include <string.h>

static char g_last[256];
static int g_last_lvl;
static void sink(bs_log_level lvl, const char *msg, void *ud) {
    g_last_lvl = lvl;
    SDL_strlcpy(g_last, msg, sizeof g_last);
    (*(int *)ud)++;
}

UTEST(log, sink_and_error_count) {
    int calls = 0, before = bs_log_error_count();
    bs_log_set_sink(sink, &calls);
    BS_INFO("hello %d", 7);
    ASSERT_STREQ("hello 7", g_last);
    ASSERT_EQ(BS_LOG_INFO, g_last_lvl);
    BS_ERROR("bad");
    BS_WARN("careful");
    ASSERT_EQ(3, calls);
    ASSERT_EQ(before + 1, bs_log_error_count());
    bs_log_set_sink(NULL, NULL);
    bs_log(BS_LOG_DEBUG, "to stderr");
}

UTEST(loop, fixed_steps) {
    bs_loop l;
    bs_loop_init(&l, 60);
    int total = 0;
    for (int i = 0; i < 100; i++) total += bs_loop_advance(&l, 0.01);
    ASSERT_EQ(60, total); /* one simulated second */
    ASSERT_EQ(0, bs_loop_advance(&l, -1));
    ASSERT_LT(bs_loop_alpha(&l), 1.0);
}

UTEST(loop, spiral_guard) {
    bs_loop l;
    bs_loop_init(&l, 60);
    ASSERT_EQ(5, bs_loop_advance(&l, 10.0));
    ASSERT_EQ(0.0, l.accum);
}

UTEST(math, vectors) {
    bs_vec3 a = bs_v3(1, 2, 3), b = bs_v3(4, 5, 6);
    ASSERT_EQ(32.0f, bs_v3_dot(a, b));
    bs_vec3 c = bs_v3_cross(bs_v3(1, 0, 0), bs_v3(0, 1, 0));
    ASSERT_EQ(1.0f, c.z);
    ASSERT_NEAR(1.0f, bs_v3_len(bs_v3_norm(b)), 1e-6f);
    bs_vec3 z = bs_v3_norm(bs_v3(0, 0, 0));
    ASSERT_EQ(0.0f, z.x);
    bs_vec3 d = bs_v3_sub(bs_v3_add(a, b), b);
    ASSERT_EQ(2.0f, d.y);
}

UTEST(math, matrices) {
    bs_mat4 t = bs_m4_translate(bs_v3(1, 2, 3));
    bs_vec3 p = bs_m4_mul_point(bs_m4_mul(t, bs_m4_scale(bs_v3(2, 2, 2))), bs_v3(1, 1, 1));
    ASSERT_NEAR(3.0f, p.x, 1e-6f);
    ASSERT_NEAR(5.0f, p.z, 1e-6f);
    bs_vec3 r = bs_m4_mul_point(bs_m4_rotate(bs_v3(0, 1, 0), 3.14159265f / 2), bs_v3(1, 0, 0));
    ASSERT_NEAR(-1.0f, r.z, 1e-5f);
    bs_mat4 v = bs_m4_look_at(bs_v3(0, 0, 5), bs_v3(0, 0, 0), bs_v3(0, 1, 0));
    bs_vec3 o = bs_m4_mul_point(v, bs_v3(0, 0, 0));
    ASSERT_NEAR(-5.0f, o.z, 1e-5f);
    bs_mat4 pr = bs_m4_perspective(1.0f, 16.0f / 9.0f, 0.1f, 100.0f);
    bs_vec3 nd = bs_m4_mul_point(pr, bs_v3(0, 0, -0.1f));
    ASSERT_NEAR(-1.0f, nd.z, 1e-4f);
    bs_mat4 zero = {{0}};
    bs_vec3 w0 = bs_m4_mul_point(zero, bs_v3(1, 1, 1));
    ASSERT_EQ(0.0f, w0.x);
    bs_mat4 id = bs_m4_mul(bs_m4_identity(), bs_m4_identity());
    ASSERT_EQ(1.0f, id.m[15]);
}

UTEST(vfs, override_order_and_mods) {
    char out[1024];
    size_t n = 0;
    bs_vfs_reset();
    ASSERT_EQ(0, bs_vfs_mount(FIX("a/core")));
    char *s = bs_vfs_read("file.txt", &n);
    ASSERT_TRUE(s && strncmp(s, "only in a", 9) == 0);
    SDL_free(s);
    bs_vfs_mount(FIX("b/core"));
    s = bs_vfs_read("file.txt", NULL);
    ASSERT_TRUE(strncmp(s, "from b", 6) == 0);
    SDL_free(s);
    ASSERT_EQ(2, bs_vfs_mount_mods(FIX("mods")));
    s = bs_vfs_read("file.txt", NULL);
    ASSERT_TRUE(strncmp(s, "second", 6) == 0); /* mods mount in sorted order; last wins */
    SDL_free(s);
    ASSERT_EQ(4, bs_vfs_mount_count());
    ASSERT_EQ(-1, bs_vfs_resolve("../a/core/file.txt", out, sizeof out));
    ASSERT_TRUE(bs_vfs_read("missing.txt", NULL) == NULL);
    ASSERT_EQ(0, bs_vfs_mount_mods(FIX("does-not-exist")));
    bs_vfs_reset();
    ASSERT_EQ(0, bs_vfs_mount_count());
}

UTEST(vfs, mount_limit) {
    bs_vfs_reset();
    for (int i = 0; i < BS_VFS_MAX_MOUNTS; i++) ASSERT_EQ(0, bs_vfs_mount("x"));
    ASSERT_EQ(-1, bs_vfs_mount("x"));
    bs_vfs_reset();
}
