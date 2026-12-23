/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * LoadTGA, which only the OpenGL renderer has. The software renderer has functions of the same names, so the
 * others are renamed here, and the linker drops what nothing calls.
 */
#define ri gl_ri
#define LoadPCX gl_LoadPCX
#define GL_LoadPic gl_LoadPic
#define registration_sequence gl_registration_sequence
#define R_FloodFillSkin gl_FloodFillSkin
#define Draw_GetPalette gl_GetPalette
#define d_8to24table gl_8to24table
#define intensity gl_intensity_variable
#define vid gl_vid
#include "../ref_gl/gl_image.c"

refimport_t gl_ri;

void load_tga(refimport_t *imports, char *name, byte **pic, int *width, int *height)
{
    gl_ri = *imports;
    LoadTGA(name, pic, width, height);
}
