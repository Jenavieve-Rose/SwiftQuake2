/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * What id's game keeps to itself, value by value. Built into the game library beside id's files, because only they
 * know the whole of an entity.
 *
 * Another entity is told by its number, or -1 for none and for one that has left the game: id's pointers go on
 * pointing at the empty place. Of a function only is told whether there is one; what it does shows in the values.
 * Fields that only players, monsters or saved games use are left out until their phases.
 */
#include "../game/g_local.h"
#include "game_state.h"

static const struct state_reader *out;

static void integer(const char *name, int value) { out->integer(name, value); }
static void number(const char *name, float value) { out->number(name, value); }
static void text(const char *name, const char *value) { out->text(name, value); }
static void function(const char *name, const void *value) { out->integer(name, value != NULL); }

static void vector(const char *name, const float *value)
{
    int axis;

    for (axis = 0; axis < 3; axis++)
        out->number(name, value[axis]);
}

static void entity(const char *name, const edict_t *other)
{
    out->integer(name, other && other->inuse ? (int)(other - g_edicts) : -1);
}

static void tell_keys(const edict_t *self)
{
    text("classname", self->classname);
    text("model", self->model);
    text("message", self->message);
    text("target", self->target);
    text("targetname", self->targetname);
    text("killtarget", self->killtarget);
    text("team", self->team);
    text("pathtarget", self->pathtarget);
    text("deathtarget", self->deathtarget);
    text("combattarget", self->combattarget);
    text("map", self->map);
    integer("spawnflags", self->spawnflags);
    integer("flags", self->flags);
    integer("item", self->item ? ITEM_INDEX(self->item) : 0);
}

static void tell_actions(const edict_t *self)
{
    function("prethink", self->prethink);
    function("think", self->think);
    number("nextthink", self->nextthink);
    function("blocked", self->blocked);
    function("touch", self->touch);
    function("use", self->use);
    /* A capture program gives its player functions that do nothing (game_script.c). */
    function("pain", self->client ? NULL : self->pain);
    function("die", self->client ? NULL : self->die);
}

static void tell_movement(const edict_t *self)
{
    integer("movetype", self->movetype);
    vector("velocity", self->velocity);
    vector("avelocity", self->avelocity);
    number("gravity", self->gravity);
    integer("mass", self->mass);
    vector("movedir", self->movedir);
    vector("move_origin", self->move_origin);
    vector("move_angles", self->move_angles);
    vector("pos1", self->pos1);
    vector("pos2", self->pos2);
    number("speed", self->speed);
    number("accel", self->accel);
    number("decel", self->decel);
    entity("groundentity", self->groundentity);
    if (self->groundentity && self->groundentity->inuse)
        integer("groundentity_linkcount", self->groundentity_linkcount);
    integer("watertype", self->watertype);
    integer("waterlevel", self->waterlevel);
}

static void tell_mover(const moveinfo_t *info)
{
    vector("start_origin", info->start_origin);
    vector("start_angles", info->start_angles);
    vector("end_origin", info->end_origin);
    vector("end_angles", info->end_angles);
    integer("sound_start", info->sound_start);
    integer("sound_middle", info->sound_middle);
    integer("sound_end", info->sound_end);
    number("moveinfo.accel", info->accel);
    number("moveinfo.speed", info->speed);
    number("moveinfo.decel", info->decel);
    number("moveinfo.distance", info->distance);
    number("moveinfo.wait", info->wait);
    integer("moveinfo.state", info->state);
    vector("moveinfo.dir", info->dir);
    number("current_speed", info->current_speed);
    number("move_speed", info->move_speed);
    number("next_speed", info->next_speed);
    number("remaining_distance", info->remaining_distance);
    number("decel_distance", info->decel_distance);
    function("endfunc", info->endfunc);
}

static void tell_harm(const edict_t *self)
{
    integer("health", self->health);
    integer("max_health", self->max_health);
    integer("gib_health", self->gib_health);
    integer("takedamage", self->takedamage);
    integer("deadflag", self->deadflag);
    integer("dmg", self->dmg);
    integer("radius_dmg", self->radius_dmg);
    number("dmg_radius", self->dmg_radius);
}

static void tell_others(const edict_t *self)
{
    entity("target_ent", self->target_ent);
    entity("goalentity", self->goalentity);
    entity("movetarget", self->movetarget);
    entity("enemy", self->enemy);
    entity("oldenemy", self->oldenemy);
    entity("activator", self->activator);
    entity("teamchain", self->teamchain);
    entity("teammaster", self->teammaster);
}

