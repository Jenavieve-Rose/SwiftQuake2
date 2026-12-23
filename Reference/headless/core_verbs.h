/* SPDX-License-Identifier: GPL-2.0-or-later */
/* The verbs that core_verbs.c, math_verb.c and files_verb.c add to refverbs. */
#ifndef CORE_VERBS_H
#define CORE_VERBS_H

/* Starts as much of qcommon as commands and console variables need, with no file system. */
void start_core(void);

void text_verb(const char *path);
void commands_verb(const char *path);
void math_verb(void);
void files_verb(const char *path);
void mount_verb(const char *folder);

/* SplitMix64, the generator that Quake2TestSupport calls SeededGenerator. */
void seed_numbers(unsigned long long seed);
unsigned long long next_number(void);

#endif
