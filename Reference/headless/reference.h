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

/* The other two streams' counts. */
extern unsigned long long reference_server_rand_calls;
extern unsigned long long reference_client_rand_calls;

#endif
