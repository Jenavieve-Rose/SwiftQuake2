/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * refnetwork demos: id's CL_ParseServerMessage on every message of the retail demos.
 *
 * It takes the place of cl_main.c, the console, the sound and the screen for the files of the client that take
 * messages apart, which are id's own.
 */
#include "../client/client.h"
#include "network_capture.h"
#include "reference.h"
#include "retail.h"

#define MESSAGES 100

client_static_t cls;
client_state_t cl;
centity_t cl_entities[MAX_EDICTS];
entity_state_t cl_parse_entities[MAX_PARSE_ENTITIES];
console_t con;
refexport_t re;
viddef_t viddef;
char *keybindings[256];
char cl_weaponmodels[MAX_CLIENTWEAPONMODELS][MAX_QPATH];
int num_cl_weaponmodels, gun_frame;
struct model_s *gun_model;
cvar_t *cl_footsteps, *cl_gun, *cl_noskins, *cl_predict, *cl_showclamp, *cl_shownet, *cl_timedemo, *cl_vwep, *hand;

/* ---- What id's code calls in the rest of the client ---- */

void CL_Init(void) {}
void CL_Drop(void) {}
void CL_Shutdown(void) {}
void CL_Frame(int msec) {}
void CL_AddNetgraph(void) {}
void CL_CheckPredictionError(void) {}
void CL_RequestNextDownload(void) {}
void CL_WriteDemoMessage(void) {}
void Cmd_ForwardToServer(void) {}
void Con_Print(char *text) {}
void Key_Init(void) {}
char *Key_KeynumToString(int keynum) { return ""; }
void SCR_BeginLoadingPlaque(void) {}
void SCR_CenterPrint(char *text) {}
void SCR_DebugGraph(float value, int color) {}
void SCR_DirtyScreen(void) {}
void SCR_EndLoadingPlaque(void) {}
void SCR_PlayCinematic(char *name) {}
void S_BeginRegistration(void) {}
void S_EndRegistration(void) {}
struct sfx_s *S_RegisterSound(char *name) { return NULL; }
void S_StartLocalSound(char *name) {}
void S_StartSound(vec3_t origin, int entnum, int entchannel, struct sfx_s *sfx, float fvol, float attenuation,
                  float timeofs) {}
void V_AddEntity(entity_t *entity) {}
void V_AddLight(vec3_t org, float intensity, float r, float g, float b) {}
void V_AddLightStyle(int style, float r, float g, float b) {}
void V_AddParticle(vec3_t org, int color, float alpha) {}

/* As in cl_main.c, but for the sound. */
void CL_ClearState(void)
{
    CL_ClearEffects();
    CL_ClearTEnts();
    memset(&cl, 0, sizeof(cl));
    memset(&cl_entities, 0, sizeof(cl_entities));
    SZ_Clear(&cls.netchan.message);
}

void start_client(void)
{
    cl_footsteps = Cvar_Get("cl_footsteps", "1", 0);
    cl_gun = Cvar_Get("cl_gun", "1", 0);
    cl_noskins = Cvar_Get("cl_noskins", "0", 0);
    cl_predict = Cvar_Get("cl_predict", "1", 0);
    cl_showclamp = Cvar_Get("showclamp", "0", 0);
    cl_shownet = Cvar_Get("cl_shownet", "0", 0);
    cl_timedemo = Cvar_Get("timedemo", "0", 0);
    cl_vwep = Cvar_Get("cl_vwep", "1", 0);
    hand = Cvar_Get("hand", "0", 0);
    CL_ClearState();
}

void read_player(player_state_t *from, player_state_t *to)
{
    void CL_ParsePlayerstate(frame_t *oldframe, frame_t *newframe);
    static frame_t old_frame, new_frame;

    if (from)
        old_frame.playerstate = *from;
    CL_ParsePlayerstate(from ? &old_frame : NULL, &new_frame);
    *to = new_frame.playerstate;
}

