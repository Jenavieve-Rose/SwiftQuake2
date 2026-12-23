/* SPDX-License-Identifier: GPL-2.0-or-later */
/* refnetwork deltas: seeded changes of an entity, a player and a command, written and read by id's code. */
#include "network_capture.h"

#define BLOCKS 10
#define ITEMS 1000

extern sizebuf_t net_message;
extern byte net_message_buffer[MAX_MSGLEN];

static int chosen(unsigned long long choice, int bit) { return (int)(choice >> bit & 1); }

/* A choice in which each bit is set one time in four. */
static unsigned long long choose(void)
{
    unsigned long long first = next_number();

    return first & next_number();
}

static void random_shorts(short *values, int count)
{
    while (count-- > 0)
        *values++ = (short)next_number();
}

/* ---- Entities ---- */

static int random_size(int narrow, int wide, int whole)
{
    int size = number_below(3);

    if (size == 0)
        return number_below(narrow);
    return size == 1 ? number_below(wide) : (int)(next_number() & (unsigned)whole);
}

static void random_entity(entity_state_t *state)
{
    memset(state, 0, sizeof(*state));
    vector_between(-4096, 4096, state->origin);
    vector_between(-360, 360, state->angles);
    vector_between(-4096, 4096, state->old_origin);
    state->modelindex = number_below(256);
    state->modelindex2 = number_below(256);
    state->modelindex3 = number_below(256);
    state->modelindex4 = number_below(256);
    state->frame = random_size(200, 32768, 0x7fff);
    state->skinnum = random_size(256, 65536, 0xffffffff);
    state->effects = random_size(256, 32768, 0xffffffff);
    state->renderfx = random_size(256, 32768, 0x3ffff);
    state->solid = number_below(65536);
    state->sound = number_below(256);
    state->event = number_below(2) ? number_below(256) : 0;
}

static void change_entity(entity_state_t *state)
{
    entity_state_t other;
    unsigned long long choice;
    int axis;

    random_entity(&other);
    choice = choose();
    for (axis = 0; axis < 3; axis++) {
        if (chosen(choice, axis))
            state->origin[axis] = other.origin[axis];
        if (chosen(choice, 3 + axis))
            state->angles[axis] = other.angles[axis];
    }
    if (chosen(choice, 6)) VectorCopy(other.old_origin, state->old_origin);
    if (chosen(choice, 7)) state->modelindex = other.modelindex;
    if (chosen(choice, 8)) state->modelindex2 = other.modelindex2;
    if (chosen(choice, 9)) state->modelindex3 = other.modelindex3;
    if (chosen(choice, 10)) state->modelindex4 = other.modelindex4;
    if (chosen(choice, 11)) state->frame = other.frame;
    if (chosen(choice, 12)) state->skinnum = other.skinnum;
    if (chosen(choice, 13)) state->effects = other.effects;
    if (chosen(choice, 14)) state->renderfx = other.renderfx;
    if (chosen(choice, 15)) state->solid = other.solid;
    if (chosen(choice, 16)) state->sound = other.sound;
    if (chosen(choice, 17)) state->event = other.event;
}

/* A solid is 16 bits, which id's client reads with a sign that it then ignores. */
void add_entity(entity_state_t *state)
{
    add_integer(state->number);
    add_vector(state->origin);
    add_vector(state->angles);
    add_vector(state->old_origin);
    add_integer(state->modelindex);
    add_integer(state->modelindex2);
    add_integer(state->modelindex3);
    add_integer(state->modelindex4);
    add_integer(state->frame);
    add_integer(state->skinnum);
    add_integer((int)state->effects);
    add_integer(state->renderfx);
    add_integer(state->solid & 0xffff);
    add_integer(state->sound);
    add_integer(state->event);
}

static int entity_item(void)
{
    entity_state_t from, to, result;
    unsigned bits;
    int force, is_new, number;

    random_entity(&from);
    to = from;
    change_entity(&to);
    if (number_below(8) == 0)
        to = from;
    from.number = to.number = number_below(MAX_EDICTS - 1) + 1;
    force = number_below(2);
    is_new = number_below(4) == 0;
    MSG_WriteDeltaEntity(&from, &to, &net_message, force, is_new);
    if (net_message.cursize) {
        number = CL_ParseEntityBits(&bits);
        CL_ParseDelta(&from, &result, number, (int)bits);
        add_entity(&result);
    }
    return net_message.cursize;
}

/* ---- Players ---- */

static void random_player(player_state_t *state)
{
    int index;

    memset(state, 0, sizeof(*state));
    state->pmove.pm_type = number_below(5);
    random_shorts(state->pmove.origin, 3);
    random_shorts(state->pmove.velocity, 3);
    state->pmove.pm_time = (byte)number_below(256);
    state->pmove.pm_flags = (byte)number_below(128);
    random_shorts(&state->pmove.gravity, 1);
    random_shorts(state->pmove.delta_angles, 3);
    vector_between(-360, 360, state->viewangles);
    vector_between(-32, 31.75f, state->viewoffset);
    vector_between(-60, 60, state->kick_angles);
    vector_between(-20, 20, state->gunangles);
    vector_between(-20, 20, state->gunoffset);
    state->gunindex = number_below(256);
    state->gunframe = number_below(256);
    for (index = 0; index < 4; index++)
        state->blend[index] = number_between(0, 1);
    state->fov = (float)(number_below(160) + 1);
    state->rdflags = number_below(16);
    random_shorts(state->stats, MAX_STATS);
}

