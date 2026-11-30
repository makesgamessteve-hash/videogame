#ifndef BS_IMAGE_H
#define BS_IMAGE_H
#include <stddef.h>
/* PNG decode/encode (stb). Pixels are RGBA8, top row first. */
unsigned char *bs_image_decode(const void *data, size_t size, int *w, int *h); /* free with bs_image_free */
void bs_image_free(void *pixels);
int bs_image_write_png(const char *path, int w, int h, const unsigned char *rgba, int flip_y); /* 0 ok */
/* Encode to PNG in memory; free with SDL_free. NULL on failure. */
unsigned char *bs_image_encode_png(int w, int h, const unsigned char *rgba, int *len);
#endif
