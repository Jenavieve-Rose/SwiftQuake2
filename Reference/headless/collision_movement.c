/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * The verbs of refcollision that run pmove.c.
 *
 * What the player meets is put together as cl_pred.c does it: the map first, then each door, lift and monster's box.
 */
#include "collision_capture.h"
#include "retail.h"

/* ---- What the player meets ---- */

#define MOVERS 5

typedef struct { cmodel_t *model; vec3_t mins, maxs, origin, angles, velocity; } mover_t;

static cmodel_t *world;
static mover_t movers[MOVERS];

/* The map is 1 and the movers follow. Pmove only looks whether there is one. */
static struct edict_s *entity(int number) { return (struct edict_s *)(size_t)number; }

static int headnode_of(mover_t *mover)
{
    return mover->model ? mover->model->headnode : CM_HeadnodeForBox(mover->mins, mover->maxs);
}

static trace_t trace_all(vec3_t start, vec3_t mins, vec3_t maxs, vec3_t end)
{
    trace_t best = CM_BoxTrace(start, end, mins, maxs, 0, MASK_PLAYERSOLID);
    int index;

    if (best.fraction < 1)
        best.ent = entity(1);
    for (index = 0; index < MOVERS && !best.allsolid; index++) {
        mover_t *mover = &movers[index];
        trace_t trace = CM_TransformedBoxTrace(start, end, mins, maxs, headnode_of(mover), MASK_PLAYERSOLID,
                                               mover->origin, mover->model ? mover->angles : vec3_origin);

        if (trace.allsolid || trace.startsolid || trace.fraction < best.fraction) {
            trace.ent = entity(2 + index);
            trace.startsolid |= best.startsolid;
            best = trace;
        }
    }
    return best;
}

static int contents_all(vec3_t point)
{
    int index, contents = CM_PointContents(point, 0);

    for (index = 0; index < MOVERS; index++)
        if (movers[index].model)
            contents |= CM_TransformedPointContents(point, movers[index].model->headnode, movers[index].origin,
                                                    movers[index].angles);
    return contents;
}

/* Puts doors, lifts and two boxes near a place: beside it, under it, or where the map has them. */
static void place_movers(vec3_t center)
{
    int index, axis;

    for (index = 0; index < MOVERS; index++) {
        mover_t *mover = &movers[index];
        vec3_t mins, maxs;
        int way = number_below(3);

        memset(mover, 0, sizeof(*mover));
        if (index < MOVERS - 2 && CM_NumInlineModels() > 1) {
            mover->model = CM_InlineModel(va("*%d", 1 + number_below(CM_NumInlineModels() - 1)));
            VectorCopy(mover->model->mins, mins);
            VectorCopy(mover->model->maxs, maxs);
            if (number_below(4) == 0)
                mover->angles[1] = number_between(-180, 180);
        } else {
            VectorSet(mover->mins, -16, -16, -24);
            VectorSet(mover->maxs, 16, 16, 32);
            VectorCopy(mover->mins, mins);
            VectorCopy(mover->maxs, maxs);
        }
        vector_between(-160, 160, mover->origin);
        if (way == 0 && mover->model) {
            VectorClear(mover->origin);
        } else {
            for (axis = 0; axis < 3; axis++)
                mover->origin[axis] = mover->origin[axis] + center[axis] - (mins[axis] + maxs[axis]) * 0.5f;
            if (way == 1)
                mover->origin[2] = center[2] - 25 - maxs[2];
        }
        vector_between(-200, 200, mover->velocity);
    }
}

static void move_movers(int step, float seconds)
{
    int index, axis;

    for (index = 0; index < MOVERS; index++)
        for (axis = 0; axis < 3; axis++)
            movers[index].origin[axis] += (step / 25 & 1 ? -1 : 1) * movers[index].velocity[axis] * seconds;
}

/* ---- What comes out ---- */

