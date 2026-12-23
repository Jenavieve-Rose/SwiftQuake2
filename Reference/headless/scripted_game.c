/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * The C twin of the Swift tests' ScriptedGame: a small game that uses all of game.h, for refplay.
 *
 * It has some of the map's own models as movers, a crowd of things of every kind that the server tells apart, and
 * players who move through id's Pmove. Its random numbers are the game's stream. The console variables spot_x, spot_y,
 * spot_z, movers, portals and areas say where the crowd is and what the map has.
 */
#include "../game/q_shared.h"
#include "../game/game.h"

#define PLACES 1024
#define PLAYERS 256
#define CROWD 48
#define ROCKETS 8

static game_import_t gi;
static game_export_t globals;
static edict_t edicts[PLACES];
static struct gclient_s clients[PLAYERS];
static pmove_state_t was[PLAYERS];
static char names[PLAYERS][64];
static int scores[PLAYERS], items[PLAYERS], held[PLAYERS];
static int life[ROCKETS];
static vec3_t heading[ROCKETS];
static vec3_t spot;
static int limit, movers, portals, areas, frame, models[3], sounds[4], noticed;

/* ---- Random numbers ---- */

static int below(int count) { return rand() % count; }

static float spread(float reach)
{
    float part = (float)(rand() % 2001 - 1000) / 1000.0f;

    return part * reach;
}

static void spread_vector(float reach, vec3_t result)
{
    int axis;

    for (axis = 0; axis < 3; axis++)
        result[axis] = spread(reach);
}

static void somewhere(float reach, vec3_t result)
{
    spread_vector(reach, result);
    VectorAdd(result, spot, result);
}

/* ---- The crowd ---- */

static edict_t *crowd(int index) { return &edicts[1 + limit + movers + index]; }
static edict_t *rocket(int index) { return crowd(CROWD + index); }

static void release(edict_t *ent)
{
    gi.unlinkentity(ent);
    memset(ent, 0, sizeof(*ent));
}

static void dress(int index)
{
    edict_t *ent = crowd(index);

    memset(ent, 0, sizeof(*ent));
    ent->s.number = ent - edicts;
    ent->inuse = true;
    spread_vector(300, ent->s.origin);
    ent->s.origin[2] = ent->s.origin[2] * 0.25f;
    VectorAdd(ent->s.origin, spot, ent->s.origin);
    ent->s.angles[1] = spread(180);
    VectorSet(ent->mins, -16, -16, -24);
    VectorSet(ent->maxs, 16, 16, 32);
    ent->solid = SOLID_BBOX;
    ent->s.modelindex = models[index % 3];
    switch (index % 12) {
    case 1:
        ent->solid = SOLID_TRIGGER;
        ent->s.effects = 1;
        break;
    case 2: /* only heard */
        ent->solid = SOLID_NOT;
        ent->s.modelindex = 0;
        ent->s.sound = sounds[0];
        break;
    case 3:
        ent->solid = SOLID_NOT;
        ent->s.modelindex = 1;
        ent->s.renderfx = RF_BEAM;
        ent->s.frame = 4;
        break;
    case 4:
        ent->svflags = SVF_NOCLIENT;
        ent->s.sound = sounds[1];
        break;
    case 5: ent->svflags = SVF_MONSTER; break;
    case 6: ent->svflags = SVF_DEADMONSTER; break;
    case 7: ent->owner = &edicts[1]; break;
    case 8: /* in more clusters than an entity remembers */
        ent->solid = SOLID_NOT;
        VectorSet(ent->mins, -600, -600, -600);
        VectorSet(ent->maxs, 600, 600, 600);
        break;
    case 9:
        ent->s.effects = 0x8000;
        ent->s.modelindex2 = 255;
        ent->s.skinnum = 300;
        break;
    case 10: gi.setmodel(ent, "models/late/tris.md2"); break;
    }
    gi.linkentity(ent);
}

