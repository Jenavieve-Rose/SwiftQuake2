/* SPDX-License-Identifier: GPL-2.0-or-later */
/* What the headless platform layer and the capture programs share. */
#ifndef REFERENCE_H
#define REFERENCE_H

/* The scripted clock, in milliseconds. Only the capture loop moves it. */
extern int reference_clock;

/* The path of the game library to load. */
extern const char *reference_game_path;

/* The game library's count of random calls, found when the library is loaded. */
extern unsigned long long *reference_game_calls;

/* Called with the game's functions after each time that the library is loaded, or NULL. */
extern void (*reference_game_loaded)(void *functions);

/* The game library that is loaded, for dlsym. */
extern void *reference_game_library;

/* Takes what id's code prints. While it isn't set, that goes to standard error. */
extern void (*reference_console)(char *text);

/* What Sys_GetClipboardData gives id's code, or NULL. */
extern const char *reference_clipboard;

/* What NET_GetPacket and NET_SendPacket do, or NULL for no network. */
extern qboolean (*reference_next_packet)(netadr_t *from, sizebuf_t *message);
extern void (*reference_take_packet)(int length, void *data, netadr_t to);

/* The server's stream, and the counts of both. */
int reference_server_rand(void);
extern unsigned long long reference_server_rand_calls;
extern unsigned long long reference_client_rand_calls;

#endif
