/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * The places at which the movement captures put the player: where the map's text puts players, items and monsters,
 * and beside, in or on top of the brushes that move a player in their own way.
 *
 * They are read from the file itself, since cmodel.c keeps its records to itself.
 */
#include "collision_capture.h"

typedef struct { vec3_t mins, maxs; int contents; } box_t;

static spot_t placed[4096];
static box_t special[4096];
static int placed_count, special_count;

/* Every object with an origin, in the order of the text. */
static void read_objects(char *text)
{
    vec3_t origin;
    float yaw = 0;
    int has_origin = false;
    char key[MAX_TOKEN_CHARS], *token;

    placed_count = 0;
    while (token = COM_Parse(&text), text) {
        if (token[0] == '{') {
            has_origin = false;
            yaw = 0;
        } else if (token[0] == '}') {
            if (has_origin && placed_count < 4096) {
                VectorCopy(origin, placed[placed_count].origin);
                placed[placed_count++].yaw = yaw;
            }
        } else {
            strcpy(key, token);
            token = COM_Parse(&text);
            if (!strcmp(key, "origin"))
                has_origin = sscanf(token, "%f %f %f", &origin[0], &origin[1], &origin[2]) == 3;
            else if (!strcmp(key, "angle"))
                yaw = atof(token);
        }
    }
}

void read_spots(char *map)
{
    byte *file;
    dheader_t *header;
    dbrush_t *brush;
    dbrushside_t *sides;
    dplane_t *planes;
    int index, side, axis, count;

    FS_LoadFile(map, (void **)&file);
    header = (dheader_t *)file;
    read_objects((char *)file + header->lumps[LUMP_ENTITIES].fileofs);
    brush = (dbrush_t *)(file + header->lumps[LUMP_BRUSHES].fileofs);
    sides = (dbrushside_t *)(file + header->lumps[LUMP_BRUSHSIDES].fileofs);
    planes = (dplane_t *)(file + header->lumps[LUMP_PLANES].fileofs);
    count = header->lumps[LUMP_BRUSHES].filelen / (int)sizeof(*brush);
    special_count = 0;
    for (index = 0; index < count; index++, brush++) {
        box_t *box = &special[special_count];

        if (!(brush->contents & (CONTENTS_LADDER | MASK_WATER | MASK_CURRENT)) || special_count == 4096)
            continue;
        memset(box, 0, sizeof(*box));
        for (side = 0; side < brush->numsides; side++) {
            dplane_t *plane = &planes[sides[brush->firstside + side].planenum];

            for (axis = 0; axis < 3; axis++) {
                if (plane->normal[axis] == 1)
                    box->maxs[axis] = plane->dist;
                if (plane->normal[axis] == -1)
                    box->mins[axis] = -plane->dist;
            }
        }
        box->contents = brush->contents;
        special_count++;
    }
    FS_FreeFile(file);
}

void random_spot(spot_t *spot)
{
    box_t *box;
    int axis, sign;

    if (!special_count || number_below(3) == 0) {
        *spot = placed[number_below(placed_count)];
        return;
    }
    box = &special[number_below(special_count)];
    for (axis = 0; axis < 3; axis++)
        spot->origin[axis] = (box->mins[axis] + box->maxs[axis]) * 0.5f;
    spot->yaw = 0;
    if (box->contents & CONTENTS_LADDER) {
        /* Beside it, and turned to it. */
        axis = number_below(2);
        sign = number_below(2) * 2 - 1;
        spot->origin[axis] = (sign > 0 ? box->maxs[axis] : box->mins[axis]) + sign * 17;
        spot->yaw = axis ? (sign > 0 ? 270 : 90) : (sign > 0 ? 180 : 0);
    } else if (!(box->contents & MASK_WATER) || number_below(3) == 0) {
        spot->origin[2] = box->maxs[2] + 24.25f; /* on top */
    }
}
