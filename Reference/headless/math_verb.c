/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * The math of q_shared.c on 1,000 inputs for each function.
 *
 * The inputs aren't in the capture: a test makes them again from SplitMix64, with the function's number as the
 * seed. uniform() turns a number into a float. Results are written as the bits of each float.
 */
#include "../qcommon/qcommon.h"
#include "core_verbs.h"

static float uniform(float range)
{
    return (float)((double)(next_number() >> 11) * 0x1p-53 * 2 * range - range);
}

static void uniform_vector(vec3_t vector, float range)
{
    int axis;

    for (axis = 0; axis < 3; axis++)
        vector[axis] = uniform(range);
}

static void write_floats(const float *values, int count)
{
    int bits, index;

    for (index = 0; index < count; index++) {
        memcpy(&bits, &values[index], sizeof(bits));
        printf(index ? " %08x" : "%08x", bits);
    }
}

/* One plane in four is axial, and so takes id's fast path. */
static void uniform_plane(cplane_t *plane, int index)
{
    int axis;

    uniform_vector(plane->normal, 1);
    VectorNormalize(plane->normal);
    plane->type = 3;
    if (index % 4 == 0) {
        VectorClear(plane->normal);
        plane->type = index / 4 % 3;
        plane->normal[plane->type] = 1;
    }
    plane->signbits = 0;
    for (axis = 0; axis < 3; axis++)
        if (plane->normal[axis] < 0)
            plane->signbits |= 1 << axis;
    plane->dist = uniform(200);
}

#define ROWS(name, body) \
    seed_numbers(function++); \
    for (index = 0; index < 1000; index++) { \
        printf("%s\t%d\t", name, index); \
        body \
        printf("\n"); \
    }

void math_verb(void)
{
    extern vec3_t bytedirs[NUMVERTEXNORMALS];
    int function = 0, index, axis;
    vec3_t a, b, c;
    float result[9], number;
    cplane_t plane;

    printf("# id's q_shared.c math. The bits of each result; math_verb.c says how the inputs are made\n");
    printf("function\tindex\tresult\n");
    ROWS("angle vectors", {
        uniform_vector(a, 720);
        AngleVectors(a, result, result + 3, result + 6);
        write_floats(result, 9);
    })
    ROWS("normalize", {
        uniform_vector(a, 4096);
        if (index == 0)
            VectorClear(a);
        number = VectorNormalize(a);
        write_floats(a, 3);
        printf(" ");
        write_floats(&number, 1);
    })
    ROWS("perpendicular", {
        uniform_vector(a, 1);
        VectorNormalize(a);
        PerpendicularVector(b, a);
        write_floats(b, 3);
    })
    ROWS("rotate point", {
        uniform_vector(a, 1);
        VectorNormalize(a);
        uniform_vector(b, 512);
        RotatePointAroundVector(c, a, b, uniform(720));
        write_floats(c, 3);
    })
    ROWS("box side", {
        uniform_plane(&plane, index);
        uniform_vector(a, 128);
        uniform_vector(b, 64);
        for (axis = 0; axis < 3; axis++)
            b[axis] += a[axis] + 64;
        printf("%d", BoxOnPlaneSide(a, b, &plane));
    })
    ROWS("lerp angle", {
        uniform_vector(a, 360);
        number = LerpAngle(a[0], a[1], (a[2] + 360) / 720);
        write_floats(&number, 1);
    })
    ROWS("angle modulo", {
        number = anglemod(uniform(3600));
        write_floats(&number, 1);
    })
    for (index = 0; index < NUMVERTEXNORMALS; index++) {
        printf("byte direction\t%d\t", index);
        write_floats(bytedirs[index], 3);
        printf("\n");
    }
}