static void add_result(pmove_t *pm)
{
    int index, axis;

    add_integer(pm->s.pm_type);
    for (axis = 0; axis < 3; axis++) {
        add_integer(pm->s.origin[axis]);
        add_integer(pm->s.velocity[axis]);
        add_integer(pm->s.delta_angles[axis]);
    }
    add_integer(pm->s.pm_flags);
    add_integer(pm->s.pm_time);
    add_integer(pm->s.gravity);
    add_integer(pm->numtouch);
    for (index = 0; index < pm->numtouch; index++)
        add_integer((int)(size_t)pm->touchents[index]);
    add_vector(pm->viewangles);
    add_float(pm->viewheight);
    add_vector(pm->mins);
    add_vector(pm->maxs);
    add_integer((int)(size_t)pm->groundentity);
    add_integer(pm->watertype);
    add_integer(pm->waterlevel);
}

static void run(pmove_t *pm)
{
    /* The game clears these for each command, and Pmove leaves them alone for a spectator. */
    VectorClear(pm->mins);
    VectorClear(pm->maxs);
    pm->trace = trace_all;
    pm->pointcontents = contents_all;
    Pmove(pm);
    add_result(pm);
}

/* ---- 100,000 commands ---- */

static const int speeds[8] = {0, 400, 400, 400, 200, -200, -400, 0};
static const int climbs[8] = {0, 0, 0, 0, 400, 400, -400, 20};
static const int durations[12] = {8, 10, 11, 12, 16, 16, 25, 33, 50, 100, 1, 0};
static const int gravities[8] = {800, 800, 800, 800, 800, 400, 100, -200};

static int turning; /* how far the player turns with each command */

/* Chooses what the player does for the next commands, and now and then what the game does to the player. */
static void begin_stretch(pmove_t *pm)
{
    int axis;

    pm->cmd.forwardmove = speeds[number_below(8)];
    pm->cmd.sidemove = speeds[number_below(8)] / 2;
    pm->cmd.upmove = climbs[number_below(8)];
    pm->cmd.msec = durations[number_below(12)];
    pm->cmd.angles[PITCH] = ANGLE2SHORT(number_below(181) - 90);
    turning = number_below(3) ? 0 : number_below(1024) - 512;
    pm->s.pm_type = PM_NORMAL;
    if (number_below(10) == 0)
        pm->s.pm_type = number_below(5);
    pm->s.gravity = gravities[number_below(8)];
    if (number_below(10) == 0)
        for (axis = 0; axis < 3; axis++)
            pm->s.velocity[axis] = number_below(16001) - 8000;
    if (number_below(20) == 0) {
        pm->s.pm_flags |= PMF_TIME_TELEPORT;
        pm->s.pm_time = 14;
    }
    if (number_below(20) == 0)
        for (axis = 0; axis < 3; axis++)
            pm->s.delta_angles[axis] = number_below(65536) - 32768;
}

/* 1,000 commands. The player gets a new place after every tenth stretch. */
static void movement_row(const char *map, int row)
{
    int command, left = 0, stretches = 0, axis;
    int ground = 0, water = 0, touches = 0, movers_ridden = 0;
    pmove_t pm;

    begin_digest();
    memset(&pm, 0, sizeof(pm));
    pm_airaccelerate = number_below(4) == 0;
    for (command = 0; command < 1000; command++) {
        if (left-- == 0) {
            if (stretches++ % 10 == 0) {
                spot_t spot;

                memset(&pm, 0, sizeof(pm));
                random_spot(&spot);
                for (axis = 0; axis < 3; axis++)
                    pm.s.origin[axis] = (int)(spot.origin[axis] * 8);
                pm.cmd.angles[YAW] = ANGLE2SHORT(spot.yaw);
                place_movers(spot.origin);
            }
            begin_stretch(&pm);
            left = number_below(20);
        }
        pm.cmd.angles[YAW] += turning;
        pm.snapinitial = number_below(8) == 0;
        run(&pm);
        end_item(map, row * 1000 + command);
        ground += pm.groundentity != NULL;
        water += pm.waterlevel > 0;
        touches += pm.numtouch > 0;
        movers_ridden += (size_t)pm.groundentity > 1;
        move_movers(command, pm.cmd.msec * 0.001f);
    }
    printf("%s\t%d\t%d\t%d\t%d\t%d\t", map, row, ground, movers_ridden, water, touches);
    write_digest();
}

