/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * The platform layer of the headless reference programs: what win32/ and linux/ are to the retail game.
 *
 * It opens no window, no sound device and no socket. Time moves only when the capture loop says so, which
 * makes every run the same. The client is id's own null/cl_null.c.
 */
#include <dirent.h>
#include <stdarg.h>
#include <sys/mman.h>
#include <sys/stat.h>

#include "../qcommon/qcommon.h"
#include "../linux/glob.h"
#include "microsoft_rand.h"
#include "reference.h"

/* After id's headers: it brings in stdbool.h, whose macros would break id's own false and true. */
#include <dlfcn.h>

DEFINE_RANDOM_STREAM(reference_server_rand)
DEFINE_RANDOM_STREAM(reference_client_rand)

int curtime;
unsigned sys_frame_time;
void (*reference_console)(char *text);
const char *reference_clipboard;

/* ---- Errors and the console ---- */

void Sys_Error(char *error, ...)
{
    va_list arguments;

    fprintf(stderr, "refserver: ");
    va_start(arguments, error);
    vfprintf(stderr, error, arguments);
    va_end(arguments);
    fprintf(stderr, "\n");
    exit(1);
}

void Sys_Quit(void) { exit(0); }
void Sys_Init(void) {}
void Sys_AppActivate(void) {}
void Sys_SendKeyEvents(void) {}
void Sys_CopyProtect(void) {}
char *Sys_GetClipboardData(void) { return reference_clipboard ? strdup(reference_clipboard) : NULL; }
char *Sys_ConsoleInput(void) { return NULL; }

void Sys_ConsoleOutput(char *string)
{
    if (reference_console)
        reference_console(string);
    else
        fputs(string, stderr);
}

/* ---- Time ---- */

int Sys_Milliseconds(void)
{
    curtime = reference_clock;
    return curtime;
}

/*
 * ---- Files ----
 *
 * The search follows linux/q_shlinux.c with id's own glob_match. Two things differ: names come in the order of
 * their bytes and not in the disk's, which isn't the same on every Mac, and no path is too long.
 */

void Sys_Mkdir(char *path) { mkdir(path, 0777); }

static struct dirent **found;
static int found_count, found_index;
static char find_folder[2048], find_pattern[2048], find_result[4096];

char *Sys_FindNext(unsigned musthave, unsigned canthave)
{
    while (found_index < found_count) {
        const char *name = found[found_index++]->d_name;
        struct stat status;

        if (find_pattern[0] && !glob_match(find_pattern, (char *)name))
            continue;
        if (!strcmp(name, ".") || !strcmp(name, ".."))
            continue;
        snprintf(find_result, sizeof(find_result), "%s/%s", find_folder, name);
        if (stat(find_result, &status) == -1)
            continue;
        if (S_ISDIR(status.st_mode) ? canthave & SFF_SUBDIR : musthave & SFF_SUBDIR)
            continue;
        return find_result;
    }
    return NULL;
}

static int by_bytes(const struct dirent **a, const struct dirent **b) { return strcmp((*a)->d_name, (*b)->d_name); }

char *Sys_FindFirst(char *path, unsigned musthave, unsigned canthave)
{
    char *slash;

    if (found)
        Sys_Error("Sys_BeginFind without close");
    snprintf(find_folder, sizeof(find_folder), "%s", path);
    slash = strrchr(find_folder, '/');
    strcpy(find_pattern, slash ? slash + 1 : "*");
    if (slash)
        *slash = 0;
    if (!strcmp(find_pattern, "*.*"))
        strcpy(find_pattern, "*");
    found_index = 0;
    found_count = scandir(find_folder, &found, NULL, by_bytes);
    return Sys_FindNext(musthave, canthave);
}

void Sys_FindClose(void)
{
    while (found_count > 0)
        free(found[--found_count]);
    free(found);
    found = NULL;
}

/* ---- The model hunk: a reservation that id's code fills from the bottom, as on every platform ---- */

static byte *hunk_base;
static size_t hunk_size;
static size_t hunk_used;

/* The size of a block is kept in its first 32 bytes, so that Hunk_Free can give the whole of it back. */
#define HUNK_HEADER 32

void *Hunk_Begin(int maxsize)
{
    hunk_size = (size_t)maxsize + HUNK_HEADER;
    hunk_used = HUNK_HEADER;
    hunk_base = mmap(NULL, hunk_size, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0);
    if (hunk_base == MAP_FAILED)
        Sys_Error("Hunk_Begin: no room for %d bytes", maxsize);
    *(size_t *)hunk_base = hunk_size;
    return hunk_base + HUNK_HEADER;
}

void *Hunk_Alloc(int size)
{
    byte *block = hunk_base + hunk_used;

    size = (size + 31) & ~31;
    if (hunk_used + size > hunk_size)
        Sys_Error("Hunk_Alloc: overflow");
    hunk_used += size;
    return block;
}

int Hunk_End(void) { return (int)(hunk_used - HUNK_HEADER); }

void Hunk_Free(void *block)
{
    if (block) {
        byte *base = (byte *)block - HUNK_HEADER;
        munmap(base, *(size_t *)base);
    }
}

/* ---- The game library ---- */

static void *game_library;

void Sys_UnloadGame(void)
{
    if (game_library)
        dlclose(game_library);
    game_library = NULL;
}

void *Sys_GetGameAPI(void *import)
{
    void *(*get_api)(void *);

    game_library = dlopen(reference_game_path, RTLD_NOW | RTLD_LOCAL);
    if (!game_library)
        Sys_Error("%s", dlerror());
    get_api = (void *(*)(void *))dlsym(game_library, "GetGameAPI");
    reference_game_calls = dlsym(game_library, "reference_game_rand_calls");
    if (!get_api || !reference_game_calls)
        Sys_Error("%s is not a reference game library", reference_game_path);
    return get_api(import);
}

/* ---- The network: none, but a capture program can give and take packets. ---- */

qboolean (*reference_next_packet)(netadr_t *from, sizebuf_t *message);
void (*reference_take_packet)(int length, void *data, netadr_t to);

void NET_Init(void) {}
void NET_Shutdown(void) {}
void NET_Config(qboolean multiplayer) {}
void NET_Sleep(int msec) {}

qboolean NET_GetPacket(netsrc_t sock, netadr_t *from, sizebuf_t *message)
{
    return reference_next_packet ? reference_next_packet(from, message) : false;
}

void NET_SendPacket(netsrc_t sock, int length, void *data, netadr_t to)
{
    if (reference_take_packet)
        reference_take_packet(length, data, to);
}

/* As in win32/net_wins.c, without IPX. */
qboolean NET_CompareBaseAdr(netadr_t a, netadr_t b)
{
    return a.type == b.type && (a.type != NA_IP || !memcmp(a.ip, b.ip, 4));
}

qboolean NET_CompareAdr(netadr_t a, netadr_t b)
{
    return NET_CompareBaseAdr(a, b) && (a.type != NA_IP || a.port == b.port);
}

qboolean NET_IsLocalAddress(netadr_t address) { return address.type == NA_LOOPBACK; }

char *NET_AdrToString(netadr_t address)
{
    static char text[64];

    if (address.type == NA_LOOPBACK)
        return "loopback";
    snprintf(text, sizeof(text), "%i.%i.%i.%i:%i", address.ip[0], address.ip[1], address.ip[2], address.ip[3],
             (unsigned short)BigShort(address.port));
    return text;
}

qboolean NET_StringToAdr(char *text, netadr_t *address)
{
    memset(address, 0, sizeof(*address));
    address->type = NA_LOOPBACK;
    return true;
}
