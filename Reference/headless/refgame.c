/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * refgame: id's server running id's game without monsters and players, with a digest of everything the game knows.
 *
 *     refgame levels <data folder> <game library>
 *     refgame frames <data folder> <game library> <map> <frames>
 *     refgame deeds <data folder> <game library>
 *     refgame items <data folder> <game library>
 *     refgame hits <data folder> <game library>
 *
 * levels starts every map of the base game at each skill, in a co-operative game and in a deathmatch, and writes a row
 * for each. frames runs one map and writes a row for each frame. Every map begins with a new game, whose random numbers
 * begin anew. deeds puts a player into each map, who uses, touches and hurts what is there. items lets a player take, use
 * and drop every item, and hits deals seeded damage; both have an empty map.
 *
 * With SWIFTQUAKE2_EACH=1 every value of every entity is written after each row, to find the first that differs.
 */
#include <dlfcn.h>
#undef true
#undef false

#include "../server/server.h"
#include "game_script.h"
#include "game_state.h"
#include "reference.h"
#include "retail.h"
#include "seeded_digest.h"

int reference_clock;
const char *reference_game_path;
unsigned long long *reference_game_calls;

static entity_state_function *tell_entity;
static level_state_function *tell_level;
static const struct game_script *script;

/* The text that stands for the map's own while it isn't NULL. */
static char *entity_text;
static void (*spawn_entities)(char *map, char *text, char *spawn_point);

/* ---- The digest of the state ---- */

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
static int read_state(const char *label)
{
    int index, used = 0;

    if (writes_each)
        printf("%s level", label);
    tell_level(&reader);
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
        if (writes_each)
            printf("\n");
    }
    return used;
}

/* ---- The game ---- */

static void to_nowhere(char *text) {}

static void spawn_own_entities(char *map, char *text, char *spawn_point)
{
    spawn_entities(map, entity_text ? entity_text : text, spawn_point);
}

/* Finds what the game library tells, each time it is loaded. */
static void find_game_state(void *functions)
{
    game_export_t *game = functions;
    void *library = reference_game_library;

    tell_entity = (entity_state_function *)dlsym(library, "reference_entity_state");
    tell_level = (level_state_function *)dlsym(library, "reference_level_state");
    script = dlsym(library, "reference_game_script");
    if (!tell_entity || !tell_level || !script)
        Sys_Error("the game library doesn't tell its state");
    spawn_entities = game->SpawnEntities;
    game->SpawnEntities = spawn_own_entities;
    *(unsigned *)dlsym(library, "reference_game_rand_state") = 1;
    *reference_game_calls = 0;
}

/* mode: 0 to 2 for the skill of a game for one, 3 for a co-operative game and 4 for a deathmatch, both of skill 1. */
static void start_map(const char *map, int mode)
{
    /* The library must be new for each map, because id's game never sets back all that it changes. */
    Cmd_ExecuteString("killserver");
    Cvar_Set("deathmatch", mode == 4 ? "1" : "0");
    Cvar_Set("coop", mode == 3 ? "1" : "0");
    Cvar_Set("skill", mode < 3 ? va("%i", mode) : "1");
    Cvar_Set("maxclients", mode < 3 ? "1" : "4");
    Cmd_ExecuteString(va("map %s", map));
    if (sv.state != ss_game)
        Sys_Error("%s didn't start", map);
}

static void write_level(const char *map, int mode)
{
    char label[MAX_QPATH];
    int used, index;

    start_map(map, mode);
    Com_sprintf(label, sizeof(label), "%s/%i", map, mode);
    begin_digest();
    used = read_state(label);
    for (index = 0; index < MAX_CONFIGSTRINGS; index++) {
        int length = (int)strlen(sv.configstrings[index]);

        /* id's long texts run on through the places behind them, which hold the rest. */
        if (index > CS_STATUSBAR && index < CS_AIRACCEL)
            continue;
        if (!length || index == CS_MAPCHECKSUM)
            continue;
        add_integer(index);
        add_block(sv.configstrings[index], length);
        if (writes_each)
            printf("%s config %i %s\n", label, index, sv.configstrings[index]);
    }
    printf("%s\t%i\t%i\t%i\t%llu\t", map, mode, ge->num_edicts, used, *reference_game_calls);
    write_digest();
}

