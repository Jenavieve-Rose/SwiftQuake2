/* SPDX-License-Identifier: GPL-2.0-or-later */
/* What the files of refcollision share: the seeded numbers, the digest and the places that a run begins at. */
#ifndef COLLISION_CAPTURE_H
#define COLLISION_CAPTURE_H

#include <CommonCrypto/CommonDigest.h>
#undef true
#undef false

#include "../qcommon/qcommon.h"

/* SplitMix64, as SeededGenerator of the Swift tests. Each call is a statement of its own, so the order is fixed. */
extern unsigned long long seed;
unsigned long long next_number(void);
int number_below(int limit);             /* 0 up to but not including limit */
float number_between(float low, float high);
void vector_between(float low, float high, vec3_t result);

/* The digest of a row. With SWIFTQUAKE2_EACH=1 every item is written as a row, to find the first that differs. */
extern int writes_each;
void begin_digest(void);
void add_integer(int value);
void add_float(float value);
void add_vector(vec3_t value);
void add_block(const void *bytes, int length);
extern int numareas; /* cmodel.c */
void end_item(const char *label, int index); /* the item's own digest, only when every item is written */
void write_digest(void);

/* A box to move, chosen from the sizes that the game uses and some that it doesn't. */
void random_box(vec3_t mins, vec3_t maxs);

/* Where a run can begin: what the map's text and brushes say, read from the file itself. */
typedef struct { vec3_t origin; float yaw; } spot_t;
void read_spots(char *map);
void random_spot(spot_t *spot);

/* The verbs. */
void maps_verb(void);
void traces_verb(void);
void areas_verb(void);
void movement_verb(void);
void edges_verb(void);

#endif
