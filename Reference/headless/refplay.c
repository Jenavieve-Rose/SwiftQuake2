/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * refplay: id's server with the scripted game and scripted clients, on a line that loses, repeats and delays packets.
 *
 *     refplay alone|crowd|lossy|wild|together <data folder> <scripted game library>
 *     refplay base1|frags|armoury|partners|chat|wet|guests <data folder> <base game library>
 *     refplay fact1|jail5|city2|lab|strike|tour <data folder> <base game library>
 *     refplay arena|brawl <data folder> <base game library> <file of rounds>
 *
 * The runs of the second line play id's own game without monsters, with the clients of play_script.c, and each row
 * stands for all that the game knows as well. SWIFTQUAKE2_STEP=N lists every value after that step. The third and
 * the fourth have monsters (hunt_script.c). A file of rounds has entities that stand for a map's own; each round is a
 * run by itself and begins with the line "round NAME MAP SKILL STEPS". SWIFTQUAKE2_ROUND names the only one to play.
 *
 * The clients join, answer the sign-on, move, type commands, fall silent and leave. Each row stands for every packet
 * that the server sent in 100 steps of 50 ms, and for every entity after each of them. The steps come from SplitMix64, which the Swift tests have too.
 * SWIFTQUAKE2_EACH=1 in the environment writes a row for every packet, with its bytes,
 * and one for every step, with the clients' next random number.
 */
#include <sys/wait.h>
#include <unistd.h>
#include "../server/server.h"
#include "play_script.h"
#include "seeded_digest.h"
#include "state_digest.h"
#include "reference.h"
#include "retail.h"

#define CLIENTS 32
#define QUEUE 512
#define STEP 50
#define ROW_STEPS 100

int reference_clock;
const char *reference_game_path;
unsigned long long *reference_game_calls;
extern cvar_t *qport, *developer;
void Netchan_Init(void);
void SV_WipeSavegame(char *name);

typedef struct { int client, length, frame; byte data[MAX_MSGLEN]; } packet_t;
typedef struct { packet_t *list; int count; } queue_t;

typedef struct {
    const char *name, *map, *next_map;
    int players, mode, steps, loss, is_wild, seed; /* mode: 0 alone, 1 deathmatch, 2 co-operative */
    const char *spot[3], *next_spot[3];
    int movers, portals, areas;
    int kind; /* PLAY_SCRIPTED, or what play_script.c does */
    int skill;
    const char *label; /* what the rows are called, or NULL for the map's name */
} scenario_t;

static const scenario_t scenarios[] = {
    {"alone", "base1", NULL, 1, 0, 1000, 0, 0, 0x6200, {"-392", "840", "-104"}, {0}, 8, 3, 3},
    {"crowd", "q2dm1", NULL, 32, 1, 600, 0, 0, 0x6400, {"544", "352", "482"}, {0}, 2, 1, 2},
    {"lossy", "fact1", NULL, 8, 1, 1000, 25, 0, 0x6500, {"-496", "192", "24"}, {0}, 8, 9, 4},
    {"wild", "base1", "strike", 12, 1, 1600, 5, 1, 0x6600, {"-392", "840", "-104"}, {"2400", "32", "-592"}, 8, 3, 3},
    {"together", "jail1", "*base2$bunk1", 4, 2, 1000, 2, 1, 0x6610, {"-2984", "-792", "-88"}, {"-32", "-32", "8"}, 8, 1, 2},
    {"base1", "base1", NULL, 1, 0, 4000, 0, 0, 0x8100, {0}, {0}, 0, 0, 0, PLAY_ALONE},
    {"frags", "q2dm1", NULL, 4, 1, 4000, 0, 0, 0x8400, {0}, {0}, 0, 0, 0, PLAY_FRAGS},
    {"armoury", "base1", NULL, 2, 1, 3520, 0, 0, 0x8200, {0}, {0}, 0, 0, 0, PLAY_ARMOURY},
    {"partners", "base1", NULL, 3, 2, 4000, 0, 0, 0x8500, {0}, {0}, 0, 0, 0, PLAY_TOGETHER},
    {"chat", "q2dm1", NULL, 8, 1, 2000, 0, 0, 0x8600, {0}, {0}, 0, 0, 0, PLAY_CHAT},
    {"wet", "fact2", NULL, 3, 1, 3000, 0, 0, 0x8700, {0}, {0}, 0, 0, 0, PLAY_WET},
    {"guests", "security$jail3", NULL, 3, 2, 1200, 0, 0, 0x8800, {0}, {0}, 0, 0, 0, PLAY_GUESTS},
    {"fact1", "fact1", NULL, 1, 0, 6000, 0, 0, 0x9210, {0}, {0}, 0, 0, 0, PLAY_HUNT, 1},
    {"jail5", "jail5", NULL, 1, 0, 6000, 0, 0, 0x9220, {0}, {0}, 0, 0, 0, PLAY_HUNT, 2},
    {"city2", "city2", NULL, 1, 0, 6000, 0, 0, 0x9230, {0}, {0}, 0, 0, 0, PLAY_HUNT, 3},
    {"lab", "lab", NULL, 1, 0, 6000, 0, 0, 0x9240, {0}, {0}, 0, 0, 0, PLAY_HUNT, 0},
    {"strike", "strike", NULL, 1, 0, 6000, 0, 0, 0x9250, {0}, {0}, 0, 0, 0, PLAY_HUNT, 1},
    {"tour", "base1", NULL, 1, 0, 4400, 0, 0, 0x9600, {0}, {0}, 0, 0, 0, PLAY_TOUR, 1},
    {"arena", NULL, NULL, 1, 0, 0, 0, 0, 0x9100, {0}, {0}, 0, 0, 0, PLAY_ARENA},
    {"brawl", NULL, NULL, 1, 0, 0, 0, 0, 0x9300, {0}, {0}, 0, 0, 0, PLAY_BRAWL},
};

