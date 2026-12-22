/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * The platform layer of the headless reference programs: what win32/ and linux/ are to the retail game.
 *
 * It opens no window, no sound device and no socket. Time moves only when the capture loop says so, which
 * makes every run the same. The client is id's own null/cl_null.c.
 */
#include <stdarg.h>
#include <sys/mman.h>
#include <sys/stat.h>

#include "../qcommon/qcommon.h"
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

/* ---- Files: no directory is ever searched, and folders are made only below the staging folder. ---- */

void Sys_Mkdir(char *path) { mkdir(path, 0777); }
char *Sys_FindFirst(char *path, unsigned musthave, unsigned canthave) { return NULL; }
char *Sys_FindNext(unsigned musthave, unsigned canthave) { return NULL; }
void Sys_FindClose(void) {}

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

/* ---- The network: none. Phase 6 adds loopback for scripted clients. ---- */

void NET_Init(void) {}
void NET_Shutdown(void) {}
void NET_Config(qboolean multiplayer) {}
void NET_Sleep(int msec) {}
qboolean NET_GetPacket(netsrc_t sock, netadr_t *from, sizebuf_t *message) { return false; }
void NET_SendPacket(netsrc_t sock, int length, void *data, netadr_t to) {}
qboolean NET_CompareAdr(netadr_t a, netadr_t b) { return a.type == b.type; }
qboolean NET_CompareBaseAdr(netadr_t a, netadr_t b) { return a.type == b.type; }
qboolean NET_IsLocalAddress(netadr_t address) { return address.type == NA_LOOPBACK; }
char *NET_AdrToString(netadr_t address) { return "loopback"; }

qboolean NET_StringToAdr(char *text, netadr_t *address)
{
    memset(address, 0, sizeof(*address));
    address->type = NA_LOOPBACK;
    return true;
}