/* ---- What the game sends ---- */

/* The recording of the server writes here: a frame with every entity, and what everyone gets. */
static byte sent[0x10000];
static int sent_count;

static int take_recording(void *cookie, const char *bytes, int length)
{
    if (sent_count + length > (int)sizeof(sent))
        Sys_Error("a frame of the recording is too long");
    memcpy(sent + sent_count, bytes, length);
    sent_count += length;
    return length;
}

static void start_recording(void)
{
    svs.demofile = funopen(NULL, NULL, take_recording, NULL, NULL);
    setvbuf(svs.demofile, NULL, _IONBF, 0);
    SZ_Init(&svs.demo_multicast, svs.demo_multicast_buf, sizeof(svs.demo_multicast_buf));
}

static void run_frame(void)
{
    sent_count = 0;
    reference_clock += 100;
    Sys_Milliseconds();
    SV_Frame(100);
}

static void add_sent(const char *label, const byte *bytes, int count)
{
    int index;

    add_block(bytes, count);
    if (!writes_each)
        return;
    printf("%s sent ", label);
    for (index = 0; index < count; index++)
        printf("%02x", bytes[index]);
    printf("\n");
}

static void run_frames(const char *map, int count)
{
    int frame;

    start_map(map, 1);
    start_recording();
    for (frame = 1; frame <= count; frame++) {
        char label[MAX_QPATH];
        int used;

        run_frame();
        Com_sprintf(label, sizeof(label), "%s/%i", map, frame);
        begin_digest();
        used = read_state(label);
        add_sent(label, sent, sent_count);
        printf("%i\t%i\t%i\t%llu\t", frame, ge->num_edicts, used, *reference_game_calls);
        write_digest();
    }
}

/* ---- A player in the game ---- */

/* The player's messages gather here, because no client takes them. */
static void begin_player(const float *place)
{
    netadr_t nowhere;

    memset(&nowhere, 0, sizeof(nowhere));
    Netchan_Setup(NS_SERVER, &svs.clients[0].netchan, nowhere, 0);
    script->begin(place);
    start_recording();
}

/* Runs a frame, and adds all that is known then. */
static void add_frame(const char *label)
{
    sizebuf_t *message = &svs.clients[0].netchan.message;

    run_frame();
    read_state(label);
    add_sent(label, sent, sent_count);
    add_sent(va("%s.player", label), message->data, message->cursize);
    SZ_Clear(message);
}

#define DEED_FRAMES 500
#define DEEDS_PER_FRAME 3

/* The one map that the user asks for with SWIFTQUAKE2_MAP, or NULL for all. */
static const char *only_map;

/* Lets the player do something to three entities in each frame, and writes a row for each hundred frames. */
static void play_deeds(const char *name, unsigned long long first_seed)
{
    int frame, count;

    begin_player(NULL);
    seed = first_seed;
    begin_digest();
    for (frame = 1; frame <= DEED_FRAMES; frame++) {
        for (count = 0; count < DEEDS_PER_FRAME; count++) {
            int entity = number_below(ge->num_edicts);
            int deed = number_below(DEEDS);
            int is_near = number_below(2);

            script->do_deed(entity, deed, is_near);
        }
        add_frame(va("%s/%i", name, frame));
        if (frame % 100)
            continue;
        printf("%s\t%i\t%i\t%llu\t", name, frame, ge->num_edicts, *reference_game_calls);
        write_digest();
        begin_digest();
    }
}

static void do_deeds(char *name)
{
    int is_deathmatch = !strncmp(name, "maps/q2dm", 9);
    char map[MAX_QPATH];

    COM_StripExtension(name + strlen("maps/"), map);
    if (only_map && strcmp(map, only_map))
        return;
    start_map(map, is_deathmatch ? 4 : 1);
    play_deeds(map, 0x7100);
}

