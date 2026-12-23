/* SPDX-License-Identifier: GPL-2.0-or-later */
/* What the files of refcollision share: the boxes, and the places that a run begins at. */
#ifndef COLLISION_CAPTURE_H
#define COLLISION_CAPTURE_H

#include "seeded_digest.h"

extern int numareas; /* cmodel.c */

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
