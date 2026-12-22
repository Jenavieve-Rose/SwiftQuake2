/* SPDX-License-Identifier: GPL-2.0-or-later */
#include "../qcommon/qcommon.h"
#include "reference.h"
#include "script.h"

char *field[SCRIPT_FIELDS];
int field_count;

static FILE *script;
static int step;
static char line[65536];
static char printed[65536];

static void write_row(const char *kind, const char *text)
{
    const byte *c;

    printf("%d\t%s\t", step, kind);
    for (c = (const byte *)text; *c; c++) {
        if (*c == '\n')
            printf("\\n");
        else if (*c == '\t')
            printf("\\t");
        else if (*c == '\\')
            printf("\\\\");
        else if (*c < 32 || *c > 126)
            printf("\\x%02x", *c);
        else
            putchar(*c);
    }
    putchar('\n');
}

static void flush_printed(void)
{
    if (printed[0])
        write_row("print", printed);
    printed[0] = 0;
}

static void gather(char *text)
{
    if (strlen(printed) + strlen(text) >= sizeof(printed))
        script_fail("too much was printed");
    strcat(printed, text);
}

void script_fail(const char *reason)
{
    fprintf(stderr, "step %d: %s\n", step, reason);
    exit(1);
}

void script_open(const char *path, const char *comment)
{
    script = fopen(path, "r");
    if (!script)
        script_fail("the script can't be opened");
    reference_console = gather;
    printf("# %s\nstep\tkind\ttext\n", comment);
}

static void unescape(char *text)
{
    char *out = text;

    while (*text) {
        if (*text != '\\') {
            *out++ = *text++;
            continue;
        }
        text++;
        if (*text == 'x') {
            unsigned value;
            if (sscanf(text + 1, "%2x", &value) != 1)
                script_fail("bad escape");
            *out++ = (char)value;
            text += 3;
        } else {
            *out++ = *text == 'n' ? '\n' : *text == 't' ? '\t' : *text;
            text++;
        }
    }
    *out = 0;
}

int script_next(void)
{
    char *next;
    int index;

    flush_printed();
    do {
        step++;
        if (!fgets(line, sizeof(line), script))
            return 0;
        line[strcspn(line, "\n")] = 0;
    } while (!line[0] || line[0] == '#');

    field_count = 0;
    next = line;
    while (next) {
        if (field_count == SCRIPT_FIELDS)
            script_fail("too many arguments");
        field[field_count++] = strsep(&next, "\t");
    }
    for (index = 0; index < field_count; index++)
        unescape(field[index]);
    for (; index < SCRIPT_FIELDS; index++)
        field[index] = "";
    return 1;
}

void trace(const char *kind, const char *text)
{
    flush_printed();
    write_row(kind, text);
}

void trace_number(const char *kind, int number)
{
    char text[16];

    sprintf(text, "%d", number);
    trace(kind, text);
}