typedef struct {
    int number, is_connected, has_entered, challenge, last_frame, silence, unheard;
    netchan_t channel;
    usercmd_t commands[3];
    queue_t inbox, late;
    play_habit_t habit;
} player_t;

static const scenario_t *play;
static player_t players[CLIENTS];
static queue_t outbox, arriving;
static int next_arrival, from_client; /* from_client: a scripted client sends, not the server */
static player_t *sender;
static int packet_count, byte_count, packet_number;
static int current_step, listed_step;

/* ---- The line ---- */

static void put(queue_t *queue, int client, const void *data, int length, int frame)
{
    packet_t *packet;

    if (!queue->list)
        queue->list = malloc(QUEUE * sizeof(packet_t));
    if (queue->count == QUEUE)
        Sys_Error("too many packets");
    packet = &queue->list[queue->count++];
    packet->client = client;
    packet->length = length;
    packet->frame = frame;
    memcpy(packet->data, data, length);
}

static netadr_t address_of(int client)
{
    netadr_t address;

    memset(&address, 0, sizeof(address));
    if (play->mode == 0) {
        address.type = NA_LOOPBACK;
        return address;
    }
    address.type = NA_IP;
    address.ip[0] = 10;
    address.ip[3] = 1 + client;
    address.port = BigShort(27901);
    return address;
}

static void take_packet(int length, void *data, netadr_t to)
{
    if (!from_client) {
        put(&outbox, to.type == NA_LOOPBACK ? 0 : to.ip[3] - 1, data, length, sv.framenum);
        return;
    }
    if (number_below(100) < play->loss)
        return;
    if (play->loss && number_below(40) == 0) {
        put(&sender->late, sender->number, data, length, 0);
        return;
    }
    put(&arriving, sender->number, data, length, 0);
    if (play->loss && number_below(50) == 0)
        put(&arriving, sender->number, data, length, 0);
}

static qboolean next_packet(netadr_t *from, sizebuf_t *message)
{
    packet_t *packet;

    if (next_arrival == arriving.count) {
        next_arrival = arriving.count = 0;
        return false;
    }
    packet = &arriving.list[next_arrival++];
    *from = address_of(packet->client);
    memcpy(message->data, packet->data, packet->length);
    message->cursize = packet->length;
    message->readcount = 0;
    return true;
}

static void write_packet(const packet_t *packet)
{
    int index;

    printf("%s/%i/%i\t%i\t", play->map, packet->client, packet->frame, packet_number++);
    for (index = 0; index < packet->length; index++)
        printf("%02x", packet->data[index]);
    printf("\n");
}

static void deliver(void)
{
    int index;

    for (index = 0; index < outbox.count; index++) {
        packet_t *packet = &outbox.list[index];

        packet_count++;
        byte_count += packet->length;
        add_integer(packet->client);
        add_integer(packet->length);
        add_block(packet->data, packet->length);
        if (writes_each)
            write_packet(packet);
        if (number_below(100) >= play->loss)
            put(&players[packet->client].inbox, packet->client, packet->data, packet->length, packet->frame);
    }
    outbox.count = 0;
}