static void change(int index)
{
    edict_t *ent = crowd(index);
    vec3_t move;

    if (!ent->inuse) {
        if (below(16) == 0)
            dress(index);
        return;
    }
    switch (below(12)) {
    case 0:
        if (below(4) == 0)
            release(ent);
        break;
    case 1:
    case 2:
    case 3:
        spread_vector(24, move);
        VectorAdd(ent->s.origin, move, ent->s.origin);
        gi.linkentity(ent);
        break;
    case 4: ent->s.frame = below(300); break;
    case 5: ent->s.skinnum = below(8) * 9000; break;
    case 6: ent->s.event = 1 + below(7); break;
    case 7: ent->s.effects = 1 << below(24); break;
    case 8: spread_vector(360, ent->s.angles); break;
    case 9: ent->s.sound = sounds[below(4)]; break;
    }
}

/* ---- Messages ---- */

static edict_t *someone(void)
{
    edict_t *ent = &edicts[1 + below(limit)];

    return ent->inuse ? ent : NULL;
}

static void make_sound(void)
{
    static const float volumes[4] = {1, 0.5f, 0.25f, 3};
    static const float fades[6] = {0, 1, 2, 3, 4, 1.5f};
    static const float delays[4] = {0, 0, 0.1f, 0.255f};
    edict_t *ent = &edicts[below(globals.num_edicts)];
    int channel = below(32), sound = sounds[below(4)], is_placed = below(4) == 0;
    float volume = volumes[below(4)], fade = fades[below(6)], delay = delays[below(4)];
    vec3_t origin;

    if (is_placed) {
        somewhere(500, origin);
        gi.positioned_sound(origin, ent, channel, sound, volume, fade, delay);
    } else {
        gi.sound(ent, channel, sound, volume, fade, delay);
    }
}

static void send_message(void)
{
    static char *lights[4] = {"m", "a", "mmnmmommommnonmmonqnmmo", "abcdefghijklmnopqrstuvwxyzyxwvutsrqponmlkjihgfedcba"};
    static const multicast_t kinds[6] = {MULTICAST_ALL, MULTICAST_PHS, MULTICAST_PVS,
                                         MULTICAST_ALL_R, MULTICAST_PHS_R, MULTICAST_PVS_R};
    vec3_t point, other;
    edict_t *ent;
    int kind = below(10), number, to;

    somewhere(500, point);
    switch (kind) {
    case 0:
        to = below(6);
        gi.WriteByte(3);
        gi.WriteByte(TE_EXPLOSION1);
        gi.WritePosition(point);
        gi.multicast(point, kinds[to]);
        break;
    case 1:
        to = below(6);
        spread_vector(1, other);
        gi.WriteByte(3);
        gi.WriteByte(TE_GUNSHOT);
        gi.WritePosition(point);
        gi.WriteDir(other);
        gi.multicast(point, kinds[to]);
        break;
    case 2:
        somewhere(500, other);
        gi.WriteByte(3);
        gi.WriteByte(TE_BFG_LASER);
        gi.WritePosition(point);
        gi.WritePosition(other);
        gi.multicast(other, MULTICAST_PHS);
        break;
    case 3:
    case 4: make_sound(); break;
    case 5:
        number = below(8);
        gi.configstring(CS_LIGHTS + number, lights[below(4)]);
        break;
    case 6:
        number = below(4);
        gi.bprintf(number, "frame %i\n", frame);
        break;
    case 7:
        ent = someone();
        number = below(4);
        if (ent)
            gi.cprintf(ent, number, "for %s\n", names[ent - edicts - 1]);
        break;
    case 8:
        ent = someone();
        if (ent)
            gi.centerprintf(ent, "center %i", frame);
        break;
    case 9:
        ent = someone();
        number = below(2);
        if (ent) {
            gi.WriteByte(4);
            gi.WriteString(va("xv 32 yv %i string2 \"layout\"", frame % 200));
            gi.unicast(ent, number);
        }
        break;
    }
}

/* ---- Frames ---- */

static void run_rocket(int index)
{
    edict_t *ent = rocket(index);

    if (!ent->inuse)
        return;
    VectorMA(ent->s.origin, 40, heading[index], ent->s.origin);
    gi.linkentity(ent);
    if (--life[index] == 0)
        release(ent);
}

