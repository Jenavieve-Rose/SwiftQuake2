/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * refnetwork: id's messages, delta coding and net channel.
 *
 *     refnetwork primitives            the bytes of single values, and what every byte and short is read as
 *     refnetwork deltas                10,000 seeded changes each of an entity, a player and a command
 *     refnetwork channel               three clients and their server on a line that loses, repeats and reorders
 *     refnetwork demos <data folder>   every message of the eight retail demos
 *
 * The values come from SplitMix64, which the Swift tests have too. A row of deltas, channel and demos holds counts
 * and the SHA-256 of what id's code gave. SWIFTQUAKE2_EACH=1 in the environment writes a row for every item.
 */
#include "network_capture.h"
#include "reference.h"
#include "retail.h"

int reference_clock;
const char *reference_game_path;
unsigned long long *reference_game_calls;

int main(int argc, char **argv)
{
    char folder[] = "/";

    if (argc < 2 || argc != (strcmp(argv[1], "demos") ? 2 : 3)) {
        fprintf(stderr, "refnetwork: unknown verb, or an argument is missing\n");
        return 2;
    }
    writes_each = getenv("SWIFTQUAKE2_EACH") != NULL;
    start_qcommon(argc == 3 ? argv[2] : folder);
    if (!strcmp(argv[1], "primitives"))
        primitives_verb();
    else if (!strcmp(argv[1], "deltas"))
        deltas_verb();
    else if (!strcmp(argv[1], "channel"))
        channel_verb();
    else if (!strcmp(argv[1], "demos"))
        demos_verb();
    else
        return 2;
    return 0;
}
