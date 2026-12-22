/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * refverbs: one id file at a time, run on inputs that a test can make again.
 *
 *     refverbs checksums    id's CRC (crc.c) and MD4 checksum (md4.c) of 65 blocks
 *
 * The blocks are the text "123456789", whose CRC is published, and 64 blocks of 0 to 1,023 bytes from
 * SplitMix64, the generator that Quake2TestSupport calls SeededGenerator.
 */
#include "../qcommon/qcommon.h"
#include "../qcommon/crc.h"
#include "reference.h"

int reference_clock;
const char *reference_game_path;
unsigned long long *reference_game_calls;

static unsigned long long state;

static unsigned long long next_number(void)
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

int main(int argc, char **argv)
{
    if (argc == 2 && !strcmp(argv[1], "checksums")) {
        checksums();
        return 0;
    }
    fprintf(stderr, "usage: refverbs checksums\n");
    return 2;
}
