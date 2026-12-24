/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * What a capture program does to id's game from outside: a player who uses, touches and hurts what is in a map, takes
 * items, and is hit. Built into the game library beside id's files. GameScript of the Swift tests does the same.
 */
#include "../game/g_local.h"
#include "game_script.h"

void ED_CallSpawn(edict_t *ent);
void G_TouchTriggers(edict_t *ent);

/* The entities that every level has first: the world, the players, their bodies and the trail. */
#define FIXED_ENTITIES (game.maxclients + 1 + BODY_QUEUE_SIZE + 8)
#define BODY_QUEUE_SIZE 8

static edict_t *monster, *thing;
static edict_t *item_entity;

static void no_pain(edict_t *self, edict_t *other, float kick, int damage) {}
static void no_death(edict_t *self, edict_t *inflictor, edict_t *attacker, int damage, vec3_t point) {}

/* Weapons and the end of a level come in Phase 8. */
static qboolean is_left_out(edict_t *self)
{
    return !strcmp(self->classname, "target_changelevel") || (self->item && (self->item->flags & IT_WEAPON));
}

static void begin(const float *place)
{
    edict_t *player = &g_edicts[1], *start;
    client_persistant_t *pers;
    int index;

    for (index = game.maxclients + 1; index < globals.num_edicts; index++)
        if (g_edicts[index].inuse && is_left_out(&g_edicts[index]))
            G_FreeEdict(&g_edicts[index]);
    player->client = &game.clients[0];
    player->inuse = true;
    player->s.number = player - g_edicts; /* as ClientBegin does */
    player->classname = "player";
    player->health = player->max_health = 100;
    player->takedamage = DAMAGE_AIM;
    player->movetype = MOVETYPE_WALK;
    player->mass = 200;
    player->gravity = 1;
    player->solid = SOLID_BBOX;
    player->clipmask = MASK_PLAYERSOLID;
    player->pain = no_pain;
    player->die = no_death;
    VectorSet(player->mins, -16, -16, -24);
    VectorSet(player->maxs, 16, 16, 32);
    pers = &player->client->pers;
    strcpy(pers->netname, "ranger");
    strcpy(pers->userinfo, "\\skin\\male/grunt");
    pers->selected_item = -1; /* nothing */
    pers->max_bullets = 200;
    pers->max_shells = 100;
    pers->max_rockets = 50;
    pers->max_grenades = 50;
    pers->max_cells = 200;
    pers->max_slugs = 50;
    for (index = 0; index < game.num_items; index++)
        pers->inventory[index] = (itemlist[index].flags & IT_KEY) != 0;
    if (place) {
        VectorCopy(place, player->s.origin);
    } else {
        start = G_Find(NULL, FOFS(classname), "info_player_start");
        if (!start)
            start = G_Find(NULL, FOFS(classname), "info_player_deathmatch");
        VectorCopy(start->s.origin, player->s.origin);
        player->s.origin[2] += 9;
    }
    gi.linkentity(player);
}

/* A full level ends the game. In some maps relays set each other off for ever, once a player sets off everything. */
static void stop_delays(void)
{
    int index;

    for (index = FIXED_ENTITIES; index < globals.num_edicts; index++)
        if (g_edicts[index].inuse && !strcmp(g_edicts[index].classname, "DelayedUse"))
            G_FreeEdict(&g_edicts[index]);
}

static void do_deed(int entity, int deed, int is_near)
{
    edict_t *player = &g_edicts[1], *self = &g_edicts[entity];

    player->health = 100;
    if (globals.num_edicts > 900)
        stop_delays();
    if (entity <= game.maxclients || !self->inuse)
        return;
    if (is_near) {
        int axis;

        for (axis = 0; axis < 3; axis++)
            player->s.origin[axis] = (self->absmin[axis] + self->absmax[axis]) * 0.5f;
        gi.linkentity(player);
        G_TouchTriggers(player);
        if (!self->inuse)
            return;
    }
    if (deed == DEED_USE && self->use) {
        self->use(self, player, player);
    } else if (deed == DEED_TOUCH && self->touch) {
        self->touch(self, player, NULL, NULL);
    } else if (deed == DEED_HURT && self->takedamage) {
        vec3_t direction = {1, 0, 0};

        T_Damage(self, player, player, direction, player->s.origin, vec3_origin, 40, 50, 0, MOD_SHOTGUN);
    }
}

/* ---- Items ---- */

static int item_count(void) { return game.num_items; }

/* fill: 0 for a player who is hurt and has nothing, 1 for one with a little, 2 for one with all there is. */
static void fill_player(int fill)
{
    static const int healths[] = {50, 100, 160};
    gclient_t *client = g_edicts[1].client;
    int index;

    g_edicts[1].health = healths[fill];
    g_edicts[1].max_health = 100;
    g_edicts[1].flags &= ~FL_POWER_ARMOR;
    for (index = 1; index < game.num_items; index++) {
        int flags = itemlist[index].flags;

        client->pers.inventory[index] = fill == 0 ? 0 : flags & IT_AMMO ? (fill == 1 ? 7 : 1000) : fill - 1;
    }
    if (fill)
        client->pers.inventory[ITEM_INDEX(FindItem(fill == 1 ? "Jacket Armor" : "Body Armor"))] = 30;
    client->pers.max_bullets = client->pers.max_cells = 200;
    client->pers.max_shells = 100;
    client->pers.max_rockets = client->pers.max_grenades = client->pers.max_slugs = 50;
    client->pers.selected_item = -1;
    client->pers.power_cubes = 0;
}

