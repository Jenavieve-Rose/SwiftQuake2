/* SPDX-License-Identifier: GPL-2.0-or-later */
/* The retail archives, for the capture programs that go through them. */
#ifndef RETAIL_H
#define RETAIL_H

#define ARCHIVES 5

/* The archives in the order in which every capture lists them, each with the folder it lies in. */
extern const struct retail_archive { const char *game, *archive; } archives[ARCHIVES];

/* Starts as much of id's qcommon as the loaders use, with the data folder as the current one. */
void start_qcommon(char *folder);

/* Calls a function with each file of an archive that has an extension, in the archive's order. */
void each_file(int archive, const char *extension, void (*visit)(char *name));

/* Puts a game on top of the base game, whose files it then hides. */
void choose_game(const char *game);

#endif
