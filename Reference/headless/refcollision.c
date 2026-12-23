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

/* ---- Seeded numbers ---- */

unsigned long long seed;

unsigned long long next_number(void)
{
    unsigned long long mixed = seed += 0x9E3779B97F4A7C15ull;

    mixed = (mixed ^ (mixed >> 30)) * 0xBF58476D1CE4E5B9ull;
    mixed = (mixed ^ (mixed >> 27)) * 0x94D049BB133111EBull;
    return mixed ^ (mixed >> 31);
}

int number_below(int limit) { return (int)(next_number() % (unsigned)limit); }

float number_between(float low, float high)
{
    float part = (float)(next_number() >> 40) / 16777216.0f;

    return low + (high - low) * part;
}

void vector_between(float low, float high, vec3_t result)
{
    int axis;

    for (axis = 0; axis < 3; axis++)
        result[axis] = number_between(low, high);
}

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

/* ---- The digest ---- */

int writes_each;
static CC_SHA256_CTX row, item;

void begin_digest(void)
{
    CC_SHA256_Init(&row);
    CC_SHA256_Init(&item);
}

void add_block(const void *bytes, int length)
{
    CC_SHA256_Update(&row, bytes, (CC_LONG)length);
    if (writes_each)
        CC_SHA256_Update(&item, bytes, (CC_LONG)length);
}

void add_integer(int value) { add_block(&value, 4); }
void add_float(float value) { add_block(&value, 4); }
void add_vector(vec3_t value) { add_block(value, 12); }

static void write_context(CC_SHA256_CTX *context)
{
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    int index;

    CC_SHA256_Final(digest, context);
    for (index = 0; index < CC_SHA256_DIGEST_LENGTH; index++)
        printf("%02x", digest[index]);
    printf("\n");
}

void write_digest(void) { write_context(&row); }

void end_item(const char *label, int index)
{
    if (!writes_each)
        return;
    printf("%s\t%d\t", label, index);
    write_context(&item);
    CC_SHA256_Init(&item);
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