static void tell_numbers(const edict_t *self)
{
    number("timestamp", self->timestamp);
    number("wait", self->wait);
    number("delay", self->delay);
    number("random", self->random);
    number("touch_debounce_time", self->touch_debounce_time);
    number("pain_debounce_time", self->pain_debounce_time);
    number("damage_debounce_time", self->damage_debounce_time);
    number("fly_sound_debounce_time", self->fly_sound_debounce_time);
    number("last_move_time", self->last_move_time);
    number("air_finished", self->air_finished);
    number("powerarmor_time", self->powerarmor_time);
    integer("count", self->count);
    integer("sounds", self->sounds);
    integer("style", self->style);
    integer("noise_index", self->noise_index);
    number("volume", self->volume);
    number("attenuation", self->attenuation);
    integer("viewheight", self->viewheight);
    number("yaw_speed", self->yaw_speed);
    number("ideal_yaw", self->ideal_yaw);
    integer("aiflags", self->monsterinfo.aiflags);
    number("pausetime", self->monsterinfo.pausetime);
    integer("power_armor_type", self->monsterinfo.power_armor_type);
    integer("power_armor_power", self->monsterinfo.power_armor_power);
}

static void tell_player(const gclient_t *client)
{
    const client_persistant_t *pers = &client->pers;
    const player_state_t *ps = &client->ps;
    int index;

    integer("selected_item", pers->selected_item);
    for (index = 0; index < MAX_ITEMS; index++)
        integer("inventory", pers->inventory[index]);
    integer("max_bullets", pers->max_bullets);
    integer("max_shells", pers->max_shells);
    integer("max_rockets", pers->max_rockets);
    integer("max_grenades", pers->max_grenades);
    integer("max_cells", pers->max_cells);
    integer("max_slugs", pers->max_slugs);
    integer("pers.power_cubes", pers->power_cubes);
    integer("newweapon", client->newweapon ? ITEM_INDEX(client->newweapon) : 0);
    integer("damage_armor", client->damage_armor);
    integer("damage_parmor", client->damage_parmor);
    integer("damage_blood", client->damage_blood);
    integer("damage_knockback", client->damage_knockback);
    vector("damage_from", client->damage_from);
    vector("v_angle", client->v_angle);
    vector("oldvelocity", client->oldvelocity);
    number("bonus_alpha", client->bonus_alpha);
    number("quad_framenum", client->quad_framenum);
    number("invincible_framenum", client->invincible_framenum);
    number("breather_framenum", client->breather_framenum);
    number("enviro_framenum", client->enviro_framenum);
    integer("silencer_shots", client->silencer_shots);
    number("pickup_msg_time", client->pickup_msg_time);
    integer("pm_flags", ps->pmove.pm_flags);
    integer("pm_time", ps->pmove.pm_time);
    for (index = 0; index < 3; index++)
        integer("delta_angles", ps->pmove.delta_angles[index]);
    vector("viewangles", ps->viewangles);
    for (index = 0; index < MAX_STATS; index++)
        integer("stats", ps->stats[index]);
}

void reference_entity_state(int index, const struct state_reader *reader)
{
    const edict_t *self = &g_edicts[index];

    out = reader;
    tell_keys(self);
    tell_actions(self);
    tell_movement(self);
    tell_mover(&self->moveinfo);
    tell_harm(self);
    tell_others(self);
    tell_numbers(self);
    if (self->client)
        tell_player(self->client);
}

void reference_level_state(const struct state_reader *reader)
{
    out = reader;
    integer("framenum", level.framenum);
    number("time", level.time);
    text("level_name", level.level_name);
    text("mapname", level.mapname);
    text("nextmap", level.nextmap);
    number("intermissiontime", level.intermissiontime);
    text("changemap", level.changemap);
    integer("exitintermission", level.exitintermission);
    integer("pic_health", level.pic_health);
    integer("total_secrets", level.total_secrets);
    integer("found_secrets", level.found_secrets);
    integer("total_goals", level.total_goals);
    integer("found_goals", level.found_goals);
    integer("total_monsters", level.total_monsters);
    integer("killed_monsters", level.killed_monsters);
    integer("power_cubes", level.power_cubes);
    text("helpmessage1", game.helpmessage1);
    text("helpmessage2", game.helpmessage2);
    integer("helpchanged", game.helpchanged);
    text("spawnpoint", game.spawnpoint);
    integer("serverflags", game.serverflags);
}