/*
 * Plays base1 with other entities, a room for each part of a file. A part begins with the line "room NAME MODE".
 */
static void play_rooms(const char *path)
{
    FILE *file = fopen(path, "rb");
    static char text[1 << 20];
    char *room, *next;
    int number = 0;

    if (!file)
        Sys_Error("no file %s", path);
    text[fread(text, 1, sizeof(text) - 1, file)] = 0;
    fclose(file);
    for (room = strstr(text, "room "); room; room = next, number++) {
        char name[32];
        int mode;

        next = strstr(room, "\nroom ");
        if (next)
            *next++ = 0;
        if (sscanf(room, "room %31s %i", name, &mode) != 2)
            Sys_Error("a room without a name and a mode");
        if (only_map && strcmp(name, only_map))
            continue;
        entity_text = strchr(room, '\n') + 1;
        start_map("base1", mode);
        play_deeds(name, 0x7200 + number);
    }
}

/* An empty map, and a place on its floor. */
#define EMPTY_MAP "{\n\"classname\" \"worldspawn\"\n}\n"
static const float floor_place[3] = {-392, 840, -104};

static void handle_items(void)
{
    static const int rules[][2] = {{1, 0}, {3, 0}, {4, 0}, {4, 1}, {4, 2}, {4, 16}, {4, 2048}, {4, 8192}, {4, 16384}};
    int rule, fill, item, step;

    entity_text = EMPTY_MAP;
    for (rule = 0; rule < (int)(sizeof(rules) / sizeof(rules[0])); rule++)
        for (fill = 0; fill < 3; fill++) {
            Cvar_Set("dmflags", va("%i", rules[rule][1]));
            start_map("base1", rules[rule][0]);
            begin_player(floor_place);
            begin_digest();
            for (item = 1; item < script->item_count() + 4; item++)
                for (step = 0; step < 5; step++) {
                    script->handle_item(item, fill, step);
                    /* The second frame lets a new item fall to the floor. */
                    add_frame(va("%i.%i.%i/%i.%i", rules[rule][0], rules[rule][1], fill, item, step));
                    add_frame(va("%i.%i.%i/%i.%i.", rules[rule][0], rules[rule][1], fill, item, step));
                }
            printf("%i\t%i\t%i\t%llu\t", rules[rule][0], rules[rule][1], fill, *reference_game_calls);
            write_digest();
        }
}

#define HITS 3000
#define HITS_PER_FRAME 10

/* Each number is a statement of its own, so that both sides draw them in the same order. */
static void draw_hit(struct scripted_hit *hit)
{
    static const int movements[] = {0, 5, 7, 9}; /* MOVETYPE_NONE, _STEP, _TOSS and _BOUNCE */
    static const int flags[] = {0, 0, 0x10, 0x800, 0x1000, 0x1000, 0x1000, 0x1010};
    int index;

    hit->target = number_below(3);
    hit->attacker = number_below(3);
    hit->health = 1 + number_below(300);
    if (hit->target == 1) {
        /* How a monster dies, and how it turns on a player who hits it, comes in Phase 9. */
        hit->health += 100000;
        if (hit->attacker == 0)
            hit->attacker = 2;
    }
    hit->mass = 1 + number_below(400);
    hit->flags = flags[number_below(8)];
    hit->movement = movements[number_below(4)];
    for (index = 0; index < 3; index++)
        hit->armor[index] = number_below(3) ? 0 : number_below(200);
    hit->power = number_below(3);
    hit->cells = number_below(3) ? number_below(100) : 0;
    hit->is_invulnerable = number_below(8) == 0;
    hit->yaw = number_between(0, 360);
    vector_between(-1, 1, hit->direction);
    vector_between(-40, 40, hit->point);
    vector_between(-1, 1, hit->normal);
    hit->damage = number_below(200);
    hit->knockback = number_below(300);
    hit->options = number_below(64);
    hit->cause = number_below(34);
}

