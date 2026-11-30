#ifndef BS_USERFS_H
#define BS_USERFS_H
#include <stddef.h>
/* The player's own files (cartridges they make), below one root folder. Paths are a trust
   boundary: only [a-z0-9_-.] segments separated by '/', no "..", no leading '/', max 128 chars. */
void  bs_userfs_set_root(const char *dir);
const char *bs_userfs_root(void);       /* "" when unset */
int   bs_userfs_path_ok(const char *path);
int   bs_userfs_write(const char *path, const void *data, size_t len); /* creates folders; 0 ok */
char *bs_userfs_read(const char *path, size_t *len);                   /* SDL_free */
/* Names in a folder, sorted, joined by '\n' (SDL_free). NULL if the folder doesn't exist. */
char *bs_userfs_list(const char *dir);
int   bs_userfs_remove(const char *path);
#endif
