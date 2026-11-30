#include "core/userfs.h"
#include "core/save.h"
#include <SDL3/SDL.h>
#include <stdlib.h>

static char g_root[1024];

void bs_userfs_set_root(const char *dir) {
    g_root[0] = 0;
    if (dir) SDL_strlcpy(g_root, dir, sizeof g_root);
}

const char *bs_userfs_root(void) { return g_root; }

int bs_userfs_path_ok(const char *p) {
    size_t n = SDL_strlen(p);
    if (!n || n > 128 || p[0] == '/' || p[n - 1] == '/' || SDL_strstr(p, "..") || SDL_strstr(p, "//")) return 0;
    for (; *p; p++)
        if (!((*p >= 'a' && *p <= 'z') || (*p >= '0' && *p <= '9') || SDL_strchr("_-./", *p))) return 0;
    return 1;
}

static int full(const char *path, char *out, size_t n) {
    if (!g_root[0] || !bs_userfs_path_ok(path)) return -1;
    SDL_snprintf(out, n, "%s/%s", g_root, path);
    return 0;
}

int bs_userfs_write(const char *path, const void *data, size_t len) {
    char f[1200];
    if (full(path, f, sizeof f)) return -1;
    char dir[1200];
    SDL_strlcpy(dir, f, sizeof dir);
    *SDL_strrchr(dir, '/') = 0;
    SDL_CreateDirectory(dir);
    if (!SDL_SaveFile(f, data, len)) return -1;
    bs_save_flush();
    return 0;
}

char *bs_userfs_read(const char *path, size_t *len) {
    char f[1200];
    if (full(path, f, sizeof f)) return NULL;
    return SDL_LoadFile(f, len);
}

static int cmp(const void *a, const void *b) { return SDL_strcmp(*(char *const *)a, *(char *const *)b); }

char *bs_userfs_list(const char *dir) {
    char f[1200];
    if (dir[0] ? full(dir, f, sizeof f) : (g_root[0] ? (SDL_strlcpy(f, g_root, sizeof f), 0) : -1)) return NULL;
    int n = 0;
    char **names = SDL_GlobDirectory(f, "*", 0, &n);
    if (!names) return NULL;
    qsort(names, (size_t)n, sizeof *names, cmp);
    size_t total = 1;
    for (int i = 0; i < n; i++) total += SDL_strlen(names[i]) + 1;
    char *out = SDL_malloc(total);
    out[0] = 0;
    for (int i = 0; i < n; i++) {
        if (i) SDL_strlcat(out, "\n", total);
        SDL_strlcat(out, names[i], total);
    }
    SDL_free(names);
    return out;
}

int bs_userfs_remove(const char *path) {
    char f[1200];
    if (full(path, f, sizeof f) || !SDL_GetPathInfo(f, NULL)) return -1;
    return SDL_RemovePath(f) ? 0 : -1;
}