static void change_player(player_state_t *state)
{
    player_state_t other;
    unsigned long long choice;
    int index;

    random_player(&other);
    choice = choose();
    if (chosen(choice, 0)) state->pmove.pm_type = other.pmove.pm_type;
    if (chosen(choice, 1)) state->pmove.origin[0] = other.pmove.origin[0];
    if (chosen(choice, 2)) state->pmove.velocity[2] = other.pmove.velocity[2];
    if (chosen(choice, 3)) state->pmove.pm_time = other.pmove.pm_time;
    if (chosen(choice, 4)) state->pmove.pm_flags = other.pmove.pm_flags;
    if (chosen(choice, 5)) state->pmove.gravity = other.pmove.gravity;
    if (chosen(choice, 6)) state->pmove.delta_angles[1] = other.pmove.delta_angles[1];
    if (chosen(choice, 7)) VectorCopy(other.viewangles, state->viewangles);
    if (chosen(choice, 8)) VectorCopy(other.viewoffset, state->viewoffset);
    if (chosen(choice, 9)) VectorCopy(other.kick_angles, state->kick_angles);
    if (chosen(choice, 10)) VectorCopy(other.gunangles, state->gunangles);
    if (chosen(choice, 11)) VectorCopy(other.gunoffset, state->gunoffset);
    if (chosen(choice, 12)) state->gunindex = other.gunindex;
    if (chosen(choice, 13)) state->gunframe = other.gunframe;
    if (chosen(choice, 14)) state->blend[3] = other.blend[3];
    if (chosen(choice, 15)) state->fov = other.fov;
    if (chosen(choice, 16)) state->rdflags = other.rdflags;
    for (index = 0; index < MAX_STATS; index++)
        if (chosen(choice, 32 + index))
            state->stats[index] = other.stats[index];
}

void add_player(player_state_t *state)
{
    int index;

    add_integer(state->pmove.pm_type);
    for (index = 0; index < 3; index++) {
        add_integer(state->pmove.origin[index]);
        add_integer(state->pmove.velocity[index]);
        add_integer(state->pmove.delta_angles[index]);
    }
    add_integer(state->pmove.pm_flags);
    add_integer(state->pmove.pm_time);
    add_integer(state->pmove.gravity);
    add_vector(state->viewangles);
    add_vector(state->viewoffset);
    add_vector(state->kick_angles);
    add_vector(state->gunangles);
    add_vector(state->gunoffset);
    add_integer(state->gunindex);
    add_integer(state->gunframe);
    for (index = 0; index < 4; index++)
        add_float(state->blend[index]);
    add_float(state->fov);
    add_integer(state->rdflags);
    for (index = 0; index < MAX_STATS; index++)
        add_integer(state->stats[index]);
}

static int player_item(void)
{
    player_state_t from, to, result;
    qboolean is_whole;

    random_player(&from);
    to = from;
    change_player(&to);
    is_whole = number_below(16) == 0;
    write_player(is_whole ? NULL : &from, &to, &net_message);
    MSG_ReadByte(&net_message); /* svc_playerinfo */
    read_player(is_whole ? NULL : &from, &result);
    add_player(&result);
    return net_message.cursize;
}

/* ---- Commands ---- */

static void random_command(usercmd_t *command)
{
    memset(command, 0, sizeof(*command));
    random_shorts(command->angles, 3);
    random_shorts(&command->forwardmove, 1);
    random_shorts(&command->sidemove, 1);
    random_shorts(&command->upmove, 1);
    command->buttons = (byte)next_number();
    command->impulse = (byte)next_number();
    command->msec = (byte)next_number();
    command->lightlevel = (byte)next_number();
}

void add_command(usercmd_t *command)
{
    int axis;

    for (axis = 0; axis < 3; axis++)
        add_integer(command->angles[axis]);
    add_integer(command->forwardmove);
    add_integer(command->sidemove);
    add_integer(command->upmove);
    add_integer(command->buttons);
    add_integer(command->impulse);
    add_integer(command->msec);
    add_integer(command->lightlevel);
}

static int command_item(void)
{
    usercmd_t from, to, result;
    unsigned long long choice;

    random_command(&from);
    random_command(&to);
    choice = choose();
    if (!chosen(choice, 0)) to.angles[0] = from.angles[0];
    if (!chosen(choice, 1)) to.angles[1] = from.angles[1];
    if (!chosen(choice, 2)) to.angles[2] = from.angles[2];
    if (!chosen(choice, 3)) to.forwardmove = from.forwardmove;
    if (!chosen(choice, 4)) to.sidemove = from.sidemove;
    if (!chosen(choice, 5)) to.upmove = from.upmove;
    if (!chosen(choice, 6)) to.buttons = from.buttons;
    if (!chosen(choice, 7)) to.impulse = from.impulse;
    MSG_WriteDeltaUsercmd(&net_message, &from, &to);
    MSG_ReadDeltaUsercmd(&net_message, &from, &result);
    add_command(&result);
    return net_message.cursize;
}

/* ---- The rows ---- */

static void write_rows(const char *kind, int first_seed, int (*item)(void))
{
    int block, index;

    for (block = 0; block < BLOCKS; block++) {
        int bytes = 0;

        seed = (unsigned)(first_seed + block);
        begin_digest();
        for (index = 0; index < ITEMS; index++) {
            int length;

            SZ_Init(&net_message, net_message_buffer, sizeof(net_message_buffer));
            length = item();
            add_integer(length);
            add_block(net_message_buffer, length);
            bytes += length;
            end_item(va("%s %i", kind, block), index);
        }
        printf("%s\t%i\t%i\t", kind, block, bytes);
        write_digest();
    }
}

void deltas_verb(void)
{
    start_client();
    printf("# seeded changes, 1,000 in a row: the bytes id's code wrote, and what it read from them\n"
           "kind\tblock\tbytes\tdigest\n");
    write_rows("entity", 0x5200, entity_item);
    write_rows("player", 0x5210, player_item);
    write_rows("command", 0x5220, command_item);
}
