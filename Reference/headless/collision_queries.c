/* SPDX-License-Identifier: GPL-2.0-or-later */
/* The verbs of refcollision that ask cmodel.c: visibility, traces, contents, leafs and areas. */
#include "collision_capture.h"
#include "retail.h"

static cmodel_t *load(const char *game, char *name, unsigned *checksum)
{
    choose_game(game);
    return CM_LoadMap(name, false, checksum);
}

/* ---- Every map ---- */

static const char *archive_game, *archive_label;

static void map_row(char *name)
{
    unsigned checksum;
    int cluster, bytes;

    load(archive_game, name, &checksum);
    bytes = (CM_NumClusters() + 7) >> 3;
    begin_digest();
    for (cluster = -1; cluster < CM_NumClusters(); cluster++) {
        add_block(CM_ClusterPVS(cluster), bytes);
        add_block(CM_ClusterPHS(cluster), bytes);
    }
    printf("%s\t%s\t%08x\t%d\t%d\t", archive_label, name, checksum, CM_NumClusters(), CM_NumInlineModels());
    write_digest();
}

void maps_verb(void)
{
    int archive;

    printf("# id's CM_LoadMap, CM_ClusterPVS and CM_ClusterPHS on the retail maps, for each cluster from -1 up\n");
    printf("archive\tmap\tchecksum\tclusters\tmodels\tsha256\n");
    for (archive = 0; archive < ARCHIVES; archive++) {
        archive_game = archives[archive].game;
        archive_label = CopyString(va("%s/%s", archive_game, archives[archive].archive));
        each_file(archive, ".bsp", map_row);
    }
}

/* ---- Traces ---- */

static cmodel_t *world;

static int random_mask(void)
{
    static const int masks[6] = {MASK_SOLID, MASK_PLAYERSOLID, MASK_MONSTERSOLID, MASK_SHOT, MASK_WATER, MASK_ALL};

    return masks[number_below(6)];
}

/* A point in the map, which is empty unless sixteen tries find only rock. */
static void random_point(vec3_t point)
{
    int try, axis;

    for (try = 0; try < 16; try++) {
        for (axis = 0; axis < 3; axis++)
            point[axis] = number_between(world->mins[axis], world->maxs[axis]);
        if (!CM_PointContents(point, 0))
            return;
    }
}

static void add_trace(trace_t *trace)
{
    add_integer(trace->allsolid);
    add_integer(trace->startsolid);
    add_float(trace->fraction);
    add_vector(trace->endpos);
    add_vector(trace->plane.normal);
    add_block(trace->surface->name, (int)strlen(trace->surface->name));
    add_integer(trace->surface->flags);
    add_integer(trace->surface->value);
    add_integer(trace->contents);
}

static int hits, starts;

static void count_trace(trace_t *trace)
{
    hits += trace->fraction < 1;
    starts += trace->startsolid;
    add_trace(trace);
}

/* One box swept through the world: not at all, along an axis, a little way or a long way. */
static void box_query(void)
{
    vec3_t start, end, mins, maxs;
    trace_t trace;
    int way, axis;

    random_point(start);
    random_box(mins, maxs);
    VectorCopy(start, end);
    way = number_below(8);
    if (way == 1) {
        axis = number_below(3);
        end[axis] = start[axis] + number_between(-1024, 1024);
    } else if (way > 1) {
        vector_between(way < 4 ? -64 : -2048, way < 4 ? 64 : 2048, end);
        VectorAdd(start, end, end);
    }
    trace = CM_BoxTrace(start, end, mins, maxs, 0, random_mask());
    count_trace(&trace);
}

/* One box swept past a door, a lift or a monster's box that has been moved and turned. */
static void model_query(void)
{
    vec3_t start, end, mins, maxs, origin, angles, center;
    vec3_t box_mins, box_maxs;
    int turn, axis, headnode, reach;
    trace_t trace;

    if (number_below(4) == 0) {
        vector_between(-64, 0, box_mins);
        vector_between(0, 64, box_maxs);
        VectorClear(center);
        headnode = CM_HeadnodeForBox(box_mins, box_maxs);
    } else {
        cmodel_t *model = CM_InlineModel(va("*%d", 1 + number_below(CM_NumInlineModels() - 1)));

        for (axis = 0; axis < 3; axis++)
            center[axis] = (model->mins[axis] + model->maxs[axis]) * 0.5f;
        headnode = model->headnode;
    }
    vector_between(-64, 64, origin);
    VectorClear(angles);
    turn = number_below(4);
    if (turn == 1) {
        axis = number_below(3);
        angles[axis] = 90 * number_below(4);
    } else if (turn == 2) {
        axis = number_below(3);
        angles[axis] = number_between(-360, 360);
    } else if (turn == 3) {
        vector_between(-360, 360, angles);
    }
    vector_between(-160, 160, start);
    reach = number_below(4) ? 24 : 160; /* mostly at the middle of it */
    vector_between(-reach, reach, end);
    for (axis = 0; axis < 3; axis++) {
        start[axis] = center[axis] + origin[axis] + start[axis];
        end[axis] = center[axis] + origin[axis] + end[axis];
    }
    if (number_below(8) == 0)
        VectorCopy(start, end);
    random_box(mins, maxs);
    trace = CM_TransformedBoxTrace(start, end, mins, maxs, headnode, random_mask(), origin, angles);
    count_trace(&trace);
    add_integer(CM_TransformedPointContents(start, headnode, origin, angles));
}

