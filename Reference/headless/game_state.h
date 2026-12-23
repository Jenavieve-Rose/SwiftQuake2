/* SPDX-License-Identifier: GPL-2.0-or-later */
/* How a capture program sees the state that id's game keeps to itself. */
#ifndef GAME_STATE_H
#define GAME_STATE_H

/* Takes a value with the name of its field. A text that isn't there is NULL. */
struct state_reader {
    void (*integer)(const char *name, int value);
    void (*number)(const char *name, float value);
    void (*text)(const char *name, const char *value);
};

/* In the game library: tells the part of an entity that the server doesn't see, and the level's and game's. */
typedef void entity_state_function(int index, const struct state_reader *reader);
typedef void level_state_function(const struct state_reader *reader);

#endif
