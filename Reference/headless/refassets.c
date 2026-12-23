/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * refassets: id's own loaders on the retail archives.
 *
 *     refassets images <data folder>        LoadPCX and R_LoadWal of ref_soft, LoadTGA of ref_gl
 *     refassets models <data folder>        Mod_LoadAliasModel and Mod_LoadSpriteModel of ref_soft
 *     refassets sounds <data folder>        S_LoadSound of snd_mem.c, at each sound's own rate
 *     refassets maps <data folder>          CM_LoadMap of cmodel.c, and the entities through COM_Parse
 *     refassets cinematics <data folder>    every frame and sound of every cinematic, through cl_cin.c
 *     refassets file <data folder> <name>   one file of baseq2, by its extension: to see what a damaged file does
 *
 * Each row has a SHA-256 of what the loader gave for all files of one kind in one archive, or for one map: for each
 * file its name, then its numbers as 32-bit little-endian integers, and then its bytes. SWIFTQUAKE2_EACH=1 in the
 * environment writes a row for every file, to find the one that differs.
 */
#include <dirent.h>
#include <unistd.h>

#include "asset_files.h"
#include "../client/snd_loc.h"
#include "reference.h"

int reference_clock;
const char *reference_game_path;
unsigned long long *reference_game_calls;
extern refimport_t ri;
extern cvar_t *s_loadas8bit;

/* ---- The digests ---- */

CC_SHA256_CTX hash;
const char *row_label;
static int file_count, writes_each;

void add_bytes(const void *bytes, int length) { CC_SHA256_Update(&hash, bytes, (CC_LONG)length); }
void add_text(const char *text) { add_bytes(text, (int)strlen(text)); }
void add_number(int number) { add_bytes(&number, 4); }

void write_digest_of(CC_SHA256_CTX state)
{
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    int index;

    CC_SHA256_Final(digest, &state);
    for (index = 0; index < CC_SHA256_DIGEST_LENGTH; index++)
        printf("%02x", digest[index]);
}

void write_digest(void)
{
    write_digest_of(hash);
    printf("\n");
}

void begin_file(const char *name)
{
    if (writes_each)
        CC_SHA256_Init(&hash);
    add_text(name);
    file_count++;
}

void end_file(const char *name)
{
    if (writes_each) {
        printf("%s\t%s\t", row_label, name);
        write_digest();
    }
}

/* ---- The archives ---- */

static const struct { const char *game, *archive; } archives[] = {
    {"baseq2", "pak0"}, {"baseq2", "pak1"}, {"baseq2", "pak2"}, {"xatrix", "pak0"}, {"rogue", "pak0"},
};

/* Calls a function with each file of an archive that has an extension, in the archive's order. */
static void each_file(int archive, const char *extension, void (*visit)(char *name))
{
    FILE *file = fopen(va("%s/%s.pak", archives[archive].game, archives[archive].archive), "rb");
    dpackheader_t header;
    int index;

    if (!file)
        Sys_Error("no archive %d", archive);
    fread(&header, sizeof(header), 1, file);
    for (index = 0; index < header.dirlen / (int)sizeof(dpackfile_t); index++) {
        dpackfile_t entry;
        int length;

        fseek(file, header.dirofs + index * (long)sizeof(entry), SEEK_SET);
        fread(&entry, sizeof(entry), 1, file);
        length = (int)strlen(entry.name);
        if (length > 4 && !Q_stricmp(entry.name + length - 4, (char *)extension))
            visit(entry.name);
    }
    fclose(file);
}

/* Puts a game on top of the base game, whose files it then hides. */
static void choose_game(const char *game) { FS_SetGamedir(strcmp(game, "baseq2") ? (char *)game : ""); }

static void census(const char *kind, void (*visit)(char *name))
{
    int archive;

    for (archive = 0; archive < 5; archive++) {
        row_label = va("%s/%s", archives[archive].game, archives[archive].archive);
        row_label = CopyString((char *)row_label);
        choose_game(archives[archive].game);
        file_count = 0;
        CC_SHA256_Init(&hash);
        each_file(archive, kind, visit);
        if (!writes_each) {
            printf("%s\t%s\t%d\t", row_label, kind + 1, file_count);
            write_digest();
        }
    }
}

/* ---- Cinematics ---- */

static int is_cinematic(const struct dirent *entry) { return strstr(entry->d_name, ".cin") != NULL; }