static void look_around(void)
{
    vec3_t from, to;
    int first, second;

    somewhere(400, from);
    somewhere(400, to);
    first = below(areas);
    second = below(areas);
    noticed = noticed * 3 & 0xfff;
    noticed += gi.inPVS(from, to) != 0;
    noticed += 2 * (gi.inPHS(from, to) != 0);
    noticed += 4 * (gi.AreasConnected(first, second) != 0);
    noticed += (gi.pointcontents(from) & 1) * 8;
}

static void update_player(int player)
{
    player_state_t *ps = &clients[player].ps;
    int part;

    if (!edicts[player + 1].inuse)
        return;
    ps->stats[1] = 100 - frame % 50;
    ps->stats[5] = noticed;
    ps->stats[6] = items[player];
    ps->stats[14] = scores[player];
    if (below(4) == 0)
        spread_vector(40, ps->kick_angles);
    part = below(4);
    ps->blend[part] = (float)below(100) / 100.0f;
    ps->gunindex = models[below(3)];
    ps->gunframe = frame & 63;
    spread_vector(3, ps->gunoffset);
    ps->rdflags = below(10) == 0;
    edicts[player + 1].s.frame = frame % 40;
}

static void RunFrame(void)
{
    int index, number, open;

    frame++;
    for (index = 0; index < movers; index++) {
        edict_t *ent = &edicts[1 + limit + index];

        ent->s.origin[2] = (float)(8 * ((frame + index) & 15));
        gi.linkentity(ent);
    }
    for (index = 0; index < CROWD; index++)
        change(index);
    for (index = 0; index < ROCKETS; index++)
        run_rocket(index);
    send_message();
    send_message();
    if (frame % 64 == 0)
        gi.soundindex(va("late/%i.wav", frame));
    if (frame % 8 == 0) {
        number = below(portals);
        open = below(2);
        gi.SetAreaPortalState(number, open);
    }
    look_around();
    for (index = 0; index < limit; index++)
        update_player(index);
}

static void SpawnEntities(char *map, char *text, char *spawnpoint)
{
    int index;

    memset(edicts, 0, sizeof(edicts));
    memset(life, 0, sizeof(life));
    frame = noticed = 0;
    spot[0] = gi.cvar("spot_x", "0", 0)->value;
    spot[1] = gi.cvar("spot_y", "0", 0)->value;
    spot[2] = gi.cvar("spot_z", "0", 0)->value;
    movers = (int)gi.cvar("movers", "0", 0)->value;
    portals = (int)gi.cvar("portals", "1", 0)->value;
    areas = (int)gi.cvar("areas", "1", 0)->value;
    globals.num_edicts = 1 + limit + movers + CROWD + ROCKETS;
    for (index = 0; index < limit; index++) {
        edicts[index + 1].client = &clients[index];
        edicts[index + 1].s.number = index + 1;
    }
    edicts[0].inuse = true;
    edicts[0].solid = SOLID_BSP;
    edicts[0].s.modelindex = 1;
    gi.dprintf("%i letters of entities, from \"%s\"\n", (int)strlen(text), spawnpoint);
    gi.configstring(CS_NAME, va("The %s", map));
    gi.configstring(CS_SKY, "unit1_");
    gi.configstring(CS_MAXCLIENTS, va("%i", limit));
    gi.configstring(CS_STATUSBAR, "yb -24 xv 0 hnum xv 50 pic 0 if 2 xv 100 anum xv 150 pic 2 endif "
                                  "if 4 xv 200 rnum xv 250 pic 4 endif if 6 xv 296 pic 6 endif yb -50 "
                                  "if 7 xv 0 pic 7 xv 26 yb -42 stat_string 8 yb -50 endif");
    gi.imageindex("i_health");
    gi.imageindex("i_help");
    gi.imageindex("i_health");
    models[0] = gi.modelindex("models/first/tris.md2");
    models[1] = gi.modelindex("models/second/tris.md2");
    models[2] = gi.modelindex("#w_blaster.md2");
    sounds[0] = gi.soundindex("world/hum.wav");
    sounds[1] = gi.soundindex("*pain.wav");
    sounds[2] = gi.soundindex("weapons/shot.wav");
    sounds[3] = gi.soundindex("");
    for (index = 0; index < movers; index++) {
        edict_t *ent = &edicts[1 + limit + index];

        ent->s.number = ent - edicts;
        ent->inuse = true;
        ent->solid = SOLID_BSP;
        gi.setmodel(ent, va("*%i", index + 1));
        gi.linkentity(ent);
    }
    for (index = 0; index < CROWD; index++)
        dress(index);
}

