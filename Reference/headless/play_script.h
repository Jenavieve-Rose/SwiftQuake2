/* SPDX-License-Identifier: GPL-2.0-or-later */
/* What refplay's clients and its operator do when they play id's own game. PlayerScript of the Swift tests is the same. */
#ifndef PLAY_SCRIPT_H
#define PLAY_SCRIPT_H

/* The kinds of play. PLAY_SCRIPTED is the scripted game, which this file has nothing to do with. */
enum { PLAY_SCRIPTED, PLAY_ALONE, PLAY_FRAGS, PLAY_ARMOURY, PLAY_TOGETHER, PLAY_CHAT, PLAY_WET, PLAY_GUESTS };

/* What a client goes on doing for some steps. */
typedef struct { int steps, forward, side, up, buttons, aims; } play_habit_t;

/* Finds the game's functions, each time the library is loaded. */
void find_played_game(void *functions);

/* Writes a player's settings. */
void draw_settings(int kind, int number, char *text);

/* What the client types in this step, or NULL. */
const char *draw_command(int kind, int number, int step);

/* The client's next movement. */
void draw_move(int kind, int number, int step, play_habit_t *habit, usercmd_t *next);

/* What the operator types, and where players are put, before the clients' step. */
void operate_game(int kind, int step, const char *map);

#endif
