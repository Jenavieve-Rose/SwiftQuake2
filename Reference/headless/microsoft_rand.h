/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * The random numbers of the retail game.
 *
 * id's code calls C's rand() and never seeds it. Retail was built with Microsoft's C library, whose sequence
 * differs from macOS's, and linked it into the program and into the game library separately. The reference
 * gives the server, the client and the game a stream each (design doc, Q-4): build.py compiles each side
 * with -Drand=<its stream>, and one file in each program defines the stream with this macro.
 */
#ifndef MICROSOFT_RAND_H
#define MICROSOFT_RAND_H

/* Defines a stream's function, and a count of its calls named <stream>_calls. */
#define DEFINE_RANDOM_STREAM(stream) \
    unsigned long long stream##_calls; \
    int stream(void) \
    { \
        static unsigned int state = 1; /* the seed a C program starts with when it never calls srand() */ \
        stream##_calls++; \
        state = state * 214013u + 2531011u; \
        return (int)((state >> 16) & 0x7fff); \
    }

#endif
