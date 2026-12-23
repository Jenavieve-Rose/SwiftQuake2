/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * refcollision: id's cmodel.c and pmove.c on the retail maps.
 *
 *     refcollision maps <data folder>        checksum, clusters and visibility rows of every map
 *     refcollision traces <data folder>      seeded traces, contents and leafs in three maps
 *     refcollision areas <data folder>       area portals of two maps, opened and closed
 *     refcollision movement <data folder>    100,000 seeded commands through Pmove, in ten maps
 *     refcollision edges <data folder>       single commands from bad places, with extreme numbers
 *
 * The queries come from SplitMix64, which the Swift tests have too, so a row holds only counts and the SHA-256 of
 * what id's code gave. SWIFTQUAKE2_EACH=1 in the environment writes a row for every query.
 */
#include "collision_capture.h"
#include "reference.h"
#include "retail.h"

int reference_clock;
const char *reference_game_path;
unsigned long long *reference_game_calls;

/* ---- Seeded boxes ---- */

void random_box(vec3_t mins, vec3_t maxs)
{
    static const float sizes[6][6] = {
        {0, 0, 0, 0, 0, 0}, {0, 0, 0, 0, 0, 0}, {-16, -16, -24, 16, 16, 32}, {-16, -16, -24, 16, 16, 4},
        {-32, -32, -24, 32, 32, 32}, {0, 0, 0, 16, 16, 16},
    };
    int size = number_below(7), axis;

    if (size == 6) {
        vector_between(-64, 0, mins);
        vector_between(0, 64, maxs);
        return;
    }
    for (axis = 0; axis < 3; axis++) {
        mins[axis] = sizes[size][axis];
        maxs[axis] = sizes[size][axis + 3];
    }
}

/* ---- The start ---- */

int main(int argc, char **argv)
{
    static const struct { const char *name; void (*run)(void); } verbs[] = {
        {"maps", maps_verb}, {"traces", traces_verb}, {"areas", areas_verb}, {"movement", movement_verb},
        {"edges", edges_verb},
    };
    int index;

    for (index = 0; argc == 3 && index < (int)(sizeof(verbs) / sizeof(verbs[0])); index++)
        if (!strcmp(argv[1], verbs[index].name)) {
            writes_each = getenv("SWIFTQUAKE2_EACH") != NULL;
            start_qcommon(argv[2]);
            verbs[index].run();
            return 0;
        }
    fprintf(stderr, "refcollision: unknown verb, or an argument is missing\n");
    return 2;
}
