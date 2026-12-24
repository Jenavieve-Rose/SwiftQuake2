/* SPDX-License-Identifier: GPL-2.0-or-later */
/* A digest of everything that id's server and game know, for the capture programs that play the game. */
#include <dlfcn.h>
#undef true
#undef false

#include "../server/server.h"
#include "game_state.h"
#include "reference.h"
#include "seeded_digest.h"
#include "state_digest.h"

int tells_players, tells_monsters;

static entity_state_function *tell_entity, *tell_player, *tell_monster;
static level_state_function *tell_level, *tell_alarm;

/* Finds what the game library tells, each time it is loaded. */
void find_state(void)
{
    tell_entity = (entity_state_function *)dlsym(reference_game_library, "reference_entity_state");
    tell_player = (entity_state_function *)dlsym(reference_game_library, "reference_player_state");
    tell_level = (level_state_function *)dlsym(reference_game_library, "reference_level_state");
    tell_monster = (entity_state_function *)dlsym(reference_game_library, "reference_monster_state");
    tell_alarm = (level_state_function *)dlsym(reference_game_library, "reference_alarm_state");
    if (!tell_entity || !tell_player || !tell_level || !tell_monster || !tell_alarm)
        Sys_Error("the game library doesn't tell its state");
}

static void read_integer(const char *name, int value)
{
    add_integer(value);
    if (writes_each)
        printf(" %s=%i", name, value);
}

static void read_number(const char *name, float value)
{
    add_float(value);
    if (writes_each) {
        unsigned bits;

        memcpy(&bits, &value, sizeof(bits));
        printf(" %s=x%x", name, bits);
    }
}

static void read_text(const char *name, const char *value)
{
    int length = value ? (int)strlen(value) : -1;

    add_integer(length);
    if (value)
        add_block(value, length);
    if (writes_each && value) {
        printf(" %s=", name);
        for (; *value; value++)
            putchar(*value == '\n' ? '/' : *value);
    }
}

static const struct state_reader reader = {read_integer, read_number, read_text};

static void read_vector(const char *name, const float *value)
{
    int axis;

    for (axis = 0; axis < 3; axis++)
        read_number(name, value[axis]);
}

static void read_shared(const edict_t *entity)
{
    const entity_state_t *state = &entity->s;

    read_vector("origin", state->origin);
    read_vector("angles", state->angles);
    read_vector("old_origin", state->old_origin);
    read_integer("modelindex", state->modelindex);
    read_integer("modelindex2", state->modelindex2);
    read_integer("frame", state->frame);
    read_integer("skinnum", state->skinnum);
    read_integer("effects", (int)state->effects);
    read_integer("renderfx", state->renderfx);
    read_integer("s.solid", state->solid);
    read_integer("sound", state->sound);
    read_integer("event", state->event);
    read_integer("linkcount", entity->linkcount);
    read_integer("svflags", entity->svflags);
    read_vector("mins", entity->mins);
    read_vector("maxs", entity->maxs);
    read_vector("absmin", entity->absmin);
    read_vector("absmax", entity->absmax);
    read_vector("size", entity->size);
    read_integer("solid", entity->solid);
    read_integer("clipmask", entity->clipmask);
    read_integer("owner", entity->owner && entity->owner->inuse ? NUM_FOR_EDICT(entity->owner) : -1);
}

/* Adds every entity, and returns how many are in use. */
int read_state(const char *label)
{
    int index, used = 0;

    if (writes_each)
        printf("%s level", label);
    tell_level(&reader);
    if (tells_monsters)
        tell_alarm(&reader);
    if (writes_each)
        printf("\n");
    for (index = 0; index < ge->num_edicts; index++) {
        edict_t *entity = EDICT_NUM(index);

        add_integer(entity->inuse);
        if (!entity->inuse)
            continue;
        used++;
        if (writes_each)
            printf("%s %i", label, index);
        read_shared(entity);
        tell_entity(index, &reader);
        if (tells_players)
            tell_player(index, &reader);
        if (tells_monsters)
            tell_monster(index, &reader);
        if (writes_each)
            printf("\n");
    }
    return used;
}
