#include "core/save.h"
#include <SDL3/SDL.h>

static char g_dir[1024];
static void (*g_flush)(void);

void bs_save_set_dir(const char *dir) {
    g_dir[0] = 0;
    if (dir) {
        SDL_strlcpy(g_dir, dir, sizeof g_dir);
        SDL_CreateDirectory(g_dir);
    }
}

const char *bs_save_dir(void) { return g_dir; }
void bs_save_set_flush(void (*flush)(void)) { g_flush = flush; }
void bs_save_flush(void) { if (g_flush) g_flush(); }

int bs_save_name_ok(const char *n) {
    size_t len = SDL_strlen(n);
    if (len == 0 || len > 64) return 0;
    for (; *n; n++)
        if (!((*n >= 'a' && *n <= 'z') || (*n >= '0' && *n <= '9') || *n == '_' || *n == '-')) return 0;
    return 1;
}

static int path_for(const char *name, char *out, size_t sz) {
    if (!g_dir[0] || !bs_save_name_ok(name)) return -1;
    SDL_snprintf(out, sz, "%s/%s.json", g_dir, name);
    return 0;
}

int bs_save_write(const char *name, const void *data, size_t len) {
    char path[1200], tmp[1210];
    if (path_for(name, path, sizeof path) != 0) return -1;
    /* write-then-rename so a crash never leaves a half-written save */
    SDL_snprintf(tmp, sizeof tmp, "%s.tmp", path);
    if (!SDL_SaveFile(tmp, data, len)) return -1;
    SDL_RemovePath(path);
    if (!SDL_RenamePath(tmp, path)) return -1;
    if (g_flush) g_flush();
    return 0;
}

char *bs_save_read(const char *name, size_t *len) {
    char path[1200];
    if (path_for(name, path, sizeof path) != 0) return NULL;
    return SDL_LoadFile(path, len);
}

int bs_save_remove(const char *name) {
    char path[1200];
    if (path_for(name, path, sizeof path) != 0 || !SDL_GetPathInfo(path, NULL)) return -1;
    return SDL_RemovePath(path) ? 0 : -1;
}
