#include "utest.h"
#include "helpers.h"
#include "core/save.h"
#include <string.h>

static int flushed;
static void flush(void) { flushed++; }

UTEST(save, names) {
    ASSERT_TRUE(bs_save_name_ok("slot_1-a"));
    ASSERT_FALSE(bs_save_name_ok(""));
    ASSERT_FALSE(bs_save_name_ok("../evil"));
    ASSERT_FALSE(bs_save_name_ok("Upper"));
    char long_name[70];
    memset(long_name, 'a', 69);
    long_name[69] = 0;
    ASSERT_FALSE(bs_save_name_ok(long_name));
}

UTEST(save, round_trip) {
    bs_save_set_dir(BS_SOURCE_DIR "/build/test_saves");
    bs_save_set_flush(flush);
    ASSERT_EQ(0, bs_save_write("slot1", "{\"a\":1}", 7));
    ASSERT_EQ(1, flushed);
    ASSERT_EQ(0, bs_save_write("slot1", "{\"a\":2}", 7)); /* overwrite */
    size_t n;
    char *d = bs_save_read("slot1", &n);
    ASSERT_EQ((size_t)7, n);
    ASSERT_TRUE(memcmp(d, "{\"a\":2}", 7) == 0);
    SDL_free(d);
    ASSERT_EQ(-1, bs_save_write("../evil", "x", 1));
    ASSERT_TRUE(bs_save_read("missing", &n) == NULL);
    ASSERT_TRUE(bs_save_read("Bad Name", &n) == NULL);
    ASSERT_EQ(0, bs_save_remove("slot1"));
    ASSERT_EQ(-1, bs_save_remove("slot1"));
    ASSERT_EQ(-1, bs_save_remove("../x"));
    ASSERT_TRUE(strstr(bs_save_dir(), "test_saves") != NULL);
    bs_save_set_flush(NULL);
}

UTEST(save, no_dir_or_unwritable) {
    bs_save_set_dir(NULL);
    ASSERT_EQ(-1, bs_save_write("a", "x", 1));
    bs_save_set_dir(BS_SOURCE_DIR "/README.md/not-a-dir");
    ASSERT_EQ(-1, bs_save_write("a", "x", 1));
    bs_save_set_dir(NULL);
}
