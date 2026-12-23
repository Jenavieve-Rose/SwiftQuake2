/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * refworld: id's sv_world.c on retail maps, with entities that this program makes up.
 *
 *     refworld <data folder>
 *
 * Each step links or unlinks one of 255 entities (the map's own models as movers, boxes, triggers and things that
 * nothing touches) and asks for the entities in a box, the contents of a point and a trace. The steps come from
 * SplitMix64, which the Swift tests have too. SWIFTQUAKE2_EACH=1 in the environment writes a row for every step.
 */
#include "../server/server.h"
#include "seeded_digest.h"
#include "reference.h"
#include "retail.h"

#define ENTITIES 256
#define STEPS 500
#define ROWS 4

int reference_clock;
const char *reference_game_path;
unsigned long long *reference_game_calls;

static edict_t entities[ENTITIES];
static game_export_t game;
static vec3_t hub; /* the middle of the crowd */
static int hits, found, full;

static void count_console(char *text)
{
    full += strstr(text, "MAXCOUNT") != NULL;
}

static void load(const char *folder, char *name)
{
    unsigned checksum;
    int index;

    choose_game(folder);
    sv.models[1] = CM_LoadMap(name, false, &checksum);
    for (index = 1; index < CM_NumInlineModels(); index++)
        sv.models[index + 1] = CM_InlineModel(va("*%i", index));
}

/* ---- The entities ---- */

static void place_near_hub(float reach, vec3_t point)
{
    vector_between(-reach, reach, point);
    VectorAdd(point, hub, point);
}

static void make_mover(edict_t *entity)
{
    int model = 1 + number_below(CM_NumInlineModels() - 1), axis, turn;
    cmodel_t *shape = sv.models[model + 1];

    entity->solid = SOLID_BSP;
    entity->s.modelindex = model + 1;
    VectorCopy(shape->mins, entity->mins);
    VectorCopy(shape->maxs, entity->maxs);
    place_near_hub(300, entity->s.origin);
    for (axis = 0; axis < 3; axis++)
        entity->s.origin[axis] -= (shape->mins[axis] + shape->maxs[axis]) * 0.5f;
    VectorClear(entity->s.angles);
    turn = number_below(4);
    if (turn == 0)
        vector_between(-360, 360, entity->s.angles);
    else if (turn == 1)
        entity->s.angles[1] = (float)(90 * number_below(4));
}

static void make_box(edict_t *entity)
{
    static const solid_t kinds[8] = {SOLID_NOT, SOLID_TRIGGER, SOLID_TRIGGER, SOLID_BBOX, SOLID_BBOX, SOLID_BBOX,
                                     SOLID_BBOX, SOLID_BBOX};

    entity->solid = kinds[number_below(8)];
    entity->s.modelindex = 0;
    vector_between(-64, 0, entity->mins);
    vector_between(0, 64, entity->maxs);
    if (number_below(4) == 0) /* the top of a dead monster is below its origin */
        entity->maxs[2] = entity->mins[2] * 0.5f;
    if (number_below(16) == 0) { /* wide enough for more leafs than an entity can remember */
        vector_between(-900, -500, entity->mins);
        vector_between(500, 900, entity->maxs);
    }
    place_near_hub(400, entity->s.origin);
    vector_between(-360, 360, entity->s.angles);
}

static void change_entity(void)
{
    edict_t *entity = &entities[1 + number_below(ENTITIES - 1)];
    int owner, kind = number_below(10);

    if (kind == 0) {
        SV_UnlinkEdict(entity);
        return;
    }
    if (kind < 4)
        make_mover(entity);
    else
        make_box(entity);
    entity->svflags = number_below(8);
    owner = number_below(ENTITIES * 2);
    entity->owner = owner < ENTITIES ? &entities[owner] : NULL;
    entity->inuse = number_below(16) != 0;
    SV_LinkEdict(entity);
}

static void add_entity(edict_t *entity)
{
    int index;

    add_integer(entity->s.solid);
    add_vector(entity->s.old_origin);
    add_integer(entity->linkcount);
    add_integer(entity->num_clusters);
    for (index = 0; index < entity->num_clusters; index++)
        add_integer(entity->clusternums[index]);
    add_integer(entity->clusternums[0]);
    add_integer(entity->headnode);
    add_integer(entity->areanum);
    add_integer(entity->areanum2);
    add_vector(entity->size);
    add_vector(entity->absmin);
    add_vector(entity->absmax);
}

