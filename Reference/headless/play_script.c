/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * What refplay's clients and its operator do when they play id's own game: they run, shoot, type commands and are put
 * among the entities of the map. Every number is drawn by a statement of its own, so that the Swift tests draw the same.
 */
#include <dlfcn.h>
#include <math.h>
#undef true
#undef false

#include "../server/server.h"
#include "game_script.h"
#include "play_script.h"
#include "reference.h"
#include "seeded_digest.h"
#include "state_digest.h"

#define COUNT(list) ((int)(sizeof(list) / sizeof((list)[0])))

static const char *const weapons[] = {
    "Blaster", "Shotgun", "Super Shotgun", "Machinegun", "Chaingun", "Grenades", "Grenade Launcher",
    "Rocket Launcher", "HyperBlaster", "Railgun", "BFG10K",
};

/* What a player types who is in the middle of a game. */
static const char *const typed[] = {
    "give all", "give all", "give all", "give health 100", "give health 100", "give health", "give weapons",
    "give ammo", "give armor", "give Shells 20", "give Power Shield", "give Quad Damage", "give Invulnerability",
    "give Silencer", "give Rebreather", "give Environment Suit", "give Jacket Armor", "give Nothing", "god", "noclip",
    "notarget", "use Quad Damage", "use Invulnerability", "use Silencer", "use Rebreather", "use Environment Suit",
    "use Power Shield", "use Power Screen", "use Data CD", "use Nothing", "use", "inven", "inven", "invnext", "invprev",
    "invnextw", "invprevw", "invnextp", "invprevp", "invuse", "invdrop", "weapprev", "weapnext", "weaplast",
    "drop Shells", "drop Shotgun", "drop Chaingun", "drop Railgun", "drop Blaster", "drop Nothing", "help", "help",
    "score", "score", "putaway", "wave 0", "wave 1", "wave 2", "wave 3", "wave 4", "kill", "players", "playerlist",
    "chasenext", "nothing at all",
};

/* What a player types who mostly talks. */
static const char *const said[] = {
    "say hello there", "say hello there", "say \"in quotes\"", "say", "say_team to the flag", "say_team \"to us\"",
    "one two three", "players", "playerlist", "score", "kill", "disconnect", "invnext", "invprev", "wave 1",
    "say a long text that goes on and on, far beyond what fits into one line of the screen, so that the game has to cut it off somewhere after a hundred and fifty characters, which is here",
};

char *own_entities;
const struct game_script *play_functions;
static void (*spawn_entities)(char *map, char *text, char *spawn_point);

static void spawn_own_entities(char *map, char *text, char *spawn_point)
{
    spawn_entities(map, own_entities ? own_entities : text, spawn_point);
}

void find_played_game(void *functions)
{
    game_export_t *game = functions;

    find_state();
    play_functions = dlsym(reference_game_library, "reference_game_script");
    spawn_entities = game->SpawnEntities;
    game->SpawnEntities = spawn_own_entities;
    *(unsigned *)dlsym(reference_game_library, "reference_game_rand_state") = 1;
    *reference_game_calls = 0;
}

void draw_settings(int kind, int number, char *text)
{
    static const char *const skins[] = {"male/grunt", "female/athena", "male/sniper", "cyborg/oni911"};
    static const char *const passwords[] = {"", "\\password\\sesame", "\\password\\wrong"};
    int version = number_below(10), skin = number_below(COUNT(skins)), hand = number_below(3);
    static const char *const genders[] = {"male", "female", "none"};
    static const char *const wishes[] = {"1", "sesame", "0", "0", "0", "0"};
    int fov = number_below(200), watches = number_below(COUNT(wishes)), password = number_below(COUNT(passwords));

    sprintf(text, "\\gender\\%s\\name\\player%i_%i\\skin\\%s\\hand\\%i\\fov\\%i\\rate\\25000\\msg\\%i", genders[version % 3], number, version, skins[skin],
            hand, fov, kind == PLAY_CHAT ? version % 4 : 0);
    if (kind == PLAY_FRAGS || kind == PLAY_CHAT)
        strcat(strcat(text, "\\spectator\\"), wishes[watches]);
    if (kind == PLAY_CHAT)
        strcat(text, passwords[password]);
}

/*
 * The armoury: one player fires a weapon for ROUND steps at the other or at the wall, and then the next weapon. In one
 * of the times through all the weapons the player fires them at the floor, and doesn't let go of the trigger.
 */
#define ROUND 80
#define SELF_CYCLE 3

