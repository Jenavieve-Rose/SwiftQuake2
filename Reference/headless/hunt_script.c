/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * What refplay's only client and its operator do among monsters. Four kinds of play:
 *
 * PLAY_HUNT   A player goes through a retail map, fights, and is put near one monster after the other.
 * PLAY_ARENA  A monster alone with the player: it stands and walks, sees the player, attacks from every distance, is
 *             hurt, dies and falls to pieces.
 * PLAY_BRAWL  Several monsters, whom the operator turns against each other. The player isn't noticed.
 * PLAY_TOUR   A player goes through the maps of a unit and back.
 *
 * Every number is drawn by a statement of its own, so that HunterScript of the Swift tests draws the same.
 */
#include <math.h>
#undef true
#undef false

#include "../server/server.h"
#include "game_script.h"
#include "play_script.h"
#include "seeded_digest.h"

#define COUNT(list) ((int)(sizeof(list) / sizeof((list)[0])))
#define ARENA_ROUND 400


/* ---- Who is there ---- */

static qboolean is_living_monster(const edict_t *entity)
{
    return entity->inuse && (entity->svflags & SVF_MONSTER) && !(entity->svflags & SVF_DEADMONSTER)
        && entity->solid != SOLID_NOT;
}

/* One of the monsters that live, by chance, or 0. */
static int draw_monster(void)
{
    int index, count = 0, choice;

    for (index = 1; index < ge->num_edicts; index++)
        count += is_living_monster(EDICT_NUM(index));
    if (!count)
        return 0;
    choice = number_below(count);
    for (index = 1; index < ge->num_edicts; index++)
        if (is_living_monster(EDICT_NUM(index)) && choice-- == 0)
            return index;
    return 0;
}

/* The first monster, alive or not, or 0. */
static int first_monster(void)
{
    int index;

    for (index = 1; index < ge->num_edicts; index++)
        if (EDICT_NUM(index)->inuse && (EDICT_NUM(index)->svflags & SVF_MONSTER))
            return index;
    return 0;
}

static float distance_between(const edict_t *self, const edict_t *other)
{
    float x = other->s.origin[0] - self->s.origin[0], y = other->s.origin[1] - self->s.origin[1];
    float z = other->s.origin[2] - self->s.origin[2];

    return x * x + y * y + z * z;
}

/* The nearest monster that lives and that the player sees, or 0. */
static int nearest_seen_monster(void)
{
    edict_t *self = EDICT_NUM(1);
    int index, nearest = 0;
    float best = 0;

    for (index = 2; index < ge->num_edicts; index++) {
        edict_t *other = EDICT_NUM(index);
        float distance;

        if (!is_living_monster(other))
            continue;
        distance = distance_between(self, other);
        if (nearest && distance >= best)
            continue;
        if (SV_Trace(self->s.origin, NULL, NULL, other->s.origin, self, MASK_OPAQUE).fraction < 1)
            continue;
        nearest = index;
        best = distance;
    }
    return nearest;
}

static qboolean is_playing(void)
{
    return svs.clients[0].state == cs_spawned && EDICT_NUM(1)->client->ps.pmove.pm_type == PM_NORMAL;
}

/* Puts the player beside a monster, as far away as there is room, in a direction in degrees. */
static void approach(int monster, int degrees, int distance)
{
    edict_t *player = EDICT_NUM(1), *place = EDICT_NUM(monster);
    double radians = degrees * (M_PI / 180);
    vec3_t end;
    trace_t trace;

    if (!monster || !is_playing())
        return;
    end[0] = (float)(place->s.origin[0] + cos(radians) * distance);
    end[1] = (float)(place->s.origin[1] + sin(radians) * distance);
    end[2] = place->s.origin[2] + 8;
    trace = SV_Trace(place->s.origin, player->mins, player->maxs, end, place, MASK_PLAYERSOLID);
    if (trace.startsolid || trace.allsolid)
        return;
    VectorCopy(trace.endpos, player->s.origin);
}

/* ---- The client ---- */

static const char *const weapons[] = {
    "Blaster", "Shotgun", "Super Shotgun", "Machinegun", "Chaingun", "Grenades", "Grenade Launcher",
    "Rocket Launcher", "HyperBlaster", "Railgun", "BFG10K",
};

static const char *const typed[] = {
    "give all", "give all", "give ammo", "give weapons", "give Shells 20", "give Quad Damage", "use Quad Damage",
    "give Silencer", "use Silencer", "give Power Shield", "use Power Shield", "give Invulnerability",
    "use Invulnerability", "inven", "invnext", "invuse", "weapprev", "weapnext", "drop Shells", "wave 0", "help",
};

const char *draw_hunter_command(int kind, int step)
{
    int choice;

    if (kind == PLAY_ARENA) {
        int moment = step % ARENA_ROUND;

        return moment == 25 || moment == 90 ? "notarget" : NULL;
    }
    if (kind == PLAY_BRAWL)
        return step == 25 ? "notarget" : NULL;
    if (kind == PLAY_HUNT && (step == 3000 || step == 3300))
        return "notarget";
    if (number_below(25))
        return NULL;
    if (number_below(3)) {
        choice = number_below(COUNT(weapons));
        return va("use %s", weapons[choice]);
    }
    choice = number_below(COUNT(typed));
    return typed[choice];
}