/* ---- What a client says ---- */

static void say_aside(player_t *player, const char *text)
{
    netadr_t server = address_of(player->number);

    sender = player;
    from_client = true;
    Netchan_OutOfBandPrint(NS_CLIENT, server, "%s", text);
    from_client = false;
}

static void command(player_t *player, const char *text)
{
    MSG_WriteByte(&player->channel.message, clc_stringcmd);
    MSG_WriteString(&player->channel.message, (char *)text);
}

static char *settings(player_t *player)
{
    static const char *skins[4] = {"male/grunt", "female/athena", "male/banned", "male/unwanted"};
    static char text[256];
    int version, skin, rate, level, fov;

    if (play->kind) {
        draw_settings(play->kind, player->number, text);
        return text;
    }
    version = number_below(10), skin = number_below(play->is_wild ? 4 : 2), rate = 500 + number_below(15000);
    level = number_below(4), fov = number_below(200);

    if (player->is_connected)
        skin &= 1;
    sprintf(text, "\\name\\player%i_%i\\skin\\%s\\rate\\%i\\msg\\%i\\fov\\%i", player->number, version, skins[skin],
            rate, level, fov);
    return text;
}

static void transmit(player_t *player, sizebuf_t *message)
{
    sender = player;
    from_client = true;
    qport->value = (float)(1000 + player->number);
    Netchan_Transmit(&player->channel, message->cursize, message->data);
    from_client = false;
}

/* A movement of the scripted game's players. */
static void draw_wild_move(usercmd_t *next)
{
    next->msec = number_below(20) ? STEP : 200;
    next->buttons = number_below(6) == 0;
    next->angles[0] = (short)(number_below(16384) - 8192);
    next->angles[1] = (short)(number_below(65536) - 32768);
    next->forwardmove = (short)(number_below(3) * 200 - 200);
    next->sidemove = (short)(number_below(3) * 200 - 200);
    next->upmove = (short)(number_below(5) == 0 ? 200 : number_below(9) == 0 ? -200 : 0);
    next->impulse = (byte)number_below(8);
    next->lightlevel = (byte)number_below(256);
}

static void write_move(player_t *player, sizebuf_t *message)
{
    usercmd_t nothing, *next = &player->commands[2];
    int start, last = player->last_frame, choice;

    player->commands[0] = player->commands[1];
    player->commands[1] = player->commands[2];
    memset(next, 0, sizeof(*next));
    if (play->kind) {
        next->msec = STEP;
        draw_move(play->kind, player->number, current_step, &player->habit, next);
    } else {
        draw_wild_move(next);
        choice = number_below(50);
        if (choice == 0)
            last = -1;
        else if (choice < 4)
            last -= number_below(15);
    }

    memset(&nothing, 0, sizeof(nothing));
    MSG_WriteByte(message, clc_move);
    start = message->cursize;
    MSG_WriteByte(message, 0);
    MSG_WriteLong(message, last);
    MSG_WriteDeltaUsercmd(message, &nothing, &player->commands[0]);
    MSG_WriteDeltaUsercmd(message, &player->commands[0], &player->commands[1]);
    MSG_WriteDeltaUsercmd(message, &player->commands[1], &player->commands[2]);
    message->data[start] = COM_BlockSequenceCRCByte(message->data + start + 1, message->cursize - start - 1,
                                                    player->channel.outgoing_sequence);
    if (!play->kind && number_below(100) == 0)
        message->data[start] ^= 1;
}

/* ---- What a client hears ---- */

/* Returns the rest of the line behind a word in a packet, or NULL. */
static const char *line_after(const byte *data, int length, const char *word)
{
    static char line[256];
    const byte *found = memmem(data, length, word, strlen(word));
    int count = 0;

    if (!found)
        return NULL;
    for (found += strlen(word); found < data + length && *found && *found != '\n' && count < 255; found++)
        line[count++] = (char)*found;
    line[count] = 0;
    return line;
}

static void hear_aside(player_t *player, const packet_t *packet)
{
    const byte *text = packet->data + 4;
    int length = packet->length - 4;
    const char *rest = line_after(text, length, "challenge ");

    if (rest) {
        player->challenge = atoi(rest);
        say_aside(player, va("connect %i %i %i \"%s\"\n", PROTOCOL_VERSION, 1000 + player->number, player->challenge,
                             settings(player)));
    } else if (line_after(text, length, "client_connect") && !player->is_connected) {
        Netchan_Setup(NS_CLIENT, &player->channel, address_of(player->number), 1000 + player->number);
        player->is_connected = true;
        player->has_entered = false;
        player->last_frame = -1;
        memset(player->commands, 0, sizeof(player->commands));
        command(player, "new");
    }
}

