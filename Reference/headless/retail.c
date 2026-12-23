/* SPDX-License-Identifier: GPL-2.0-or-later */
/* The retail archives, for the capture programs that go through them. */
#include <unistd.h>

#include "../qcommon/qcommon.h"
#include "retail.h"

const struct retail_archive archives[ARCHIVES] = {
    {"baseq2", "pak0"}, {"baseq2", "pak1"}, {"baseq2", "pak2"}, {"xatrix", "pak0"}, {"rogue", "pak0"},
};

/* Calls a function with each file of an archive that has an extension, in the archive's order. */
void each_file(int archive, const char *extension, void (*visit)(char *name))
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
void choose_game(const char *game) { FS_SetGamedir(strcmp(game, "baseq2") ? (char *)game : ""); }

void start_qcommon(char *folder)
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
}