/* ---- Players ---- */

static void ClientUserinfoChanged(edict_t *ent, char *userinfo)
{
    int player = ent - edicts - 1, fov = atoi(Info_ValueForKey(userinfo, "fov"));

    strncpy(names[player], Info_ValueForKey(userinfo, "name"), sizeof(names[player]) - 1);
    gi.configstring(CS_PLAYERSKINS + player, va("%s\\%s", names[player], Info_ValueForKey(userinfo, "skin")));
    clients[player].ps.fov = fov < 1 ? 90 : fov > 160 ? 160 : fov;
}

static qboolean ClientConnect(edict_t *ent, char *userinfo)
{
    int player = ent - edicts - 1;

    if (!strcmp(Info_ValueForKey(userinfo, "skin"), "male/banned")) {
        Info_SetValueForKey(userinfo, "rejmsg", "You are banned.");
        return false;
    }
    if (!strcmp(Info_ValueForKey(userinfo, "skin"), "male/unwanted"))
        return false;
    ent->client = &clients[player];
    memset(ent->client, 0, sizeof(*ent->client));
    scores[player] = items[player] = held[player] = 0;
    gi.dprintf("%s connected\n", Info_ValueForKey(userinfo, "name"));
    return true;
}

static void put_at_start(edict_t *ent)
{
    int player = ent - edicts - 1, axis;

    VectorCopy(spot, ent->s.origin);
    ent->s.origin[0] += (float)(player % 4 * 40);
    ent->s.origin[1] += (float)(player / 4 % 4 * 40);
    for (axis = 0; axis < 3; axis++)
        ent->client->ps.pmove.origin[axis] = (short)(ent->s.origin[axis] * 8);
    ent->s.event = EV_PLAYER_TELEPORT;
}

static void ClientBegin(edict_t *ent)
{
    int player = ent - edicts - 1;

    ent->inuse = true;
    ent->solid = SOLID_BBOX;
    ent->clipmask = MASK_PLAYERSOLID;
    ent->s.modelindex = 255;
    ent->s.skinnum = player;
    VectorSet(ent->mins, -16, -16, -24);
    VectorSet(ent->maxs, 16, 16, 32);
    memset(&ent->client->ps.pmove, 0, sizeof(ent->client->ps.pmove));
    memset(&was[player], 0, sizeof(was[player]));
    ent->client->ps.pmove.gravity = 800;
    put_at_start(ent);
    gi.linkentity(ent);
    gi.WriteByte(1);
    gi.WriteShort(ent - edicts);
    gi.WriteByte(MZ_LOGIN);
    gi.multicast(ent->s.origin, MULTICAST_PVS);
    gi.bprintf(PRINT_HIGH, "%s entered the game\n", names[player]);
}

static void ClientDisconnect(edict_t *ent)
{
    int player = ent - edicts - 1;

    gi.bprintf(PRINT_HIGH, "%s left the game\n", names[player]);
    gi.unlinkentity(ent);
    ent->s.modelindex = 0;
    ent->solid = SOLID_NOT;
    ent->inuse = false;
    gi.configstring(CS_PLAYERSKINS + player, "");
}

static void ClientCommand(edict_t *ent)
{
    int player = ent - edicts - 1;

    if (!strcmp(gi.argv(0), "say"))
        gi.bprintf(PRINT_CHAT, "%s: %s\n", names[player], gi.args());
    else if (!strcmp(gi.argv(0), "wave"))
        put_at_start(ent);
    else
        gi.cprintf(ent, PRINT_HIGH, "%i words, %s and %s: %s\n", gi.argc(), gi.argv(0), gi.argv(1), gi.args());
}

static edict_t *mover;

static trace_t player_trace(vec3_t start, vec3_t mins, vec3_t maxs, vec3_t end)
{
    return gi.trace(start, mins, maxs, end, mover, MASK_PLAYERSOLID);
}

