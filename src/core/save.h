#ifndef BS_SAVE_H
#define BS_SAVE_H
#include <stddef.h>
/* Named save files in one folder. Names are a trust boundary: [a-z0-9_-]{1,64} only. */
void bs_save_set_dir(const char *dir); /* NULL resets */
const char *bs_save_dir(void);
int  bs_save_name_ok(const char *name);
int  bs_save_write(const char *name, const void *data, size_t len); /* 0 ok */
char *bs_save_read(const char *name, size_t *len);                   /* SDL_free; NULL if missing/bad */
int  bs_save_remove(const char *name);
/* Called after every successful write (web: flush browser storage). */
void bs_save_set_flush(void (*flush)(void));
void bs_save_flush(void); /* run the flush hook, if any */
#endif
