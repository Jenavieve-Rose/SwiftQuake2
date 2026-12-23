/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * id's r_image.c, with its look-up of images by name set aside: refassets loads each image itself, and a model's
 * skins aren't loaded with it.
 */
#define R_FindImage id_FindImage
#define LoadTGA soft_LoadTGA /* never called in retail; the OpenGL renderer's is in tga_loader.c */
#include "../ref_soft/r_image.c"
#undef R_FindImage

static image_t no_image;

image_t *R_FindImage(char *name, imagetype_t type) { return &no_image; }

/* Loads one texture and gives its four mip levels, which lie one after the other. The caller frees them. */
byte *load_wal(char *name, int *width, int *height)
{
    image_t *image = R_LoadWal(name);
    byte *pixels = image->pixels[0];

    *width = image->width;
    *height = image->height;
    memset(image, 0, sizeof(*image));
    numr_images = 0;
    return pixels;
}
