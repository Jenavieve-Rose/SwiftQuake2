/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * refserver: id's server running id's game with no player, writing a hash of every entity after each frame.
 *
 *     refserver <data folder> <game library> <map> <frames>
 *
 * The capture goes to standard output as a table, everything the server prints to standard error. The hash
 * covers the part of an entity that the server sees (game.h, struct edict_s), field by field, so it does not
 * depend on pointers, padding or the compiler. Phase 7 adds the game's own part.
 */
#include "../server/server.h"
#include "reference.h"

int reference_clock;
const char *reference_game_path;
unsigned long long *reference_game_calls;

/* ---- FNV-1a, 64 bits, over little-endian bytes ---- */

static unsigned long long hash;

static void hash_integer(int value)
{
    int shift;

    for (shift = 0; shift < 32; shift += 8) {
        hash ^= ((unsigned)value >> shift) & 0xff;
        hash *= 0x100000001b3ull;
    }
}

static void hash_vector(const float *vector)
{
    int axis;

    for (axis = 0; axis < 3; axis++) {
        int bits;

        memcpy(&bits, &vector[axis], sizeof(bits));
        hash_integer(bits);
    }
}

static void hash_entity(int index)
{
    edict_t *entity = EDICT_NUM(index);
    entity_state_t *state = &entity->s;
    int cluster;

    hash_integer(index);
    hash_integer(entity->inuse);
    if (!entity->inuse)
        return;

    hash_integer(state->number);
    hash_vector(state->origin);
    hash_vector(state->angles);
    hash_vector(state->old_origin);
    hash_integer(state->modelindex);
    hash_integer(state->modelindex2);
    hash_integer(state->modelindex3);
    hash_integer(state->modelindex4);
    hash_integer(state->frame);
    hash_integer(state->skinnum);
    hash_integer((int)state->effects);
    hash_integer(state->renderfx);
    hash_integer(state->solid);
    hash_integer(state->sound);
    hash_integer(state->event);

    hash_integer(entity->linkcount);
    hash_integer(entity->num_clusters);
    for (cluster = 0; cluster < entity->num_clusters; cluster++)
        hash_integer(entity->clusternums[cluster]);
    hash_integer(entity->headnode);
    hash_integer(entity->areanum);
    hash_integer(entity->areanum2);

    hash_integer(entity->svflags);
    hash_vector(entity->mins);
    hash_vector(entity->maxs);
    hash_vector(entity->absmin);
    hash_vector(entity->absmax);
    hash_vector(entity->size);
    hash_integer(entity->solid);
    hash_integer(entity->clipmask);
    hash_integer(entity->owner ? NUM_FOR_EDICT(entity->owner) : -1);
}

static void write_row(void)
{
    int index, used = 0;

    hash = 0xcbf29ce484222325ull;
    for (index = 0; index < ge->num_edicts; index++) {
        used += EDICT_NUM(index)->inuse != 0;
        hash_entity(index);
    }
    printf("%d\t%d\t%d\t%016llx\t%llu\t%llu\n", sv.framenum, ge->num_edicts, used, hash, *reference_game_calls,
           reference_server_rand_calls);
}

int main(int argc, char **argv)
{
    int frames, written = 0, last_frame = -1, idle = 0;
    char *arguments[] = {"refserver", "+set", "basedir", NULL, "+set", "maxclients", "1", "+map", NULL};

    if (argc != 5) {
        fprintf(stderr, "usage: refserver <data folder> <game library> <map> <frames>\n");
        return 2;
    }
    arguments[3] = argv[1];
    reference_game_path = argv[2];
    arguments[8] = argv[3];
    frames = atoi(argv[4]);

    Qcommon_Init(sizeof(arguments) / sizeof(arguments[0]), arguments);

    printf("# id's server and game on %s, no player, 100 ms a frame\n", argv[3]);
    printf("frame\tslots\tused\tentities\tgame random\tserver random\n");
    while (written < frames) {
        reference_clock += 100;
        Qcommon_Frame(100);
        if (sv.state == ss_game && sv.framenum != last_frame) {
            last_frame = sv.framenum;
            write_row();
            written++;
            idle = 0;
        } else if (++idle > 100) {
            Sys_Error("the server stopped running frames");
        }
    }
    return 0;
}