static void every_cinematic(void)
{
    static char *games[] = {"baseq2", "xatrix", "rogue"};
    int game, index;

    for (game = 0; game < 3; game++) {
        struct dirent **files;
        int count = scandir(va("%s/video", games[game]), &files, is_cinematic, alphasort);

        row_label = games[game];
        choose_game(games[game]);
        for (index = 0; index < count; index++)
            cinematic(files[index]->d_name);
    }
}

/* ---- One file ---- */

static void one_file(char *name)
{
    const char *extension = strrchr(name, '.');

    CC_SHA256_Init(&hash);
    row_label = "baseq2";
    writes_each = 1;
    if (!strcmp(extension, ".pcx")) pcx_file(name);
    else if (!strcmp(extension, ".wal")) wal_file(name);
    else if (!strcmp(extension, ".tga")) tga_file(name);
    else if (!strcmp(extension, ".wav")) sound_file(name);
    else if (!strcmp(extension, ".bsp")) map_file(name);
    else if (!strcmp(extension, ".cin")) cinematic(name);
    else model_file(name);
}

/* ---- The start ---- */

static void sys_error(int code, char *format, ...)
{
    va_list arguments;

    va_start(arguments, format);
    vfprintf(stderr, format, arguments);
    va_end(arguments);
    exit(1);
}

static void con_printf(int level, char *format, ...)
{
    va_list arguments;

    va_start(arguments, format);
    vfprintf(stderr, format, arguments);
    va_end(arguments);
}

/* Starts as much of id's qcommon as the loaders use, with the data folder as the current one. */
static void start(char *folder)
{
    extern void *z_chain[]; /* common.c's zone: two links to itself while it is empty */

    if (chdir(folder))
        Sys_Error("there is no folder %s", folder);
    z_chain[0] = z_chain[1] = z_chain;
    Swap_Init();
    Cbuf_Init();
    Cmd_Init();
    Cvar_Init();
    FS_InitFilesystem();
    s_loadas8bit = Cvar_Get("s_loadas8bit", "0", 0);
    ri.Sys_Error = sys_error;
    ri.Con_Printf = con_printf;
    ri.FS_LoadFile = FS_LoadFile;
    ri.FS_FreeFile = FS_FreeFile;
    writes_each = getenv("SWIFTQUAKE2_EACH") != NULL;
}

int main(int argc, char **argv)
{
    const char *verb = argc > 2 ? argv[1] : "";

    if (argc == 3 && !strcmp(verb, "images")) {
        start(argv[2]);
        printf("# id's LoadPCX, R_LoadWal and LoadTGA on the retail archives\narchive\tkind\tfiles\tsha256\n");
        census(".pcx", pcx_file);
        census(".wal", wal_file);
        census(".tga", tga_file);
    } else if (argc == 3 && !strcmp(verb, "models")) {
        start(argv[2]);
        printf("# id's Mod_LoadAliasModel and Mod_LoadSpriteModel on the retail archives\n");
        printf("archive\tkind\tfiles\tsha256\n");
        census(".md2", model_file);
        census(".sp2", model_file);
    } else if (argc == 3 && !strcmp(verb, "sounds")) {
        start(argv[2]);
        printf("# id's S_LoadSound on the retail archives, with the mixer at each sound's own rate\n");
        printf("archive\tkind\tfiles\tsha256\n");
        census(".wav", sound_file);
    } else if (argc == 3 && !strcmp(verb, "maps")) {
        int archive;

        start(argv[2]);
        printf("# id's CM_LoadMap on the retail maps. sha256 is of the entities' words, each with its zero\n");
        printf("archive\tmap\tchecksum\tplanes\tnodes\tleafs\tleafbrushes\ttexinfo\tbrushes\tbrushsides\tmodels\t");
        printf("areas\tareaportals\tclusters\tvisbytes\tentitybytes\tentities\twords\tsha256\n");
        for (archive = 0; archive < 5; archive++) {
            row_label = CopyString(va("%s/%s", archives[archive].game, archives[archive].archive));
            choose_game(archives[archive].game);
            each_file(archive, ".bsp", map_file);
        }
    } else if (argc == 3 && !strcmp(verb, "cinematics")) {
        start(argv[2]);
        printf("# id's cl_cin.c on the retail cinematics. sha256 is of each frame's sound, palette and pixels,\n"
               "# and opening is the same of the first 28 frames\n");
        printf("game\tname\twidth\theight\trate\tsamplebytes\tchannels\tframes\tsamples\topening\tsha256\n");
        every_cinematic();
    } else if (argc == 4 && !strcmp(verb, "file")) {
        start(argv[2]);
        one_file(argv[3]);
    } else {
        fprintf(stderr, "refassets: unknown verb, or an argument is missing\n");
        return 2;
    }
    return 0;
}