/* ---- The values that traced_reads.h puts into the digest ---- */

int traced_read_byte(sizebuf_t *message)
{
    int value = MSG_ReadByte(message);

    add_integer(value);
    return value;
}

int traced_read_short(sizebuf_t *message)
{
    int value = MSG_ReadShort(message);

    add_integer(value);
    return value;
}

int traced_read_long(sizebuf_t *message)
{
    int value = MSG_ReadLong(message);

    add_integer(value);
    return value;
}

char *traced_read_string(sizebuf_t *message)
{
    char *text = MSG_ReadString(message);

    add_integer((int)strlen(text));
    add_block(text, (int)strlen(text));
    return text;
}

void traced_read_position(sizebuf_t *message, vec3_t position)
{
    MSG_ReadPos(message, position);
    add_vector(position);
}

void traced_read_direction(sizebuf_t *message, vec3_t direction)
{
    MSG_ReadDir(message, direction);
    add_vector(direction);
}

/* ---- The demos ---- */

static FILE *demo;

static void add_frame(void)
{
    int index;

    add_integer(cl.frame.serverframe);
    add_integer(cl.frame.deltaframe);
    add_integer(cl.frame.valid);
    add_integer(cl.surpressCount);
    add_block(cl.frame.areabits, sizeof(cl.frame.areabits));
    add_player(&cl.frame.playerstate);
    add_integer(cl.frame.num_entities);
    for (index = 0; index < cl.frame.num_entities; index++)
        add_entity(&cl_parse_entities[(cl.frame.parse_entities + index) & (MAX_PARSE_ENTITIES - 1)]);
}

static void add_baselines(void)
{
    int index;

    for (index = 0; index < MAX_EDICTS; index++)
        add_entity(&cl_entities[index].baseline);
}

static int next_message(void)
{
    int length;

    if (fread(&length, 4, 1, demo) != 1 || length == -1)
        return false;
    if (length < 0 || length > MAX_MSGLEN)
        Sys_Error("a message of %i bytes", length);
    SZ_Init(&net_message, net_message_buffer, sizeof(net_message_buffer));
    net_message.cursize = length;
    if (fread(net_message_buffer, length, 1, demo) != 1)
        Sys_Error("the demo ends in a message");
    return true;
}

static const char *current_game;

static void demo_rows(char *name)
{
    int block, count = MESSAGES, last_frame;

    choose_game(current_game);
    if (FS_FOpenFile(name, &demo) == -1)
        Sys_Error("no demo %s", name);
    CL_ClearState();
    for (block = 0; count == MESSAGES; block++) {
        int frames = 0, entities = 0;

        begin_digest();
        for (count = 0; count < MESSAGES && next_message(); count++) {
            last_frame = cl.frame.serverframe;
            CL_ParseServerMessage();
            if (cl.frame.serverframe != last_frame) {
                add_frame();
                frames++;
                entities += cl.frame.num_entities;
            }
            end_item(va("%s %s %i", current_game, name, block), count);
        }
        if (!count)
            break;
        add_baselines();
        printf("%s\t%s\t%i\t%i\t%i\t%i\t%i\t", current_game, name, cls.serverProtocol, block, count, frames, entities);
        write_digest();
    }
    FS_FCloseFile(demo);
}

static void no_console(char *text) {}

void demos_verb(void)
{
    int archive;

    start_client();
    reference_console = no_console;
    Com_SetServerState(1); /* as while a demo plays, so that protocols 26 and 32 are taken */
    printf("# the retail demos in id's client, 100 messages in a row: every value read, every frame, every baseline\n"
           "game\tdemo\tprotocol\tblock\tmessages\tframes\tentities\tdigest\n");
    for (archive = 0; archive < ARCHIVES; archive++) {
        current_game = archives[archive].game;
        each_file(archive, ".dm2", demo_rows);
    }
}
