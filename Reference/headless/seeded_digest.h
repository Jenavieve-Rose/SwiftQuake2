/* SPDX-License-Identifier: GPL-2.0-or-later */
/* Seeded numbers and digests, for the capture programs whose rows stand for thousands of queries. */
#ifndef SEEDED_DIGEST_H
#define SEEDED_DIGEST_H

#include <CommonCrypto/CommonDigest.h>
#undef true
#undef false

/* id's headers can't be read twice, and the server's and the client's bring this one with them. */
#ifndef PROTOCOL_VERSION
#include "../qcommon/qcommon.h"
#endif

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
void end_item(const char *label, int index); /* the item's own digest, only when every item is written */
void write_digest(void);
void peek_digest(void); /* the digest of the row so far, which goes on */

#endif
