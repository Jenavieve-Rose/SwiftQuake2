/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * Put in front of the files of id's client that take messages apart (build.py): each value that they read also goes
 * into the digest. cl_ents.c isn't among them: what it makes of a frame is added as a whole.
 */
#ifndef TRACED_READS_H
#define TRACED_READS_H

#define MSG_ReadByte traced_read_byte
#define MSG_ReadShort traced_read_short
#define MSG_ReadLong traced_read_long
#define MSG_ReadString traced_read_string
#define MSG_ReadPos traced_read_position
#define MSG_ReadDir traced_read_direction

#endif
