/* SPDX-License-Identifier: GPL-2.0-or-later */
/* refnetwork primitives: id's MSG_, SZ_ and COM_BlockSequenceCRCByte. */
#include "network_capture.h"

static byte space[MAX_MSGLEN];
static sizebuf_t message;

static void begin(void) { SZ_Init(&message, space, sizeof(space)); }

static void write_row(const char *kind, const char *value)
{
    int index;

    printf("%s\t%s\t", kind, value);
    for (index = 0; index < message.cursize; index++)
        printf("%02x", space[index]);
    printf("\n");
}

static char *bits_of(float value) { return va("%08x", *(unsigned *)&value); }

static void integers(void)
{
    static const int values[] = {0, 1, -1, 127, 128, -128, -129, 255, 256, 32767, 32768, -32768, -32769, 65535, 65536,
                                 0x7fffffff, (int)0x80000000};
    int index;

    for (index = 0; index < (int)(sizeof(values) / sizeof(values[0])); index++) {
        begin();
        MSG_WriteChar(&message, values[index]);
        MSG_WriteByte(&message, values[index]);
        MSG_WriteShort(&message, values[index]);
        MSG_WriteLong(&message, values[index]);
        write_row("integers", va("%i", values[index]));
    }
}

/* Coordinates and angles, at and beside the steps in which they are sent, and as far as their range goes. */
static void numbers(void)
{
    static const float values[] = {0, -0.0f, 0.0625f, 0.124f, 0.125f, 0.126f, 0.25f, -0.0625f, -0.124f, -0.125f, -0.126f,
                                   1, -1, 1.40625f, 1.4f, 89.99f, 90, 179.99f, 180, 180.01f, 270, 359.9f, 360, 361, 720,
                                   -45, -90, -180, -359.9f, -360, -720, 4095.875f, 4095.9f, 4096, -4096, -4096.125f,
                                   5000, 100000, -100000};
    int index;

    for (index = 0; index < (int)(sizeof(values) / sizeof(values[0])); index++) {
        begin();
        MSG_WriteFloat(&message, values[index]);
        MSG_WriteCoord(&message, values[index]);
        MSG_WriteAngle(&message, values[index]);
        MSG_WriteAngle16(&message, values[index]);
        write_row("numbers", bits_of(values[index]));
    }
}

static void directions(void)
{
    static vec3_t values[] = {{0, 0, 0}, {0, 0, 1}, {0, 0, -1}, {1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0},
                              {1, 1, 1}, {-3, 2, 0.5f}, {0, 0, 1e-20f}, {1e20f, 0, 0}};
    char value[64];
    int index;

    begin();
    MSG_WriteDir(&message, NULL);
    write_row("directions", "none");
    for (index = 0; index < (int)(sizeof(values) / sizeof(values[0])); index++) {
        begin();
        MSG_WriteDir(&message, values[index]);
        sprintf(value, "%08x %08x %08x", ((unsigned *)values[index])[0], ((unsigned *)values[index])[1],
                ((unsigned *)values[index])[2]);
        write_row("directions", value);
    }
}

/* Texts written and read again, with what follows them. */
static void texts(void)
{
    static char *values[] = {"", "base1", "two\nlines", "\xff" "after", "caf\xe9 \x80\xfe", "a\xff"};
    int index;

    for (index = 0; index < (int)(sizeof(values) / sizeof(values[0])); index++) {
        char *text, line[64];

        begin();
        MSG_WriteString(&message, values[index]);
        MSG_WriteByte(&message, 77);
        write_row("texts", va("%i", index));
        MSG_BeginReading(&message);
        text = MSG_ReadString(&message);
        printf("texts read\t%i\t%i %i\n", index, !strcmp(text, values[index]), MSG_ReadByte(&message));
        MSG_BeginReading(&message);
        strcpy(line, MSG_ReadStringLine(&message));
        printf("lines read\t%i\t%i %i\n", index, (int)strlen(line), message.readcount);
    }
}

/* What every byte and every short is read as. */
static void readings(void)
{
    int value;

    begin_digest();
    for (value = 0; value < 256; value++) {
        begin();
        MSG_WriteByte(&message, value);
        MSG_BeginReading(&message);
        add_integer(MSG_ReadChar(&message));
        MSG_BeginReading(&message);
        add_float(MSG_ReadAngle(&message));
        if (value < NUMVERTEXNORMALS) {
            vec3_t direction;

            MSG_BeginReading(&message);
            MSG_ReadDir(&message, direction);
            add_vector(direction);
        }
    }
    printf("bytes read\t256\t");
    write_digest();
    begin_digest();
    for (value = 0; value < 65536; value++) {
        begin();
        MSG_WriteShort(&message, value);
        MSG_BeginReading(&message);
        add_integer(MSG_ReadShort(&message));
        MSG_BeginReading(&message);
        add_float(MSG_ReadCoord(&message));
        MSG_BeginReading(&message);
        add_float(MSG_ReadAngle16(&message));
    }
    printf("shorts read\t65536\t");
    write_digest();
}

/* 10,000 seeded values of each kind. */
static void seeded_values(void)
{
    int index;

    seed = 0x5100;
    begin_digest();
    for (index = 0; index < 10000; index++) {
        vec3_t place, direction;

        vector_between(-4096, 4096, place);
        vector_between(-1, 1, direction);
        begin();
        MSG_WritePos(&message, place);
        MSG_WriteCoord(&message, number_between(-20000, 20000));
        MSG_WriteAngle(&message, number_between(-720, 720));
        MSG_WriteAngle16(&message, number_between(-720, 720));
        MSG_WriteDir(&message, direction);
        MSG_WriteLong(&message, (int)next_number());
        MSG_WriteFloat(&message, number_between(-1, 1));
        add_block(space, message.cursize);
    }
    printf("seeded values\t%i\t", index);
    write_digest();
}

/* A message that has room for 32 bytes and starts over when something doesn't fit. */
static void overflow(void)
{
    static const byte zeros[32];
    int index;

    seed = 0x5101;
    begin();
    message.maxsize = 32;
    message.allowoverflow = true;
    begin_digest();
    for (index = 0; index < 1000; index++) {
        SZ_Write(&message, (void *)zeros, number_below(33));
        add_integer(message.cursize);
        add_integer(message.overflowed);
        if (number_below(10) == 0)
            SZ_Clear(&message);
    }
    printf("overflow\t%i\t", index);
    write_digest();
}

/* The byte that guards a player's commands. */
static void checksums(void)
{
    byte data[80];
    int index, at;

    seed = 0x5102;
    begin_digest();
    for (index = 0; index < 10000; index++) {
        int length = number_below(80);
        int sequence = number_below(3) ? number_below(5000) : (int)(next_number() >> 33);

        for (at = 0; at < length; at++)
            data[at] = (byte)next_number();
        add_integer(COM_BlockSequenceCRCByte(data, length, sequence));
    }
    printf("checksums\t%i\t", index);
    write_digest();
}

void primitives_verb(void)
{
    printf("# id's MSG_, SZ_ and COM_BlockSequenceCRCByte; numbers are given by their bits\nkind\tvalue\tresult\n");
    integers();
    numbers();
    directions();
    texts();
    readings();
    seeded_values();
    overflow();
    checksums();
}