/* The leafs that a box touches, the node that parts them, and whether that node can be seen and heard. */
static void leaf_query(void)
{
    vec3_t point, mins, maxs;
    int leafs[128], leaf, topnode, count, cluster;

    random_point(point);
    random_box(mins, maxs);
    VectorAdd(point, mins, mins);
    VectorAdd(point, maxs, maxs);
    leaf = CM_PointLeafnum(point);
    add_integer(leaf);
    add_integer(CM_PointContents(point, 0));
    add_integer(CM_LeafArea(leaf));
    count = CM_BoxLeafnums(mins, maxs, leafs, number_below(2) ? 128 : 4, &topnode);
    add_block(leafs, count * 4);
    add_integer(topnode);
    random_point(point);
    cluster = CM_LeafCluster(CM_PointLeafnum(point));
    /* The server asks only about a box in many leafs. Without a node, id's code would look at leaf 0. */
    leaf = topnode >= 0 && CM_HeadnodeVisible(topnode, CM_ClusterPVS(cluster));
    add_integer(leaf);
    hits += leaf;
    starts += count > 1;
    add_integer(topnode >= 0 && CM_HeadnodeVisible(topnode, CM_ClusterPHS(cluster)));
}

static void query_rows(const char *map, const char *kind, int rows, int count, void (*query)(void))
{
    int row, index;

    for (row = 0; row < rows; row++) {
        hits = starts = 0;
        begin_digest();
        for (index = 0; index < count; index++) {
            query();
            end_item(kind, row * count + index);
        }
        printf("%s\t%s\t%d\t%d\t%d\t", map, kind, row * count, hits, starts);
        write_digest();
    }
}

void traces_verb(void)
{
    static const struct { const char *game, *map; } maps[3] = {
        {"baseq2", "maps/base1.bsp"}, {"baseq2", "maps/strike.bsp"}, {"rogue", "maps/rhangar1.bsp"},
    };
    int index;

    printf("# id's CM_BoxTrace (box), CM_TransformedBoxTrace (model), CM_BoxLeafnums and CM_HeadnodeVisible (leafs).\n"
           "# hits and starts count the traces that hit something and that began in something solid; for leafs, the\n"
           "# boxes that can be seen and those that touch more than one leaf\n");
    printf("map\tkind\tfirst\thits\tstarts\tsha256\n");
    for (index = 0; index < 3; index++) {
        unsigned checksum;

        world = load(maps[index].game, (char *)maps[index].map, &checksum);
        seed = 0x4200 + index;
        query_rows(maps[index].map, "box", 10, 1000, box_query);
        query_rows(maps[index].map, "model", 4, 250, model_query);
        query_rows(maps[index].map, "leafs", 4, 250, leaf_query);
    }
}

/* ---- Areas ---- */

static void add_areas(void)
{
    byte bits[MAX_MAP_AREAS / 8];
    int area, other;

    for (area = 0; area < numareas; area++) {
        add_block(bits, CM_WriteAreaBits(bits, area));
        for (other = 0; other < numareas; other++)
            add_integer(CM_AreasConnected(area, other));
    }
}

static void add_saved_state(void)
{
    static byte state[MAX_MAP_AREAPORTALS * 4];
    FILE *file = tmpfile();

    CM_WritePortalState(file);
    rewind(file);
    fread(state, sizeof(state), 1, file);
    add_block(state, sizeof(state));
    rewind(file);
    CM_SetAreaPortalState(1, false);
    CM_ReadPortalState(file);
    fclose(file);
    add_areas();
}

void areas_verb(void)
{
    static const struct { const char *game, *map; int portals; } maps[2] = {
        {"baseq2", "maps/bunk1.bsp", 24}, {"xatrix", "maps/xship.bsp", 13},
    };
    int index, row, step;

    printf("# id's area portals: which areas are connected after each of 50 changes, then the state as it is saved\n");
    printf("map\tfirst\tsha256\n");
    for (index = 0; index < 2; index++) {
        unsigned checksum;

        load(maps[index].game, (char *)maps[index].map, &checksum);
        seed = 0x4400 + index;
        for (row = 0; row < 10; row++) {
            begin_digest();
            for (step = 0; step < 50; step++) {
                int portal = number_below(maps[index].portals);

                CM_SetAreaPortalState(portal, number_below(3) != 0);
                add_areas();
                end_item(maps[index].map, row * 50 + step);
            }
            add_saved_state();
            printf("%s\t%d\t", maps[index].map, row * 50);
            write_digest();
        }
    }
}