void movement_verb(void)
{
    static const struct { const char *game, *map; } maps[10] = {
        {"baseq2", "maps/base1.bsp"}, {"baseq2", "maps/cool1.bsp"}, {"baseq2", "maps/city1.bsp"},
        {"baseq2", "maps/city3.bsp"}, {"baseq2", "maps/waste2.bsp"}, {"baseq2", "maps/q2dm4.bsp"},
        {"xatrix", "maps/xsewer2.bsp"}, {"xatrix", "maps/badlands.bsp"}, {"rogue", "maps/rammo2.bsp"},
        {"rogue", "maps/rdm7.bsp"},
    };
    int index, row;

    printf("# id's Pmove after each of 1,000 seeded commands. The counts are of the commands after which the player\n"
           "# stood on something, stood on something that moves, was in a liquid, and had touched something\n");
    printf("map\trow\tground\tmovers\twater\ttouches\tsha256\n");
    for (index = 0; index < 10; index++) {
        unsigned checksum;

        choose_game(maps[index].game);
        world = CM_LoadMap((char *)maps[index].map, false, &checksum);
        read_spots((char *)maps[index].map);
        for (row = 0; row < 10; row++) {
            seed = 0x4500 + index * 10 + row;
            movement_row(maps[index].map, row);
        }
    }
}

/* ---- Bad places and extreme numbers ---- */

static short any_short(void) { return (short)next_number(); }

static void edge_case(void)
{
    static const int lengths[6] = {0, 1, 7, 250, 255, 16};
    pmove_t pm;
    vec3_t center;
    int axis;

    memset(&pm, 0, sizeof(pm));
    for (axis = 0; axis < 3; axis++) {
        center[axis] = number_between(world->mins[axis], world->maxs[axis]);
        pm.s.origin[axis] = (int)(center[axis] * 8);
        pm.s.velocity[axis] = any_short();
        pm.s.delta_angles[axis] = any_short();
        pm.cmd.angles[axis] = any_short();
    }
    pm.cmd.forwardmove = any_short();
    pm.cmd.sidemove = any_short();
    pm.cmd.upmove = any_short();
    pm.cmd.msec = lengths[number_below(6)];
    pm.s.pm_type = number_below(5);
    pm.s.pm_flags = number_below(128);
    pm.s.pm_time = number_below(2) ? 0 : number_below(256);
    pm.s.gravity = any_short();
    pm.snapinitial = number_below(2);
    if (number_below(2)) /* as fast as the game lets a player be */
        for (axis = 0; axis < 3; axis++)
            pm.s.velocity[axis] /= 4;
    place_movers(center);
    run(&pm);
}

void edges_verb(void)
{
    static const struct { const char *game, *map; } maps[2] = {
        {"baseq2", "maps/base1.bsp"}, {"rogue", "maps/rammo2.bsp"},
    };
    int index, row, step;

    printf("# id's Pmove for single commands from places that are mostly rock, with any numbers\n");
    printf("map\tfirst\tsha256\n");
    for (index = 0; index < 2; index++) {
        unsigned checksum;

        choose_game(maps[index].game);
        world = CM_LoadMap((char *)maps[index].map, false, &checksum);
        seed = 0x4600 + index;
        pm_airaccelerate = 0;
        for (row = 0; row < 10; row++) {
            begin_digest();
            for (step = 0; step < 500; step++) {
                edge_case();
                end_item(maps[index].map, row * 500 + step);
            }
            printf("%s\t%d\t", maps[index].map, row * 500);
            write_digest();
        }
    }
}
