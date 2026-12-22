/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * refkeys: id's keyboard code (keys.c), driven by a script.
 *
 *     refkeys <script>
 *
 * It takes the place of null/cl_null.c: the parts of the client that keys.c calls only leave a row in the trace.
 */
#include "../client/client.h"
#include "core_verbs.h"
#include "reference.h"
#include "script.h"

#define STEP(word) else if (!strcmp(field[0], word))

int reference_clock;
const char *reference_game_path;
unsigned long long *reference_game_calls;

client_static_t cls;
client_state_t cl;
console_t con;

/* ---- What the engine and keys.c call in the client ---- */

void CL_Init(void) {}
void CL_Drop(void) {}
void CL_Shutdown(void) {}
void CL_Frame(int msec) {}
void Con_Print(char *text) {}
void SCR_DebugGraph(float value, int color) {}
void SCR_BeginLoadingPlaque(void) {}
void SCR_EndLoadingPlaque(void) {}
void SCR_UpdateScreen(void) { trace("client", "update screen"); }
void Con_ToggleConsole_f(void) { trace("client", "toggle console"); }
void M_Menu_Main_f(void) { trace("client", "main menu"); }
void M_Keydown(int key) { trace_number("menu key", key); }
void Cmd_ForwardToServer(void) { Com_Printf("Unknown command \"%s\"\n", Cmd_Argv(0)); }

/* ---- The script ---- */

extern char key_lines[32][256];
extern int key_linepos, edit_line;
extern sizebuf_t cmd_text;

static void unused_command(void) {}

static void set_destination(const char *name)
{
    cls.key_dest = !strcmp(name, "game") ? key_game : !strcmp(name, "console") ? key_console
        : !strcmp(name, "message") ? key_message : key_menu;
}

static const char *destination_name(void)
{
    static const char *names[] = {"game", "console", "message", "menu"};

    return names[cls.key_dest];
}

static void write_bindings(void)
{
    char text[1024];
    FILE *file = tmpfile();

    Key_WriteBindings(file);
    rewind(file);
    while (fgets(text, sizeof(text), file))
        trace("written", text);
    fclose(file);
}

/* The state that keys.c left behind, where the step could have changed it. */
static void trace_state(void)
{
    if (cmd_text.cursize) {
        char text[8193];

        memcpy(text, cmd_text.data, cmd_text.cursize);
        text[cmd_text.cursize] = 0;
        cmd_text.cursize = 0;
        trace("buffer", text);
    }
    /* console.c: Con_DrawInput ends the line at the cursor, and keys.c counts on that after a backspace. */
    key_lines[edit_line][key_linepos] = 0;
    if (cls.key_dest == key_console)
        trace("line", key_lines[edit_line]);
    if (cls.key_dest == key_message)
        trace("chat", chat_buffer);
}

int main(int argc, char **argv)
{
    static const char *commands[] = {"+attack", "+use", "say", "screenshot", "sizeup"};
    char text[64];
    int index;

    if (argc != 2) {
        fprintf(stderr, "usage: refkeys <script>\n");
        return 2;
    }
    start_core();
    for (index = 0; index < sizeof(commands) / sizeof(commands[0]); index++)
        Cmd_AddCommand((char *)commands[index], unused_command);
    Cvar_Get("sensitivity", "3", 0);
    Key_Init();
    con.current = con.display = 1000;
    con.totallines = 400;

    script_open(argv[1], "id's keys.c");
    while (script_next()) {
        if (!strcmp(field[0], "run")) Cbuf_ExecuteText(EXEC_NOW, field[1]);
        STEP("destination") set_destination(field[1]);
        STEP("connected") cls.state = atoi(field[1]) ? ca_active : ca_disconnected;
        STEP("demo-loop") cl.attractloop = atoi(field[1]);
        STEP("layouts") cl.frame.playerstate.stats[STAT_LAYOUTS] = atoi(field[1]);
        STEP("team-chat") chat_team = atoi(field[1]);
        STEP("clipboard") reference_clipboard = strdup(field[1]);
        STEP("down") { Key_Event(atoi(field[1]), true, atoi(field[2])); trace_state(); }
        STEP("up") { Key_Event(atoi(field[1]), false, atoi(field[2])); trace_state(); }
        STEP("press") { /* each character of a text, down and up */
            char *c;
            for (c = field[1]; *c; c++) {
                Key_Event((byte)*c, true, 0);
                Key_Event((byte)*c, false, 0);
            }
            trace_state();
        }
        STEP("release-all") { Key_ClearStates(); trace_state(); }
        STEP("any") trace_number("any key down", anykeydown);
        STEP("where") {
            sprintf(text, "%s %d", destination_name(), con.display - con.current);
            trace("where", text);
        }
        STEP("number") { sprintf(text, "%s", field[1]); trace_number("key", Key_StringToKeynum(text)); }
        STEP("name") trace("key", Key_KeynumToString(atoi(field[1])));
        STEP("write") write_bindings();
        else script_fail("unknown step");
    }
    return 0;
}