static void deal_hits(void)
{
    static const int rules[][2] = {{0, 0}, {1, 0}, {2, 0}, {3, 0}, {4, 0}, {4, 64 + 256}};
    int rule, count;

    entity_text = EMPTY_MAP;
    for (rule = 0; rule < (int)(sizeof(rules) / sizeof(rules[0])); rule++) {
        Cvar_Set("dmflags", va("%i", rules[rule][1]));
        start_map("base1", rules[rule][0]);
        begin_player(floor_place);
        script->place_targets();
        seed = 0x7400 + rule;
        begin_digest();
        for (count = 1; count <= HITS; count++) {
            struct scripted_hit hit;

            draw_hit(&hit);
            script->hit(&hit);
            read_state(va("%i.%i/%i", rules[rule][0], rules[rule][1], count));
            if (count % HITS_PER_FRAME == 0)
                add_frame(va("%i.%i/%i.", rules[rule][0], rules[rule][1], count));
        }
        printf("%i\t%i\t%i\t", rules[rule][0], rules[rule][1], HITS);
        write_digest();
    }
}

static void visit_map(char *name)
{
    char map[MAX_QPATH];
    int mode;

    COM_StripExtension(name + strlen("maps/"), map);
    for (mode = 0; mode < 5; mode++)
        write_level(map, mode);
}

static void each_map(void (*visit)(char *name))
{
    int index;

    for (index = 0; index < 3; index++)
        each_file(index, ".bsp", visit);
}

int main(int argc, char **argv)
{
    extern cvar_t *host_speeds;
    const char *verb = argc > 3 ? argv[1] : "";

    if (argc != (!strcmp(verb, "frames") ? 6 : !strcmp(verb, "rooms") ? 5 : 4)) {
        fprintf(stderr, "usage: refgame levels|deeds|items|hits <data folder> <game library>\n"
                        "       refgame rooms <data folder> <game library> <file>\n"
                        "       refgame frames <data folder> <game library> <map> <frames>\n");
        return 2;
    }
    writes_each = getenv("SWIFTQUAKE2_EACH") != NULL;
    only_map = getenv("SWIFTQUAKE2_MAP");
    reference_game_path = argv[3];
    reference_game_loaded = find_game_state;
    if (!getenv("SWIFTQUAKE2_CONSOLE"))
        reference_console = to_nowhere;
    start_qcommon(argv[2]);
    host_speeds = Cvar_Get("host_speeds", "0", 0);
    developer = Cvar_Get("developer", "0", 0);
    dedicated = Cvar_Get("dedicated", "0", CVAR_NOSET);
    Cvar_Get("reference_monsters", "0", 0);
    Cvar_Get("reference_players", "0", 0);
    Netchan_Init();
    SV_Init();
    printf("# id's game without monsters and the players' own frames: a digest of all that it knows\n");
    if (!strcmp(verb, "levels")) {
        printf("map\tmode\tslots\tused\trandom\tdigest\n");
        each_map(visit_map);
    } else if (!strcmp(verb, "frames")) {
        printf("frame\tslots\tused\trandom\tdigest\n");
        run_frames(argv[4], atoi(argv[5]));
    } else if (!strcmp(verb, "deeds")) {
        printf("map\tframe\tslots\trandom\tdigest\n");
        each_map(do_deeds);
    } else if (!strcmp(verb, "rooms")) {
        printf("room\tframe\tslots\trandom\tdigest\n");
        play_rooms(argv[4]);
    } else if (!strcmp(verb, "items")) {
        printf("mode\tdmflags\tfill\trandom\tdigest\n");
        handle_items();
    } else if (!strcmp(verb, "hits")) {
        printf("mode\tdmflags\thits\tdigest\n");
        deal_hits();
    } else {
        Sys_Error("refgame can't do %s", verb);
    }
    return 0;
}
