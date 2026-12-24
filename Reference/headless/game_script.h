/* SPDX-License-Identifier: GPL-2.0-or-later */
/* What a capture program can do to id's game from outside. */
#ifndef GAME_SCRIPT_H
#define GAME_SCRIPT_H

/* What happens to an entity. The numbers are those of ScriptedDeed in the Swift tests. */
enum { DEED_USE, DEED_TOUCH, DEED_HURT, DEEDS };

/* One hit, with who is hit and how that one is protected. */
struct scripted_hit {
    int target;   /* 0 the player, 1 a monster, 2 a thing */
    int attacker; /* 0 the player, 1 the world, 2 the thing */
    int health, mass, flags, movement, armor[3], power, cells, is_invulnerable;
    float yaw, direction[3], point[3], normal[3];
    int damage, knockback, options, cause;
};

/* The functions of the game library, by their names. */
struct game_script {
    /* Removes what only a later phase can run, and puts a player at the map's start or at a place. */
    void (*begin)(const float *place);
    /* Does something to an entity, with the player on top of it if is_near. */
    void (*do_deed)(int entity, int deed, int is_near);
    /* One step of an item's life: 0 it appears, 1 the player takes it, 2 uses it, 3 drops it, 4 all is removed. */
    void (*handle_item)(int item, int fill, int step);
    int (*item_count)(void);
    /* Puts a monster and a thing beside the player, and hits. */
    void (*place_targets)(void);
    void (*hit)(const struct scripted_hit *hit);
    /* Gives a player or a monster that lives the usual health of a player. */
    void (*heal)(int entity);
    /* Leaves a share of an entity's health, in hundredths, but at least 1. */
    void (*weaken)(int entity, int share);
    /* Hurts an entity as a shotgun of someone else would. */
    void (*strike)(int entity, int attacker, int damage);
    /* Sets off an entity, as a player would who pushes a button. */
    void (*set_off)(int entity, int player);
    /* Sets off the exit to a map, and returns whether there is one. */
    int (*leave)(const char *map, int player);
};

#endif