static void fire(edict_t *ent)
{
    int index, first, second;
    edict_t *shot;

    first = below(3) - 1;
    second = below(3) - 1;
    gi.sound(ent, CHAN_WEAPON, sounds[2], 1, ATTN_NORM, 0);
    for (index = 0; index < ROCKETS && rocket(index)->inuse; index++)
        ;
    if (index == ROCKETS)
        return;
    shot = rocket(index);
    shot->s.number = shot - edicts;
    shot->inuse = true;
    shot->solid = SOLID_BBOX;
    shot->owner = ent;
    shot->s.modelindex = models[1];
    shot->s.effects = EF_ROCKET;
    VectorCopy(ent->s.origin, shot->s.origin);
    VectorSet(heading[index], first, second, 0);
    life[index] = 10;
    gi.linkentity(shot);
}

static void ClientThink(edict_t *ent, usercmd_t *command)
{
    static edict_t *list[PLACES];
    int player = ent - edicts - 1, index;
    player_state_t *ps = &ent->client->ps;
    pmove_t pm;

    mover = ent;
    memset(&pm, 0, sizeof(pm));
    pm.s = ps->pmove;
    pm.snapinitial = memcmp(&was[player], &pm.s, sizeof(pm.s)) != 0;
    pm.cmd = *command;
    pm.trace = player_trace;
    pm.pointcontents = gi.pointcontents;
    gi.Pmove(&pm);
    ps->pmove = pm.s;
    was[player] = pm.s;
    for (index = 0; index < 3; index++)
        ent->s.origin[index] = pm.s.origin[index] * 0.125f;
    VectorCopy(pm.mins, ent->mins);
    VectorCopy(pm.maxs, ent->maxs);
    VectorCopy(pm.viewangles, ps->viewangles);
    ps->viewoffset[2] = pm.viewheight;
    ent->s.angles[1] = pm.viewangles[1];
    ps->stats[7] = pm.groundentity ? pm.groundentity - edicts + 1 : 0;
    ps->stats[8] = pm.waterlevel * 100 + (pm.watertype != 0);
    gi.linkentity(ent);
    for (index = 0; index < pm.numtouch; index++)
        scores[player] += pm.touchents[index] != edicts;
    items[player] += gi.BoxEdicts(ent->absmin, ent->absmax, list, PLACES, AREA_TRIGGERS);
    if ((command->buttons & 1) && !(held[player] & 1))
        fire(ent);
    held[player] = command->buttons;
}

/* ---- The library ---- */

static void Init(void)
{
    limit = (int)gi.cvar("maxclients", "4", CVAR_SERVERINFO | CVAR_LATCH)->value;
    gi.cvar("gamename", "scripted", CVAR_SERVERINFO | CVAR_LATCH);
    globals.edicts = edicts;
    globals.edict_size = sizeof(edict_t);
    globals.max_edicts = PLACES;
    globals.num_edicts = limit + 1;
}

static void Shutdown(void) {}
static void WriteGame(char *name, qboolean autosave) {}
static void ReadGame(char *name) {}
static void WriteLevel(char *name) {}
static void ReadLevel(char *name) {}

static void ServerCommand(void)
{
    gi.bprintf(PRINT_HIGH, "server says %s\n", gi.args());
}

game_export_t *GetGameAPI(game_import_t *import)
{
    gi = *import;
    globals.apiversion = GAME_API_VERSION;
    globals.Init = Init;
    globals.Shutdown = Shutdown;
    globals.SpawnEntities = SpawnEntities;
    globals.WriteGame = WriteGame;
    globals.ReadGame = ReadGame;
    globals.WriteLevel = WriteLevel;
    globals.ReadLevel = ReadLevel;
    globals.ClientConnect = ClientConnect;
    globals.ClientBegin = ClientBegin;
    globals.ClientUserinfoChanged = ClientUserinfoChanged;
    globals.ClientDisconnect = ClientDisconnect;
    globals.ClientCommand = ClientCommand;
    globals.ClientThink = ClientThink;
    globals.RunFrame = RunFrame;
    globals.ServerCommand = ServerCommand;
    return &globals;
}

/* id's q_shared.c calls these, as in the real game's library (g_main.c). */
void Sys_Error(char *error, ...) { gi.error("%s", error); }
void Com_Printf(char *text, ...) { gi.dprintf("%s", text); }
