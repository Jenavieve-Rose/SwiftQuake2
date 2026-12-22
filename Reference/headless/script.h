/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * Scripts of steps that the reference and the port both run, and the trace that each must give.
 *
 * A script is text. Each line is one step: a word, then its arguments, with tabs between them. Empty lines and
 * lines that start with # are left out. In an argument \n, \t and \\ stand for themselves and \xHH for a byte.
 *
 * A trace is a table with a row for each thing that happened: the step's line number, a kind and a text, with
 * the same escapes. What id's code prints during a step is gathered into rows of the kind "print".
 */
#ifndef SCRIPT_H
#define SCRIPT_H

#define SCRIPT_FIELDS 16

/* The fields of the current step. field[0] is its word; those past field_count are empty. */
extern char *field[SCRIPT_FIELDS];
extern int field_count;

/* Opens a script and starts the trace. The comment says what the trace is of. */
void script_open(const char *path, const char *comment);

/* Reads the next step; returns 0 at the end of the script. */
int script_next(void);

/* Writes one row for the current step, after a row for anything printed before it. */
void trace(const char *kind, const char *text);
void trace_number(const char *kind, int number);

/* Stops with a message about the current step. */
void script_fail(const char *reason);

#endif