void draw_hunter_move(int kind, int step, play_habit_t *habit, usercmd_t *next)
{
    edict_t *target;

    if (kind == PLAY_ARENA || kind == PLAY_BRAWL) {
        int moment = step % ARENA_ROUND;

        /* The shot is heard. */
        if (kind == PLAY_ARENA && moment > 92 && moment < 96)
            next->buttons = BUTTON_ATTACK | BUTTON_ANY;
        return;
    }
    if (habit->steps-- <= 0) {
        habit->steps = 1 + number_below(20);
        habit->forward = number_below(4) * 200 - 200;
        habit->side = number_below(3) * 200 - 200;
        habit->up = number_below(5) == 0 ? 200 : 0;
        if (number_below(9) == 0)
            habit->up = -200;
        habit->buttons = number_below(3) ? BUTTON_ATTACK : 0;
        if (number_below(4) == 0)
            habit->buttons |= BUTTON_USE;
        habit->target = number_below(5) ? nearest_seen_monster() : 0;
    }
    next->forwardmove = habit->forward;
    next->sidemove = habit->side;
    next->upmove = habit->up;
    next->buttons = habit->buttons;
    next->angles[PITCH] = (short)(number_below(8192) - 4096);
    next->angles[YAW] = (short)(number_below(65536) - 32768);
    target = EDICT_NUM(habit->target);
    if (habit->target && target->inuse)
        aim_at(target->s.origin, next);
    if (next->buttons)
        next->buttons |= BUTTON_ANY;
}

/* ---- The operator ---- */

/* A player who dies begins again a little later. */
static void begin_again(const char *map, int step)
{
    static int dead_steps;

    if (step == 1)
        dead_steps = 0;
    if (svs.clients[0].state == cs_spawned && EDICT_NUM(1)->client->ps.pmove.pm_type >= PM_DEAD)
        dead_steps++;
    if (dead_steps == 60) {
        dead_steps = 0;
        Cmd_ExecuteString(va("map %s", map));
    }
}

static void approach_someone(void)
{
    int monster = draw_monster(), degrees = number_below(360), distance = 48 + number_below(600);

    approach(monster, degrees, distance);
}

static void lead_hunt(int step, const char *map)
{
    if (number_below(40) == 0)
        approach_someone();
    if (number_below(60) == 0)
        move_someone();
    if (step % 20 == 0 && is_playing())
        play_functions->heal(1);
    begin_again(map, step);
}

/* What happens in each round of the arena, by the step within it. */
static void lead_arena(int step)
{
    static const int distances[] = {50, 90, 200, 400, 700};
    int moment = step % ARENA_ROUND, monster = first_monster();

    if (moment % 10 == 0 && is_playing())
        play_functions->heal(1);
    if (moment == 40) {
        int index;

        for (index = 2; index < ge->num_edicts; index++)
            if (EDICT_NUM(index)->svflags & SVF_MONSTER)
                play_functions->set_off(index, 1);
    }
    if (moment > 90 && moment < 340 && moment % 20 == 12) {
        int choice = number_below(COUNT(distances)), degrees = number_below(360), is_in_front = number_below(3);

        if (monster && is_in_front)
            degrees = (int)EDICT_NUM(monster)->s.angles[YAW];
        approach(monster, degrees, distances[choice]);
    }
    if (!monster || !is_playing())
        return;
    if (moment >= 240 && moment < 340 && moment % 10 == 5) {
        int damage = 1 + number_below(step / ARENA_ROUND % 2 ? 160 : 60);

        play_functions->strike(monster, 1, damage);
    }
    if (moment == 300)
        play_functions->weaken(monster, 40);
    if (moment == 340)
        play_functions->weaken(monster, 5);
    if (moment > 340 && moment < 380 && moment % 4 == 0)
        play_functions->strike(monster, 1, 20 + step / 4 % 20);
    if (moment == 385)
        play_functions->strike(monster, 1, 500);
}

/* A monster that lives, by chance, but never the first: that one is a medic, who has work to do. */
static int draw_fighter(void)
{
    int monster = draw_monster();

    return monster == first_monster() ? 0 : monster;
}

/* Every other 200 steps are quiet, so that the medic looks for the dead. */
static void lead_brawl(int step)
{
    int one, other;

    if (step < 40)
        return;
    if (step % 10 == 0) {
        one = draw_monster();
        if (one)
            play_functions->heal(one);
    }
    if (step / 200 % 2)
        return;
    if (step % 15 == 0) {
        int damage = 1 + number_below(30);

        one = draw_fighter();
        other = draw_fighter();
        if (one && other)
            play_functions->strike(one, other, damage);
    }
    if (step % 60 == 0) {
        one = draw_fighter();
        other = draw_fighter();
        if (one && other) {
            play_functions->weaken(one, 1);
            play_functions->strike(one, other, 10);
        }
    }
}

/* The maps of the first unit, there and back. */
static void lead_tour(int step)
{
    static const char *const way[] = {"base2$", "base1$", "base2$", "base3$", "train$", "base3$", "base2$", "base1$", "base2$", "bunk1$"};
    int leg = step / 400 - 1;

    if (number_below(60) == 0)
        approach_someone();
    if (step % 10 == 0 && is_playing())
        play_functions->heal(1);
    if (step % 400 == 0 && leg < COUNT(way) && is_playing())
        play_functions->leave(way[leg], 1);
}

void operate_hunt(int kind, int step, const char *map)
{
    if (kind == PLAY_HUNT)
        lead_hunt(step, map);
    else if (kind == PLAY_ARENA)
        lead_arena(step);
    else if (kind == PLAY_BRAWL)
        lead_brawl(step);
    else
        lead_tour(step);
}