static void hear(player_t *player, packet_t *packet)
{
    sizebuf_t message;
    const char *rest;
    byte *data;
    int length;

    player->unheard = 0;
    if (*(int *)packet->data == -1) {
        hear_aside(player, packet);
        return;
    }
    if (!player->is_connected)
        return;
    SZ_Init(&message, packet->data, sizeof(packet->data));
    message.cursize = packet->length;
    if (!Netchan_Process(&player->channel, &message))
        return;
    data = message.data + message.readcount;
    length = message.cursize - message.readcount;
    if (player->has_entered)
        player->last_frame = packet->frame;
    if ((rest = line_after(data, length, "cmd configstrings ")))
        command(player, va("configstrings %s", rest));
    else if ((rest = line_after(data, length, "cmd baselines ")))
        command(player, va("baselines %s", rest));
    else if ((rest = line_after(data, length, "precache "))) {
        command(player, va("begin %s", rest));
        player->has_entered = true;
        player->last_frame = -1;
    } else if (line_after(data, length, "reconnect")) {
        command(player, "new");
        player->has_entered = false;
    }
}

static void do_something(player_t *player)
{
    static const char *typed[6] = {"use blaster", "say hello there", "inven", "wave 1", "info", "score \"a b\" c"};
    int choice;

    if (play->kind) {
        const char *text = player->has_entered ? draw_command(play->kind, player->number, current_step) : NULL;

        if (text)
            command(player, text);
        if (number_below(300) == 0) {
            MSG_WriteByte(&player->channel.message, clc_userinfo);
            MSG_WriteString(&player->channel.message, settings(player));
        }
        return;
    }
    choice = number_below(400);
    if (choice == 0 && play->is_wild) {
        player->silence = number_below(80);
    } else if (choice == 1 && play->is_wild) {
        command(player, "disconnect");
    } else if (choice == 2) {
        say_aside(player, "status\n");
    } else if (choice == 3) {
        say_aside(player, va("info %i\n", number_below(2) ? PROTOCOL_VERSION : 33));
    } else if (choice == 4) {
        say_aside(player, "ping");
    } else if (choice == 5 && play->is_wild) { /* joins again without leaving */
        say_aside(player, "getchallenge\n");
    } else if (choice < 20) {
        command(player, typed[number_below(6)]);
    } else if (choice < 24) {
        MSG_WriteByte(&player->channel.message, clc_userinfo);
        MSG_WriteString(&player->channel.message, settings(player));
    }
}

static void step_player(player_t *player)
{
    sizebuf_t message;
    byte data[MAX_MSGLEN];
    int index;

    for (index = 0; index < player->late.count; index++)
        put(&arriving, player->number, player->late.list[index].data, player->late.list[index].length, 0);
    player->late.count = 0;
    if (++player->unheard > 60)
        player->is_connected = false;
    for (index = 0; index < player->inbox.count; index++)
        hear(player, &player->inbox.list[index]);
    player->inbox.count = 0;
    if (!player->is_connected) {
        if (number_below(8) == 0)
            say_aside(player, "getchallenge\n");
        return;
    }
    if (player->silence > 0) {
        player->silence--;
        return;
    }
    do_something(player);
    SZ_Init(&message, data, sizeof(data));
    if (player->has_entered)
        write_move(player, &message);
    transmit(player, &message);
}

/* ---- A run ---- */

static void add_entities(void)
{
    int index;

    add_integer(ge->num_edicts);
    for (index = 0; index < ge->num_edicts; index++) {
        edict_t *entity = EDICT_NUM(index);

        add_integer(entity->inuse);
        if (!entity->inuse)
            continue;
        add_vector(entity->s.origin);
        add_vector(entity->s.angles);
        add_vector(entity->s.old_origin);
        add_integer(entity->s.modelindex);
        add_integer(entity->s.modelindex2);
        add_integer(entity->s.frame);
        add_integer(entity->s.skinnum);
        add_integer(entity->s.effects);
        add_integer(entity->s.renderfx);
        add_integer(entity->s.solid);
        add_integer(entity->s.sound);
        add_integer(entity->s.event);
        add_integer(entity->svflags);
        add_integer(entity->solid);
        add_integer(entity->owner && entity->owner->inuse ? NUM_FOR_EDICT(entity->owner) : 0);
        add_integer(entity->linkcount);
        add_integer(entity->num_clusters);
        add_integer(entity->areanum);
        add_integer(entity->areanum2);
        add_vector(entity->absmin);
        add_vector(entity->absmax);
    }
}

