#ifndef BS_VFS_H
#define BS_VFS_H
#include <stddef.h>
/* Virtual file system: a stack of directory mounts. Later mounts override earlier ones,
   so mods/ layered on top of data/core replace files by path. */
#define BS_VFS_MAX_MOUNTS 32

void bs_vfs_reset(void);
int  bs_vfs_mount(const char *dir);            /* 0 on success, -1 if full */
int  bs_vfs_mount_mods(const char *mods_dir);  /* mounts each subfolder (sorted); returns count */
int  bs_vfs_mount_count(void);
/* Resolve a relative path to the real path of the winning mount; returns 0 if found. */
int  bs_vfs_resolve(const char *path, char *out, size_t outsz);
/* Reads a whole file (NUL-terminated). Caller frees with SDL_free. NULL if missing. */
void *bs_vfs_read(const char *path, size_t *size);
/* Sorted, de-duplicated names inside a folder across all mounts, joined by '\n' (SDL_free). */
char *bs_vfs_list(const char *dir);
#endif