static void handle_item(int item, int fill, int step)
{
    static char *healths[] = {"item_health", "item_health_small", "item_health_large", "item_health_mega"};
    edict_t *player = &g_edicts[1];
    gitem_t *kind = item < game.num_items ? &itemlist[item] : FindItem("Health");
    qboolean has = player->client->pers.inventory[ITEM_INDEX(kind)] > 0;
    int index;

    if (step < 4 && !kind->world_model && kind != FindItem("Health"))
        return; /* the blaster, which can't lie in a level */
    if (step == 0) {
        fill_player(fill);
        item_entity = G_Spawn();
        item_entity->classname = item < game.num_items ? kind->classname : healths[item - game.num_items];
        VectorCopy(player->s.origin, item_entity->s.origin);
        ED_CallSpawn(item_entity);
    } else if (step == 1) {
        if (item_entity->inuse && item_entity->touch && !(kind->flags & IT_WEAPON))
            item_entity->touch(item_entity, player, NULL, NULL);
    } else if (step == 2) {
        if (has && kind->use && !(kind->flags & IT_WEAPON))
            kind->use(player, kind);
    } else if (step == 3) {
        if (has && kind->drop && !(kind->flags & IT_WEAPON))
            kind->drop(player, kind);
    } else {
        for (index = FIXED_ENTITIES; index < globals.num_edicts; index++)
            if (g_edicts[index].inuse)
                G_FreeEdict(&g_edicts[index]);
    }
}

/* ---- Hits ---- */

static edict_t *place_target(char *name, float distance)
{
    edict_t *target = G_Spawn();

    target->classname = name;
    VectorCopy(g_edicts[1].s.origin, target->s.origin);
    target->s.origin[0] += distance;
    VectorSet(target->mins, -16, -16, -24);
    VectorSet(target->maxs, 16, 16, 32);
    target->takedamage = DAMAGE_YES;
    gi.linkentity(target);
    return target;
}

static void place_targets(void)
{
    monster = place_target("monster_test", 64);
    monster->svflags |= SVF_MONSTER;
    monster->pain = no_pain;
    monster->die = no_death;
    thing = place_target("thing", 128);
    thing->die = no_death;
}

static void hit(const struct scripted_hit *hit)
{
    static char *armors[] = {"Jacket Armor", "Combat Armor", "Body Armor"};
    edict_t *targets[3], *attackers[3], *target;
    gclient_t *client = g_edicts[1].client;
    vec3_t direction, point, normal;
    int index;

    targets[0] = attackers[0] = &g_edicts[1];
    targets[1] = monster;
    targets[2] = attackers[2] = thing;
    attackers[1] = &g_edicts[0];
    target = targets[hit->target];
    target->health = hit->health;
    target->mass = hit->mass;
    target->flags = hit->flags;
    target->movetype = hit->movement;
    target->s.angles[YAW] = hit->yaw;
    target->powerarmor_time = 0;
    VectorClear(target->velocity);
    target->monsterinfo.power_armor_type = hit->power;
    target->monsterinfo.power_armor_power = hit->cells;
    for (index = 0; index < 3; index++)
        client->pers.inventory[ITEM_INDEX(FindItem(armors[index]))] = hit->armor[index];
    client->pers.inventory[ITEM_INDEX(FindItem("Power Screen"))] = hit->power == POWER_ARMOR_SCREEN;
    client->pers.inventory[ITEM_INDEX(FindItem("Power Shield"))] = hit->power == POWER_ARMOR_SHIELD;
    client->pers.inventory[ITEM_INDEX(FindItem("Cells"))] = hit->cells;
    client->invincible_framenum = hit->is_invulnerable ? level.framenum + 1 : 0;
    VectorCopy(hit->direction, direction);
    VectorAdd(hit->point, target->s.origin, point);
    VectorCopy(hit->normal, normal);
    T_Damage(target, attackers[hit->attacker], attackers[hit->attacker], direction, point, normal, hit->damage,
             hit->knockback, hit->options, hit->cause);
}

/* ---- Among monsters ---- */

static void heal(int entity)
{
    edict_t *self = &g_edicts[entity];

    if (self->inuse && self->health > 0 && self->health < 100)
        self->health = 100;
}

static void weaken(int entity, int share)
{
    edict_t *self = &g_edicts[entity];
    int left = self->health * share / 100;

    if (self->health > 0)
        self->health = left > 1 ? left : 1;
}

static void strike(int entity, int attacker, int damage)
{
    edict_t *self = &g_edicts[entity], *other = &g_edicts[attacker];
    vec3_t direction;

    if (!self->inuse || !other->inuse || !self->takedamage)
        return;
    VectorSubtract(self->s.origin, other->s.origin, direction);
    T_Damage(self, other, other, direction, self->s.origin, vec3_origin, damage, damage, 0, MOD_SHOTGUN);
}

static void set_off(int entity, int player)
{
    edict_t *self = &g_edicts[entity];

    if (self->inuse && self->use)
        self->use(self, &g_edicts[player], &g_edicts[player]);
}

static int leave(const char *map, int player)
{
    edict_t *exit = NULL;

    while ((exit = G_Find(exit, FOFS(classname), "target_changelevel")))
        if (exit->map && strstr(exit->map, map) && exit->use) {
            exit->use(exit, &g_edicts[player], &g_edicts[player]);
            return true;
        }
    return false;
}

const struct game_script reference_game_script = {begin, do_deed, handle_item, item_count, place_targets, hit, heal,
                                                  weaken, strike, set_off, leave};