/* ---- The questions ---- */

static void ask_box(void)
{
    edict_t *list[ENTITIES];
    vec3_t middle, low, high;
    int type = number_below(2) ? AREA_SOLID : AREA_TRIGGERS, limit = number_below(8) ? ENTITIES : 3, count, index;

    place_near_hub(400, middle);
    vector_between(-300, 0, low);
    vector_between(0, 300, high);
    VectorAdd(middle, low, low);
    VectorAdd(middle, high, high);
    count = SV_AreaEdicts(low, high, list, limit, type);
    found += count;
    add_integer(count);
    for (index = 0; index < count; index++)
        add_integer(NUM_FOR_EDICT(list[index]));
}

static void ask_trace(void)
{
    static const int masks[6] = {MASK_SOLID, MASK_PLAYERSOLID, MASK_MONSTERSOLID, MASK_SHOT, MASK_WATER, MASK_ALL};
    vec3_t start, end, mins, maxs;
    trace_t trace;
    int passed, mask;

    place_near_hub(400, start);
    place_near_hub(400, end);
    if (number_below(8) == 0)
        VectorCopy(start, end);
    VectorClear(mins);
    VectorClear(maxs);
    if (number_below(2)) {
        vector_between(-32, 0, mins);
        vector_between(0, 32, maxs);
    }
    passed = number_below(ENTITIES * 2);
    mask = masks[number_below(6)];
    trace = SV_Trace(start, mins, maxs, end, passed < ENTITIES ? &entities[passed] : NULL, mask);
    hits += trace.ent != entities;
    add_integer(trace.allsolid);
    add_integer(trace.startsolid);
    add_float(trace.fraction);
    add_vector(trace.endpos);
    add_vector(trace.plane.normal);
    add_integer(trace.surface ? trace.surface->flags : 0);
    add_integer(trace.contents);
    add_integer(NUM_FOR_EDICT(trace.ent));
    add_integer(SV_PointContents(start));
}

/* ---- The rows ---- */

static void find_hub(void)
{
    int try, axis;

    for (try = 0; try < 64; try++) {
        for (axis = 0; axis < 3; axis++)
            hub[axis] = number_between(sv.models[1]->mins[axis], sv.models[1]->maxs[axis]);
        if (!CM_PointContents(hub, 0))
            return;
    }
}

static void map_rows(const char *folder, char *name, int first_seed)
{
    int row, step;

    load(folder, name);
    for (row = 0; row < ROWS; row++) {
        seed = (unsigned)(first_seed + row);
        memset(entities, 0, sizeof(entities));
        for (step = 0; step < ENTITIES; step++)
            entities[step].s.number = step;
        entities[0].inuse = true;
        entities[0].solid = SOLID_BSP;
        entities[0].s.modelindex = 1;
        SV_ClearWorld();
        SV_LinkEdict(&entities[0]);
        find_hub();
        hits = found = full = 0;
        begin_digest();
        for (step = 0; step < ENTITIES; step++)
            change_entity();
        for (step = 0; step < STEPS; step++) {
            change_entity();
            ask_box();
            ask_trace();
            end_item(name, step);
        }
        for (step = 0; step < ENTITIES; step++)
            add_entity(&entities[step]);
        printf("%s\t%i\t%i\t%i\t%i\t", name, row, found, full, hits);
        write_digest();
    }
}

int main(int argc, char **argv)
{
    if (argc != 2) {
        fprintf(stderr, "usage: refworld <data folder>\n");
        return 2;
    }
    writes_each = getenv("SWIFTQUAKE2_EACH") != NULL;
    reference_console = count_console;
    start_qcommon(argv[1]);
    game.edicts = entities;
    game.edict_size = sizeof(edict_t);
    game.num_edicts = game.max_edicts = ENTITIES;
    ge = &game;
    printf("# id's sv_world.c with 255 made-up entities, 500 steps in a row\n"
           "map\trow\tfound\tfull\thits\tdigest\n");
    map_rows("baseq2", "maps/base1.bsp", 0x6100);
    map_rows("baseq2", "maps/strike.bsp", 0x6110);
    map_rows("rogue", "maps/rhangar1.bsp", 0x6120);
    return 0;
}
