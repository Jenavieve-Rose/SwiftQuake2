/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * The verb of refverbs that runs a script on id's file system (files.c) and its pattern matching (glob.c).
 *
 * Every file is made by the script, below a temporary folder that is the current one, so that names in the trace
 * start with "./" wherever the folder is.
 */
#include <CommonCrypto/CommonDigest.h>
#include <ftw.h>
#include <sys/stat.h>
#include <unistd.h>

#include "../qcommon/qcommon.h"
#include "../linux/glob.h"
#include "core_verbs.h"
#include "script.h"

#define STEP(word) else if (!strcmp(field[0], word))

typedef struct searchpath_s searchpath_t;
extern searchpath_t *fs_searchpaths, *fs_base_searchpaths;
extern void *fs_links;
char **FS_ListFiles(char *pattern, int *count, unsigned musthave, unsigned canthave);

/* ---- Making files ---- */

static FILE *create(const char *path)
{
    char folders[1024];
    FILE *file;

    snprintf(folders, sizeof(folders), "./%s", path);
    FS_CreatePath(folders);
    file = fopen(path, "wb");
    if (!file)
        script_fail("a file can't be written");
    return file;
}

static void write_loose(const char *path, const char *text)
{
    FILE *file = create(path);

    fputs(text, file);
    fclose(file);
}

/* Writes an archive of count files. Their contents come first, then the directory, as in id's own. */
static void write_archive(const char *path, char names[][56], char contents[][32], int count)
{
    FILE *file = create(path);
    dpackheader_t header = {IDPAKHEADER, sizeof(header), count * (int)sizeof(dpackfile_t)};
    int index, position = sizeof(header);

    for (index = 0; index < count; index++)
        header.dirofs += (int)strlen(contents[index]);
    fwrite(&header, sizeof(header), 1, file);
    for (index = 0; index < count; index++)
        fputs(contents[index], file);
    for (index = 0; index < count; index++) {
        dpackfile_t entry = {"", position, (int)strlen(contents[index])};

        strncpy(entry.name, names[index], sizeof(entry.name));
        fwrite(&entry, sizeof(entry), 1, file);
        position += entry.filelen;
    }
    fclose(file);
}

static char names[1024][56], contents[1024][32];

/* archive <path> [<name> <contents>]... */
static void archive_step(void)
{
    int index, count = 0;

    for (index = 2; index < field_count; index += 2, count++) {
        snprintf(names[count], sizeof(names[count]), "%s", field[index]);
        snprintf(contents[count], sizeof(contents[count]), "%s", field[index + 1]);
    }
    write_archive(field[1], names, contents, count);
}

/* ---- Every combination of the places a file can be in ---- */

/* From the first that id's code adds to the last. Each has a letter, which is also what its files hold. */
static const char *places[] = {
    "cd/baseq2", "cd/baseq2/pak0.pak", "cd/baseq2/pak9.pak", "baseq2", "baseq2/pak0.pak", "baseq2/pak1.pak",
    "cd/mod", "cd/mod/pak3.pak", "mod", "mod/pak0.pak",
};
#define PLACES ((int)(sizeof(places) / sizeof(places[0])))

/* Puts the file every/<n>.txt in each place whose bit is set in n, for every n. */
static void everywhere_step(void)
{
    int place, set;

    for (place = 0; place < PLACES; place++) {
        int count = 0;

        for (set = 0; set < 1 << PLACES; set++) {
            char path[64];

            if (!(set >> place & 1))
                continue;
            sprintf(names[count], "every/%d.txt", set);
            sprintf(contents[count], "%c", 'a' + place);
            if (!strstr(places[place], ".pak")) {
                sprintf(path, "%s/%s", places[place], names[count]);
                write_loose(path, contents[count]);
            }
            count++;
        }
        if (strstr(places[place], ".pak"))
            write_archive(places[place], names, contents, count);
    }
}

/* Writes the letter of the place where each of those files is found, or a dash. */
static void winners_step(void)
{
    static char winners[(1 << PLACES) + 1];
    int set;

    Cvar_ForceSet("developer", "0");
    for (set = 0; set < 1 << PLACES; set++) {
        char name[64], *data;

        sprintf(name, "every/%d.txt", set);
        winners[set] = FS_LoadFile(name, (void **)&data) == 1 ? data[0] : '-';
        if (winners[set] != '-')
            FS_FreeFile(data);
    }
    Cvar_ForceSet("developer", "1");
    trace("winners", winners);
}

/* ---- id's file system ---- */

/* start <cddir> <game>: as the program starts, with "." for the base folder. Until qcommon has started, dedicated
 * is null, which is how id's code knows that there is no video and sound to restart. */
