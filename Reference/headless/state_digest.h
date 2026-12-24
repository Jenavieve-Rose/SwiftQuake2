/* SPDX-License-Identifier: GPL-2.0-or-later */
/* A digest of everything that id's server and game know, for the capture programs that play the game. */
#ifndef STATE_DIGEST_H
#define STATE_DIGEST_H

/* Whether the digest has all that the game keeps of its players, and not only what items and hits change. */
extern int tells_players;

/* Whether the digest has what the monsters keep to themselves. */
extern int tells_monsters;

/* Finds the game library's functions, each time it is loaded. */
void find_state(void);

/* Adds the level and every entity, and returns how many are in use. */
int read_state(const char *label);

#endif