static void place_game(const char *const *spot)
{
    Cvar_Set("spot_x", (char *)spot[0]);
    Cvar_Set("spot_y", (char *)spot[1]);
    Cvar_Set("spot_z", (char *)spot[2]);
}

static void operate(int step)
{
    if (play->kind) {
        operate_game(play->kind, step, play->map);
        return;
    }
    if (step == 300)
        Cvar_Set("sv_enforcetime", play->is_wild ? "0" : "1");
    if (step == 350)
        Cmd_ExecuteString("sv good evening");
    if (!play->is_wild)
        return;
    if (step == 400)
        Cmd_ExecuteString("kick 1");
    if (step == 500) {
        place_game(play->next_spot);
        Cmd_ExecuteString(va("gamemap %s", play->next_map));
    }
    if (step == 900) {
        place_game(play->spot);
        Cmd_ExecuteString(va("map %s", play->map));
    }
}

/* Adds all that the game knows, and lists it for one step. */
static void add_state(int step)
{
    int lists = writes_each;

    writes_each = step == listed_step;
    read_state(va("%i", step));
    writes_each = lists;
    if (writes_each) {
        printf("state/%i\t%llu\t", step, *reference_game_calls);
        peek_digest();
    }
}

static void run_scenario(void)
{
    int step, index, joined;

    Cbuf_Init();
    Cmd_ExecuteString("killserver");
    memset(&outbox.count, 0, sizeof(outbox.count));
    arriving.count = next_arrival = 0;
    for (index = 0; index < CLIENTS; index++) {
        free(players[index].inbox.list);
        free(players[index].late.list);
        memset(&players[index], 0, sizeof(players[index]));
        players[index].number = index;
    }
    seed = (unsigned)play->seed;
    Cvar_Set("sv_enforcetime", "0");
    Cvar_Set("timeout", "3");
    Cvar_Set("sv_reconnect_limit", "1");
    Cvar_Set("deathmatch", play->mode == 1 ? "1" : "0");
    Cvar_Set("coop", play->mode == 2 ? "1" : "0");
    Cvar_Set("maxclients", va("%i", play->players));
    if (play->kind >= PLAY_HUNT)
        Cvar_Set("skill", va("%i", play->skill));
    Cvar_SetValue("movers", play->movers);
    Cvar_SetValue("portals", play->portals);
    Cvar_SetValue("areas", play->areas);
    if (play->kind)
        Cvar_Set("cheats", "1"); /* a new map takes it over */
    else
        place_game(play->spot);
    /* In quotes the start behind the $ isn't taken for a variable, and only gamemap takes one. */
    Cmd_ExecuteString(va(strchr(play->map, '$') ? "gamemap \"%s\"" : "map %s", play->map));
    packet_count = byte_count = packet_number = 0;
    begin_digest();
    for (step = 1; step <= play->steps; step++) {
        current_step = step;
        if (play->kind == PLAY_TOUR)
            Cbuf_Execute(); /* the game's own gamemap */
        operate(step);
        for (index = 0; index < play->players; index++)
            step_player(&players[index]);
        reference_clock += STEP;
        Sys_Milliseconds();
        SV_Frame(STEP);
        deliver();
        add_entities();
        if (play->kind)
            add_state(step);
        if (writes_each) {
            unsigned long long state = seed;

            printf("%s/step/%i\t0\t%016llx\n", play->map, step, next_number());
            seed = state;
        }
        if (step % ROW_STEPS)
            continue;
        for (index = joined = 0; index < play->players; index++)
            joined += svs.clients[index].state == cs_spawned;
        printf("%s\t%i\t%i\t%i\t%i\t%i\t", play->label ? play->label : play->kind == PLAY_TOUR ? sv.name : play->map, play->players, step, joined, packet_count, byte_count);
        write_digest();
        packet_count = byte_count = 0;
        begin_digest();
    }
}