static void start_step(void)
{
    cvar_t *variable = dedicated;

    fs_searchpaths = fs_base_searchpaths = NULL;
    fs_links = NULL;
    if (Cmd_Exists("path")) {
        Cmd_RemoveCommand("path");
        Cmd_RemoveCommand("link");
        Cmd_RemoveCommand("dir");
    }
    Cvar_FullSet("basedir", ".", CVAR_NOSET);
    Cvar_FullSet("cddir", field[1], CVAR_NOSET);
    Cvar_FullSet("gamedir", "", CVAR_SERVERINFO | CVAR_NOSET);
    Cvar_FullSet("game", field[2], CVAR_LATCH | CVAR_SERVERINFO);
    dedicated = NULL;
    FS_InitFilesystem();
    dedicated = variable;
}

static void load_step(void)
{
    char *data;
    int length = FS_LoadFile(field[1], (void **)&data);

    if (length < 0) {
        trace("missing", field[1]);
        return;
    }
    trace("contents", va("%.*s", length, data));
    FS_FreeFile(data);
}

static void list_step(void)
{
    int index, count = 0;
    char **list = FS_ListFiles(field[1], &count, atoi(field[2]), atoi(field[3]));

    trace_number("count", list ? count - 1 : 0);
    for (index = 0; index < count - 1; index++)
        trace("file", list[index]);
}

/* ---- The player's archives ---- */

static CC_SHA256_CTX hash;
static int file_count;
static long long byte_count;

/* Loads every file that an archive lists, by name through the search path, and adds what comes back. */
static void add_archive(const char *path)
{
    FILE *file = fopen(path, "rb");
    dpackheader_t header;
    int index;

    if (!file)
        return;
    fread(&header, sizeof(header), 1, file);
    for (index = 0; index < header.dirlen / (int)sizeof(dpackfile_t); index++) {
        dpackfile_t entry;
        byte *data;
        int length;

        fseek(file, header.dirofs + index * (long)sizeof(entry), SEEK_SET);
        fread(&entry, sizeof(entry), 1, file);
        length = FS_LoadFile(entry.name, (void **)&data);
        CC_SHA256_Update(&hash, entry.name, (CC_LONG)strlen(entry.name));
        CC_SHA256_Update(&hash, data, length);
        FS_FreeFile(data);
        file_count++;
        byte_count += length;
    }
    fclose(file);
}

/* Searches the archives of baseq2, and those of each mission pack on top of them. */
void mount_verb(const char *folder)
{
    static const char *games[] = {"", "xatrix", "rogue"};
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    int game, archive, index;

    start_core();
    Cmd_Init();
    Cvar_Init();
    if (chdir(folder)) {
        fprintf(stderr, "refverbs: there is no folder %s\n", folder);
        exit(1);
    }
    printf("# id's files.c on the retail archives: every name that they list, loaded through the search path.\n");
    printf("# The digest is the SHA-256 of each name and what was loaded, archive by archive\n");
    printf("game\tfiles\tbytes\tsha256\n");
    for (game = 0; game < 3; game++) {
        CC_SHA256_Init(&hash);
        file_count = 0;
        byte_count = 0;
        field[1] = "";
        field[2] = (char *)games[game];
        start_step();
        for (archive = 0; archive < 10; archive++)
            add_archive(va("baseq2/pak%d.pak", archive));
        for (archive = 0; game && archive < 10; archive++)
            add_archive(va("%s/pak%d.pak", games[game], archive));
        CC_SHA256_Final(digest, &hash);
        printf("%s\t%d\t%lld\t", game ? games[game] : "baseq2", file_count, byte_count);
        for (index = 0; index < (int)sizeof(digest); index++)
            printf("%02x", digest[index]);
        printf("\n");
    }
}

static int remove_item(const char *path, const struct stat *status, int kind, struct FTW *walk)
{
    return remove(path);
}

void files_verb(const char *path)
{
    char base[] = "/tmp/refverbs-XXXXXX";

    start_core();
    Cmd_Init();
    Cvar_Init();
    developer = Cvar_Get("developer", "1", 0);
    dedicated = Cvar_Get("dedicated", "0", 0);
    script_open(path, "id's files.c, and the pattern matching of linux/glob.c");
    if (!mkdtemp(base) || chdir(base))
        script_fail("no temporary folder");
    while (script_next()) {
        if (!strcmp(field[0], "loose")) write_loose(field[1], field[2]);
        STEP("archive") archive_step();
        STEP("everywhere") everywhere_step();
        STEP("winners") winners_step();
        STEP("start") start_step();
        STEP("load") load_step();
        STEP("command") Cbuf_ExecuteText(EXEC_NOW, field[1]);
        STEP("frame") Cbuf_Execute();
        STEP("autoexec") FS_ExecAutoexec();
        STEP("game-folder") trace("folder", FS_Gamedir());
        STEP("variable") trace("value", Cvar_VariableString(field[1]));
        STEP("list") list_step();
        STEP("match") trace_number("match", glob_match(field[1], field[2]));
        else script_fail("unknown step");
    }
    chdir("/");
    nftw(base, remove_item, 16, FTW_DEPTH | FTW_PHYS);
}
