#include "core/image.h"
#define STBI_ONLY_PNG
#define STB_IMAGE_IMPLEMENTATION
#include "stb_image.h"
#define STB_IMAGE_WRITE_IMPLEMENTATION
#include "stb_image_write.h"

unsigned char *bs_image_decode(const void *data, size_t size, int *w, int *h) {
    int n;
    return stbi_load_from_memory(data, (int)size, w, h, &n, 4);
}

void bs_image_free(void *pixels) { stbi_image_free(pixels); }

int bs_image_write_png(const char *path, int w, int h, const unsigned char *rgba, int flip_y) {
    stbi_flip_vertically_on_write(flip_y);
    return stbi_write_png(path, w, h, 4, rgba, w * 4) ? 0 : -1;
}