const char *draw_command(int kind, int number, int step)
{
    int choice, chance = kind == PLAY_CHAT ? 6 : 10;

    if (kind >= PLAY_HUNT)
        return draw_hunter_command(kind, step);
    if (kind == PLAY_ARMOURY) {
        int round = step / ROUND, moment = step % ROUND;

        if (number)
            return moment == 3 ? "give Quad Damage" : moment == 6 ? "use Quad Damage" : moment == 30 ? "give health 5" : NULL;
        if (moment == 1)
            return "give all";
        if (moment == 7 && round / COUNT(weapons) == SELF_CYCLE)
            return "give health 5";
        if (moment == 3)
            return va("use %s", weapons[round % COUNT(weapons)]);
        if (moment == 5 && round / COUNT(weapons) % 3 == 1)
            return "use Quad Damage";
        if (moment == 5 && round / COUNT(weapons) % 3 == 2)
            return "use Silencer";
        return NULL;
    }
    if (kind == PLAY_GUESTS && step == 570)
        return "kill";
    if (number_below(chance))
        return NULL;
    if (kind == PLAY_CHAT) {
        choice = number_below(COUNT(said));
        return said[choice];
    }
    if (number_below(3) == 0) {
        choice = number_below(COUNT(weapons));
        return va("use %s", weapons[choice]);
    }
    choice = number_below(COUNT(typed));
    if (kind == PLAY_WET && (choice < 3 || !strcmp(typed[choice], "give ammo")))
        return "give weapons"; /* so that they run out of ammunition */
    return typed[choice];
}

/* ---- Where everyone is ---- */

/* The place of a client among the server's, or -1. */
static int slot_of(int number)
{
    int slot;

    for (slot = 0; slot < maxclients->value; slot++) {
        const client_t *client = &svs.clients[slot];

        if (client->state == cs_spawned
            && (maxclients->value == 1 || client->netchan.remote_address.ip[3] == 1 + number))
            return slot;
    }
    return -1;
}

/* The nearest other player, or NULL. */
static edict_t *nearest_player(const edict_t *self)
{
    edict_t *nearest = NULL;
    float best = 0;
    int slot, axis;

    for (slot = 0; slot < maxclients->value; slot++) {
        edict_t *other = EDICT_NUM(slot + 1);
        float distance = 0;

        if (other == self || !other->inuse || svs.clients[slot].state != cs_spawned)
            continue;
        for (axis = 0; axis < 3; axis++) {
            float part = other->s.origin[axis] - self->s.origin[axis];

            distance += part * part;
        }
        if (!nearest || distance < best) {
            nearest = other;
            best = distance;
        }
    }
    return nearest;
}

static short turn(double radians) { return (short)(int)(radians * (32768 / M_PI)); }

void aim_at(const float *point, usercmd_t *next)
{
    edict_t *self = EDICT_NUM(1);
    double x = (double)point[0] - self->s.origin[0];
    double y = (double)point[1] - self->s.origin[1];
    double z = (double)point[2] - self->s.origin[2];

    next->angles[PITCH] = turn(-atan2(z, sqrt(x * x + y * y))) - self->client->ps.pmove.delta_angles[PITCH];
    next->angles[YAW] = turn(atan2(y, x)) - self->client->ps.pmove.delta_angles[YAW];
}

/* Turns the movement to the nearest player. */
static void aim(int number, usercmd_t *next)
{
    int slot = slot_of(number);
    edict_t *self, *other;
    double x, y, z;

    if (slot < 0)
        return;
    self = EDICT_NUM(slot + 1);
    other = nearest_player(self);
    if (!other)
        return;
    x = (double)other->s.origin[0] - self->s.origin[0];
    y = (double)other->s.origin[1] - self->s.origin[1];
    z = (double)other->s.origin[2] - self->s.origin[2];
    next->angles[PITCH] = turn(-atan2(z, sqrt(x * x + y * y))) - self->client->ps.pmove.delta_angles[PITCH];
    next->angles[YAW] = turn(atan2(y, x)) - self->client->ps.pmove.delta_angles[YAW];
}

void draw_move(int kind, int number, int step, play_habit_t *habit, usercmd_t *next)
{
    if (kind >= PLAY_HUNT) {
        draw_hunter_move(kind, step, habit, next);
        return;
    }
    if (kind == PLAY_ARMOURY) {
        int round = step / ROUND, moment = step % ROUND;

        if (number) { /* comes back to life */
            next->buttons = moment < 2 ? BUTTON_ATTACK : 0;
            return;
        }
        next->buttons = moment > 10 && moment < 70 ? BUTTON_ATTACK : 0;
        aim(number, next);
        if (round / COUNT(weapons) == SELF_CYCLE) {
            next->buttons = moment > 10 || moment < 2 ? BUTTON_ATTACK : 0;
            next->angles[PITCH] += 16000;
        } else if (round % 2)
            next->angles[YAW] += 16384;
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
        habit->aims = number_below(3);
        if (kind == PLAY_WET && !habit->forward) { /* stays, and drowns */
            habit->steps = 300;
            habit->side = 0;
            habit->up = -200;
        }
    }
    next->forwardmove = habit->forward;
    next->sidemove = habit->side;
    next->upmove = habit->up;
    next->buttons = habit->buttons;
    next->angles[PITCH] = (short)(number_below(8192) - 4096);
    next->angles[YAW] = (short)(number_below(65536) - 32768);
    if (habit->aims)
        aim(number, next);
    if (next->buttons)
        next->buttons |= BUTTON_ANY;
}

