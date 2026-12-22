/* SPDX-License-Identifier: GPL-2.0-or-later */
/* The verbs of refverbs that run a script: the text parser, info strings, commands and console variables. */
#include <unistd.h>

#include "../qcommon/qcommon.h"
#include "core_verbs.h"
#include "script.h"

#define STEP(word) else if (!strcmp(field[0], word))

extern void *z_chain[]; /* common.c's zone: two links to itself while it is empty */

void start_core(void)
{
    z_chain[0] = z_chain[1] = z_chain;
    Swap_Init();
    Cbuf_Init();
}

/* ---- Text ---- */

void text_verb(const char *path)
{
    char info[MAX_INFO_STRING] = "", out[1024];

    script_open(path, "id's q_shared.c: COM_Parse, the path helpers and the info strings");
    while (script_next()) {
        if (!strcmp(field[0], "parse")) {
            char *data = field[1], *token = COM_Parse(&data);

            while (data) {
                trace("token", token);
                token = COM_Parse(&data);
            }
        }
        STEP("strip") { COM_StripExtension(field[1], out); trace("path", out); }
        STEP("directory") { COM_FilePath(field[1], out); trace("path", out); }
        STEP("compare") trace_number("order", Q_strcasecmp(field[1], field[2]));
        STEP("clear") info[0] = 0;
        STEP("set") { Info_SetValueForKey(info, field[1], field[2]); trace("info", info); }
        STEP("remove") { Info_RemoveKey(info, field[1]); trace("info", info); }
        STEP("get") trace("value", Info_ValueForKey(info, field[1]));
        STEP("valid") trace_number("valid", Info_Validate(field[1]));
        STEP("list") Info_Print(info);
        else script_fail("unknown step");
    }
}

/* ---- Commands and console variables ---- */

static void probe(void)
{
    int index;

    trace("command", Cmd_Argv(0));
    for (index = 1; index < Cmd_Argc(); index++)
        trace("argument", Cmd_Argv(index));
    trace("arguments", Cmd_Args());
}

static void dump_variable(const cvar_t *variable)
{
    char text[2048];
    int bits;

    memcpy(&bits, &variable->value, sizeof(bits));
    sprintf(text, "%s=%s latched=%s flags=%d modified=%d value=%08x", variable->name, variable->string,
            variable->latched_string ? variable->latched_string : "-", variable->flags, variable->modified, bits);
    trace("variable", text);
}

/* The files that a script made, to be taken away again. */
static char made[16][512];
static int made_count;

static void write_file(const char *folder, const char *name, const char *text)
{
    char path[512];
    FILE *file;

    sprintf(path, "%s/%s", folder, name);
    file = fopen(path, "w");
    if (!file)
        script_fail("a file can't be written");
    fputs(text, file);
    fclose(file);
    if (made_count == sizeof(made) / sizeof(made[0]))
        script_fail("too many files");
    strcpy(made[made_count++], path);
}

static void remove_files(const char *folder, const char *base)
{
    while (made_count)
        unlink(made[--made_count]);
    rmdir(folder);
    rmdir(base);
}

void commands_verb(const char *path)
{
    extern cvar_t *cvar_vars;
    char base[64] = "/tmp/refverbs-XXXXXX", folder[128] = "";
    cvar_t *variable;

    start_core();
    Cmd_Init();
    Cvar_Init();
    script_open(path, "id's cmd.c and cvar.c");
    while (script_next()) {
        if (!strcmp(field[0], "register")) Cmd_AddCommand(CopyString(field[1]), probe);
        STEP("register-forwarded") Cmd_AddCommand(CopyString(field[1]), NULL);
        STEP("unregister") Cmd_RemoveCommand(field[1]);
        STEP("exists") trace_number("exists", Cmd_Exists(field[1]));
        STEP("add") Cbuf_AddText(field[1]);
        STEP("insert") Cbuf_InsertText(field[1]);
        STEP("fill") { /* so many copies of a text, each added by itself */
            int count = atoi(field[2]);
            while (count--)
                Cbuf_AddText(field[1]);
        }
        STEP("frame") Cbuf_Execute();
        STEP("now") Cbuf_ExecuteText(EXEC_NOW, field[1]);
        STEP("defer") Cbuf_CopyToDefer();
        STEP("restore") Cbuf_InsertFromDefer();
        STEP("tokenize") { Cmd_TokenizeString(field[1], false); probe(); }
        STEP("complete") { char *name = Cmd_CompleteCommand(field[1]); trace("completion", name ? name : "-"); }
        STEP("complete-variable") {
            char *name = Cvar_CompleteVariable(field[1]);
            trace("completion", name ? name : "-");
        }
        STEP("get") Cvar_Get(field[1], field[2], atoi(field[3]));
        STEP("set") Cvar_Set(field[1], field[2]);
        STEP("force") Cvar_ForceSet(field[1], field[2]);
        STEP("full") Cvar_FullSet(field[1], field[2], atoi(field[3]));
        STEP("number") Cvar_SetValue(field[1], (float)atof(field[2]));
        STEP("server") Com_SetServerState(atoi(field[1]));
        STEP("latched") Cvar_GetLatchedVars();
        STEP("userinfo") { trace("info", Cvar_Userinfo()); trace_number("userinfo modified", userinfo_modified); }
        STEP("sent") userinfo_modified = false;
        STEP("serverinfo") trace("info", Cvar_Serverinfo());
        STEP("dump") {
            for (variable = cvar_vars; variable; variable = variable->next)
                dump_variable(variable);
        }
        STEP("seen") {
            for (variable = cvar_vars; variable; variable = variable->next)
                variable->modified = false;
        }
        STEP("early") {
            COM_InitArgv(field_count, field);
            Cbuf_AddEarlyCommands(true);
        }
        STEP("late") {
            COM_InitArgv(field_count, field);
            trace_number("late", Cbuf_AddLateCommands());
        }
        STEP("file") {
            if (!folder[0]) { /* the first file: a game folder of its own, and id's file system over it */
                if (!mkdtemp(base))
                    script_fail("no temporary folder");
                sprintf(folder, "%s/baseq2", base);
                Sys_Mkdir(folder);
                Cvar_Get("basedir", base, CVAR_NOSET);
                FS_InitFilesystem();
            }
            write_file(folder, field[1], field[2]);
        }
        else script_fail("unknown step");
    }
    if (folder[0])
        remove_files(folder, base);
}
