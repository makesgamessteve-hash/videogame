#include "core/vfs.h"
#include <SDL3/SDL.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static char *g_mounts[BS_VFS_MAX_MOUNTS];
static int g_count;

void bs_vfs_reset(void) {
    for (int i = 0; i < g_count; i++) SDL_free(g_mounts[i]);
    g_count = 0;
}

int bs_vfs_mount(const char *dir) {
    if (g_count == BS_VFS_MAX_MOUNTS) return -1;
    g_mounts[g_count++] = SDL_strdup(dir);
    return 0;
}

int bs_vfs_mount_count(void) { return g_count; }

static int cmp_str(const void *a, const void *b) {
    return strcmp(*(char *const *)a, *(char *const *)b);
}

int bs_vfs_mount_mods(const char *mods_dir) {
    int n = 0, mounted = 0;
    char **names = SDL_GlobDirectory(mods_dir, "*", 0, &n);
    if (!names) return 0;
    qsort(names, (size_t)n, sizeof *names, cmp_str);
    for (int i = 0; i < n; i++) {
        char full[1024];
        SDL_PathInfo info;
        snprintf(full, sizeof full, "%s/%s", mods_dir, names[i]);
        if (SDL_GetPathInfo(full, &info) && info.type == SDL_PATHTYPE_DIRECTORY &&
            bs_vfs_mount(full) == 0)
            mounted++;
    }
    SDL_free(names);
    return mounted;
}

int bs_vfs_resolve(const char *path, char *out, size_t outsz) {
    if (strstr(path, "..")) return -1; /* never escape a mount */
    for (int i = g_count - 1; i >= 0; i--) {
        snprintf(out, outsz, "%s/%s", g_mounts[i], path);
        if (SDL_GetPathInfo(out, NULL)) return 0;
    }
    return -1;
}

void *bs_vfs_read(const char *path, size_t *size) {
    char real[1024];
    if (bs_vfs_resolve(path, real, sizeof real) != 0) return NULL;
    return SDL_LoadFile(real, size);
}

char *bs_vfs_list(const char *dir) {
    char **all = NULL;
    int nall = 0;
    if (SDL_strstr(dir, "..")) return NULL;
    for (int i = 0; i < g_count; i++) {
        char full[1024];
        int n = 0;
        SDL_snprintf(full, sizeof full, "%s/%s", g_mounts[i], dir);
        char **names = SDL_GlobDirectory(full, "*", 0, &n);
        if (!names) continue;
        all = SDL_realloc(all, sizeof *all * (size_t)(nall + n));
        for (int k = 0; k < n; k++) all[nall++] = SDL_strdup(names[k]);
        SDL_free(names);
    }
    qsort(all, (size_t)nall, sizeof *all, cmp_str);
    size_t total = 1;
    for (int i = 0; i < nall; i++) total += SDL_strlen(all[i]) + 1;
    char *out = SDL_malloc(total);
    out[0] = 0;
    for (int i = 0; i < nall; i++) {
        if (i == 0 || SDL_strcmp(all[i], all[i - 1]) != 0) {
            if (out[0]) SDL_strlcat(out, "\n", total);
            SDL_strlcat(out, all[i], total);
        }
    }
    for (int i = 0; i < nall; i++) SDL_free(all[i]);
    SDL_free(all);
    return out;
}