/* Plays each round of a file. Its text stands behind the line that says which map and how long. */
static void run_rounds(const char *path)
{
    const char *only = getenv("SWIFTQUAKE2_ROUND");
    static char text[1 << 20];
    FILE *file = fopen(path, "rb");
    char *round, *next;
    scenario_t own = *play;
    pid_t child;
    int status;

    if (!file)
        Sys_Error("no file %s", path);
    text[fread(text, 1, sizeof(text) - 1, file)] = 0;
    fclose(file);
    for (round = strstr(text, "round "); round; round = next) {
        char name[64], map[64];

        next = strstr(round, "\nround ");
        if (next)
            *next++ = 0;
        if (sscanf(round, "round %63s %63s %i %i", name, map, &own.skill, &own.steps) != 4)
            Sys_Error("a round without a name, a map, a skill or a length");
        own.seed++;
        if (only && strcmp(only, name))
            continue;
        own.map = map;
        own.label = name;
        own_entities = strchr(round, '\n') + 1;
        play = &own;
        /* Nothing of a round, such as the clock or the engine's random numbers, may reach the next. */
        fflush(stdout);
        child = fork();
        if (child < 0)
            Sys_Error("no process for a round");
        if (!child) {
            run_scenario();
            fflush(stdout);
            _exit(0);
        }
        if (waitpid(child, &status, 0) != child || status)
            Sys_Error("round %s ended badly", name);
    }
}

static void to_nowhere(char *text) {}

/* The server keeps the levels it has left in the game's folder, and gamemap takes up what it finds there. Each process
 * gets a folder of its own to write in, so that it finds nothing from another run. */
static void write_apart(void)
{
    extern char fs_gamedir[MAX_OSPATH];
    const char *temporary = getenv("TMPDIR");

    snprintf(fs_gamedir, sizeof(fs_gamedir), "%s/refplay-XXXXXX", temporary ? temporary : "/tmp");
    if (!mkdtemp(fs_gamedir))
        Sys_Error("no folder to write in");
}

static void remove_what_was_written(void)
{
    static const char *folders[] = {"/save/current", "/save/save0", "/save", ""};
    int index;

    SV_WipeSavegame("current");
    SV_WipeSavegame("save0");
    for (index = 0; index < 4; index++)
        rmdir(va("%s%s", FS_Gamedir(), folders[index]));
}

int main(int argc, char **argv)
{
    extern cvar_t *host_speeds;
    int index, count = sizeof(scenarios) / sizeof(scenarios[0]);

    for (index = 0; argc >= 4 && index < count; index++)
        if (!strcmp(argv[1], scenarios[index].name))
            play = &scenarios[index];
    if (!play || argc != (play->kind == PLAY_ARENA || play->kind == PLAY_BRAWL ? 5 : 4)) {
        fprintf(stderr, "usage: refplay alone|crowd|lossy|wild|together <data folder> <scripted game library>\n"
                        "       refplay base1|frags|armoury|partners|chat|wet|guests <data folder> <base game library>\n"
                        "       refplay fact1|jail5|city2|lab|strike|tour <data folder> <base game library>\n"
                        "       refplay arena|brawl <data folder> <base game library> <file of rounds>\n");
        return 2;
    }
    writes_each = getenv("SWIFTQUAKE2_EACH") != NULL;
    listed_step = getenv("SWIFTQUAKE2_STEP") ? atoi(getenv("SWIFTQUAKE2_STEP")) : 0;
    reference_game_path = argv[3];
    if (play->kind) {
        reference_game_loaded = find_played_game;
        tells_players = true;
        tells_monsters = play->kind >= PLAY_HUNT;
    }
    if (!getenv("SWIFTQUAKE2_CONSOLE"))
        reference_console = to_nowhere;
    start_qcommon(argv[2]);
    write_apart();
    host_speeds = Cvar_Get("host_speeds", "0", 0);
    developer = Cvar_Get("developer", "0", 0);
    dedicated = Cvar_Get("dedicated", "0", CVAR_NOSET);
    if (play->kind)
        Cvar_Get("reference_monsters", play->kind >= PLAY_HUNT ? "1" : "0", 0);
    Netchan_Init();
    SV_Init();
    reference_next_packet = next_packet;
    reference_take_packet = take_packet;
    printf("# id's server with the scripted game and scripted clients: what it sent in 100 steps of 50 ms, and its entities after each\n"
           "map\tplayers\tstep\tspawned\tpackets\tbytes\tdigest\n");
    if (argc == 5)
        run_rounds(argv[4]);
    else
        run_scenario();
    remove_what_was_written();
    return 0;
}
