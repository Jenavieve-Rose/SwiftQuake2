/* SPDX-License-Identifier: GPL-2.0-or-later */
/* Runs id's loader for each kind of file, and adds everything it gave to the digest. */
#include "asset_files.h"
#include "../client/snd_loc.h"

void load_tga(refimport_t *imports, char *name, byte **pic, int *width, int *height);
byte *load_wal(char *name, int *width, int *height);
void LoadPCX(char *filename, byte **pic, byte **palette, int *width, int *height);
void load_model(refimport_t *imports, const char *name, byte *data, int length, void (*emit)(const void *, int));

/* ---- What id's files expect of the rest of the client and the renderer ---- */

client_state_t cl;
client_static_t cls;
refexport_t re;
viddef_t viddef;
dma_t dma;
cvar_t *s_loadas8bit;
extern refimport_t ri;

void CL_Snd_Restart_f(void) {}
void SCR_StopCinematic(void);
void SCR_PlayCinematic(char *name);
byte *SCR_ReadNextFrame(void);
static void set_palette(const unsigned char *palette) {}

/* ---- Images ---- */

void pcx_file(char *name)
{
    byte *pixels, *palette;
    int width, height;

    begin_file(name);
    LoadPCX(name, &pixels, &palette, &width, &height);
    if (!pixels)
        Sys_Error("%s", name);
    add_number(width);
    add_number(height);
    add_bytes(pixels, width * height);
    add_bytes(palette, 768);
    free(pixels);
    free(palette);
    end_file(name);
}

void wal_file(char *name)
{
    int width, height;
    byte *pixels;

    begin_file(name);
    pixels = load_wal(name, &width, &height);
    add_number(width);
    add_number(height);
    add_bytes(pixels, width * height / 64 * 85);
    free(pixels);
    end_file(name);
}

void tga_file(char *name)
{
    int width, height;
    byte *pixels;

    begin_file(name);
    load_tga(&ri, name, &pixels, &width, &height);
    add_number(width);
    add_number(height);
    add_bytes(pixels, width * height * 4);
    free(pixels);
    end_file(name);
}

/* ---- Models and sprites ---- */

void model_file(char *name)
{
    byte *data;
    int length = FS_LoadFile(name, (void **)&data);

    begin_file(name);
    load_model(&ri, name, data, length, add_bytes);
    FS_FreeFile(data);
    end_file(name);
}

/* ---- Sounds ---- */

void sound_file(char *name)
{
    static sfx_t sound;
    sfxcache_t *samples;
    byte *data;
    int length = FS_LoadFile(name, (void **)&data);

    dma.speed = GetWavinfo(name, data, length).rate;
    FS_FreeFile(data);
    memset(&sound, 0, sizeof(sound));
    /* A name with # in front is a path of its own, and not one below sound/. */
    Com_sprintf(sound.name, sizeof(sound.name), "#%s", name);
    begin_file(name);
    samples = S_LoadSound(&sound);
    if (!samples)
        Sys_Error("%s", name);
    add_number(samples->speed);
    add_number(samples->width);
    add_number(samples->length);
    add_number(samples->loopstart);
    add_bytes(samples->data, samples->length * samples->width);
    Z_Free(samples);
    end_file(name);
}

/* ---- Maps ---- */

extern int numbrushsides, numtexinfo, numplanes, numnodes, numleafs, numleafbrushes, numcmodels, numbrushes;
extern int numvisibility, numentitychars, numareas, numareaportals, numclusters;

/* One row for each map: the loader's counts, and the entities as the game's spawn code reads them. */
void map_file(char *name)
{
    unsigned checksum;
    char *text, *token;
    int entities = 0, words = 0;

    CM_LoadMap(name, false, &checksum);
    CC_SHA256_Init(&hash);
    for (text = CM_EntityString();;) {
        token = COM_Parse(&text);
        if (!text)
            break;
        entities += token[0] == '{';
        words++;
        add_bytes(token, (int)strlen(token) + 1);
    }
    printf("%s\t%s\t%08x\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t", row_label, name, checksum,
           numplanes, numnodes, numleafs, numleafbrushes, numtexinfo, numbrushes, numbrushsides, numcmodels, numareas,
           numareaportals, numclusters, numvisibility, numentitychars, entities, words);
    write_digest();
}

/* ---- Cinematics ---- */

static int sound_count;

void S_RawSamples(int samples, int rate, int width, int channels, byte *data)
{
    sound_count += samples;
    add_bytes(data, samples * width * channels);
}

/* The number of frames that the second digest covers, for tests that are too slow to decode a whole film. */
#define OPENING_FRAMES 28

/* Plays a cinematic to its end, as fast as it can be decoded. */
void cinematic(char *name)
{
    CC_SHA256_CTX opening;
    byte *frame;
    int frames = 0;

    re.CinematicSetPalette = set_palette;
    sound_count = 0;
    CC_SHA256_Init(&hash);
    opening = hash;
    SCR_PlayCinematic(name);
    if (!cl.cinematic_file)
        Sys_Error("no cinematic %s", name);
    /* The start of cinematics_t, which cl_cin.c declares for itself. */
    {
        extern struct { int restart, rate, width, channels, columns, rows; byte *picture; } cin;

        frame = cin.picture;
        cin.picture = NULL;
        while (frame) {
            add_bytes(cl.cinematicpalette, 768);
            add_bytes(frame, cin.columns * cin.rows);
            Z_Free(frame);
            if (++frames == OPENING_FRAMES)
                opening = hash;
            frame = SCR_ReadNextFrame();
        }
        printf("%s\t%s\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t", row_label, name, cin.columns, cin.rows, cin.rate, cin.width,
               cin.channels, frames, sound_count);
    }
    write_digest_of(opening);
    printf("\t");
    write_digest();
}
