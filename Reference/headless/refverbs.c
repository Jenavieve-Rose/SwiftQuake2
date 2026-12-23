/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * refverbs: one id file at a time, run on inputs that a test can make again.
 *
 *     refverbs checksums           id's CRC (crc.c) and MD4 checksum (md4.c) of 65 blocks
 *     refverbs movement-checks     the byte that guards movement commands (common.c), for 256 blocks
 *     refverbs random              the first 10,000 numbers of a random stream
 *     refverbs math                the math of q_shared.c
 *     refverbs text <script>       the text parser, path helpers and info strings of q_shared.c
 *     refverbs commands <script>   cmd.c and cvar.c
 *     refverbs files <script>      files.c, on files that the script makes
 *     refverbs mount <data folder> files.c on the retail archives
 *
 * The blocks of checksums are the text "123456789", whose CRC is published, and 64 blocks of 0 to 1,023 bytes from
 * SplitMix64, the generator that Quake2TestSupport calls SeededGenerator.
 */
#include "../qcommon/qcommon.h"
#include "../qcommon/crc.h"
#include "core_verbs.h"
#include "reference.h"

int reference_clock;
const char *reference_game_path;
unsigned long long *reference_game_calls;

static unsigned long long state;

void seed_numbers(unsigned long long seed) { state = seed; }

unsigned long long next_number(void)
{
    unsigned long long mixed;

    state += 0x9e3779b97f4a7c15ull;
    mixed = state;
    mixed = (mixed ^ (mixed >> 30)) * 0xbf58476d1ce4e5b9ull;
    mixed = (mixed ^ (mixed >> 27)) * 0x94d049bb133111ebull;
    return mixed ^ (mixed >> 31);
}

static void write_checksums(const char *seed, byte *block, int length)
{
    printf("%s\t%d\t%04x\t%08x\n", seed, length, CRC_Block(block, length), Com_BlockChecksum(block, length));
}

static void checksums(void)
{
    static byte block[1024];
    int seed, length, index;

    printf("# id's crc.c and md4.c. A number in the first column is a SplitMix64 seed: its first number modulo\n");
    printf("# 1,024 is the length, and the low byte of each later number is the next byte.\n");
    printf("seed\tbytes\tcrc\tmd4 checksum\n");
    memcpy(block, "123456789", 9);
    write_checksums("text", block, 9);
    for (seed = 0; seed < 64; seed++) {
        char name[8];

        state = seed;
        length = (int)(next_number() % 1024);
        for (index = 0; index < length; index++)
            block[index] = (byte)next_number();
        sprintf(name, "%d", seed);
        write_checksums(name, block, length);
    }
}

static void movement_checks(void)
{
    static byte block[128];
    int seed, length, sequence, index;

    printf("# id's COM_BlockSequenceCRCByte. SplitMix64 from each seed: the length is its first number modulo\n");
    printf("# 81, the sequence number the second modulo 100,000, and the bytes follow\n");
    printf("seed\tbytes\tsequence\tcheck\n");
    for (seed = 0; seed < 256; seed++) {
        seed_numbers(seed);
        length = (int)(next_number() % 81);
        sequence = (int)(next_number() % 100000);
        for (index = 0; index < length; index++)
            block[index] = (byte)next_number();
        printf("%d\t%d\t%d\t%02x\n", seed, length, sequence, COM_BlockSequenceCRCByte(block, length, sequence));
    }
}

static void random_stream(void)
{
    unsigned long long hash = 0xcbf29ce484222325ull;
    int index, value;

    printf("# Microsoft's rand from its default seed. Each row has the FNV-1a hash of all values\n");
    printf("# so far. unit and signed are the bits of random() and of crandom(), a double, for the value\n");
    printf("calls\tvalue\thash\tunit\tsigned\n");
    for (index = 1; index <= 10000; index++) {
        value = reference_server_rand();
        hash = (hash ^ (value & 0xff)) * 0x100000001b3ull;
        hash = (hash ^ (value >> 8)) * 0x100000001b3ull;
        if (index <= 20 || index % 500 == 0)
        {
            float unit = value / ((float)0x7fff);       /* g_local.h: random() */
            double both = 2.0 * (unit - 0.5);           /* g_local.h: crandom() */
            unsigned unit_bits;
            unsigned long long both_bits;

            memcpy(&unit_bits, &unit, sizeof(unit));
            memcpy(&both_bits, &both, sizeof(both));
            printf("%d\t%d\t%016llx\t%08x\t%016llx\n", index, value, hash, unit_bits, both_bits);
        }
    }
}

int main(int argc, char **argv)
{
    const char *verb = argc > 1 ? argv[1] : "";

    if (argc == 2 && !strcmp(verb, "checksums"))
        checksums();
    else if (argc == 2 && !strcmp(verb, "movement-checks"))
        movement_checks();
    else if (argc == 2 && !strcmp(verb, "random"))
        random_stream();
    else if (argc == 2 && !strcmp(verb, "math"))
        math_verb();
    else if (argc == 3 && !strcmp(verb, "text"))
        text_verb(argv[2]);
    else if (argc == 3 && !strcmp(verb, "commands"))
        commands_verb(argv[2]);
    else if (argc == 3 && !strcmp(verb, "files"))
        files_verb(argv[2]);
    else if (argc == 3 && !strcmp(verb, "mount"))
        mount_verb(argv[2]);
    else {
        fprintf(stderr, "refverbs: unknown verb, or a script is missing\n");
        return 2;
    }
    return 0;
}