/* ---- The operator ---- */

/* Whose triggers, items and doors then work. */
void move_someone(void)
{
    int slot = number_below((int)maxclients->value), entity = 1 + number_below(ge->num_edicts - 1), axis;
    edict_t *player = EDICT_NUM(slot + 1), *place = EDICT_NUM(entity);

    if (svs.clients[slot].state != cs_spawned || !place->inuse || place == player)
        return;
    if (player->client->ps.pmove.pm_type != PM_NORMAL)
        return;
    for (axis = 0; axis < 3; axis++)
        player->s.origin[axis] = (place->absmin[axis] + place->absmax[axis]) * 0.5f;
}

/* Puts a player into water, slime or lava. */
static void drown_someone(void)
{
    int slot = number_below((int)maxclients->value), count;
    edict_t *player = EDICT_NUM(slot + 1);

    for (count = 0; count < 300; count++) {
        vec3_t place;
        int axis;

        for (axis = 0; axis < 3; axis++)
            place[axis] = number_between(sv.models[1]->mins[axis], sv.models[1]->maxs[axis]);
        if (!(SV_PointContents(place) & MASK_WATER))
            continue;
        if (svs.clients[slot].state == cs_spawned && player->client->ps.pmove.pm_type == PM_NORMAL)
            VectorCopy(place, player->s.origin);
        return;
    }
}

/* Puts the two players of the armoury back onto their places. */
static void face_each_other(void)
{
    static const float places[2][3] = {{-392, 840, -104}, {-232, 840, -104}};
    int slot, axis;

    for (slot = 0; slot < 2; slot++)
        for (axis = 0; axis < 3; axis++)
            if (svs.clients[slot].state == cs_spawned)
                EDICT_NUM(slot + 1)->s.origin[axis] = places[slot][axis];
}

static void change_rules(int step)
{
    static const char *const flags[] = {"0", "16388", "1544", "320", "144", "40962", "2049", "1024"};

    if (step % 400 == 0)
        Cvar_Set("dmflags", (char *)flags[step / 400 % COUNT(flags)]);
    if (step == 3000)
        Cvar_Set("timelimit", "0.01");
    if (step == 3300)
        Cvar_Set("timelimit", "0");
    if (step == 3500)
        Cvar_Set("fraglimit", "1");
}

static void guard_the_door(int step)
{
    if (step == 200)
        Cmd_ExecuteString("sv addip 10.0.0.3");
    if (step == 500)
        Cmd_ExecuteString("sv removeip 10.0.0.3");
    if (step == 600)
        Cmd_ExecuteString("sv addip 10.0.0.2");
    if (step == 700)
        Cvar_Set("filterban", "0");
    if (step == 1000)
        Cvar_Set("filterban", "1");
    if (step == 1200)
        Cvar_Set("password", "sesame");
    if (step == 1300)
        Cvar_Set("spectator_password", "sesame");
    if (step == 1400)
        Cvar_Set("dmflags", "64");
    if (step == 1500)
        Cvar_Set("maxspectators", "1");
    if (step == 1600) {
        Cvar_Set("password", "none");
        Cvar_Set("spectator_password", "");
    }
    if (step == 1700)
        Cvar_Set("timelimit", "0.01");
    if (step == 1900)
        Cvar_Set("timelimit", "0");
}

void operate_game(int kind, int step, const char *map)
{
    static int dead_steps;

    if (kind >= PLAY_HUNT) {
        operate_hunt(kind, step, map);
        return;
    }
    if (step == 1) {
        dead_steps = 0;
        if (kind == PLAY_ARMOURY)
            Cvar_Set("dmflags", "16384"); /* a dead player leaves the quad damage behind */
    }
    if (kind == PLAY_ARMOURY) {
        if (step % ROUND == 8)
            face_each_other();
        return;
    }
    if (kind == PLAY_FRAGS)
        change_rules(step);
    if (kind == PLAY_CHAT)
        guard_the_door(step);
    if (kind == PLAY_WET && number_below(40) == 0)
        drown_someone();
    if (kind == PLAY_GUESTS && step == 600)
        Cmd_ExecuteString("gamemap \"jail3$security\"");
    if (kind != PLAY_CHAT && number_below(kind == PLAY_TOGETHER ? 8 : 30) == 0)
        move_someone();
    if (kind != PLAY_ALONE)
        return;
    /* A player alone who dies loads a saved game, which comes in Phase 9, so the operator begins the map again. */
    if (svs.clients[0].state == cs_spawned && EDICT_NUM(1)->client->ps.pmove.pm_type >= PM_DEAD)
        dead_steps++;
    if (dead_steps == 60) {
        dead_steps = 0;
        Cmd_ExecuteString(va("map %s", map));
    }
}
