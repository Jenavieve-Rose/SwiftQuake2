/* SPDX-License-Identifier: GPL-2.0-or-later */
/* Seeded numbers and digests, for the capture programs whose rows stand for thousands of queries. */
#include "seeded_digest.h"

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

void peek_digest(void)
{
    CC_SHA256_CTX copy = row;

    write_context(&copy);
}

void end_item(const char *label, int index)
{
    if (!writes_each)
        return;
    printf("%s\t%d\t", label, index);
    write_context(&item);
    CC_SHA256_Init(&item);
}
