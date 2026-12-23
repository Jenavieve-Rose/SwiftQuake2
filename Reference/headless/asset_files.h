/* SPDX-License-Identifier: GPL-2.0-or-later */
/* What refassets.c, which goes through the archives, shares with asset_files.c, which runs id's loaders. */
#include <CommonCrypto/CommonDigest.h>
#undef true
#undef false

#include "../client/client.h"

/* The digest of the row that is being written, and the row's first column. */
extern CC_SHA256_CTX hash;
extern const char *row_label;

void add_bytes(const void *bytes, int length);
void add_text(const char *text);
void add_number(int number);
void write_digest_of(CC_SHA256_CTX state);
void write_digest(void);
void begin_file(const char *name);
void end_file(const char *name);

/* Each loads one file and adds what the loader gave. The last two write a row of their own. */
void pcx_file(char *name);
void wal_file(char *name);
void tga_file(char *name);
void model_file(char *name);
void sound_file(char *name);
void map_file(char *name);
void cinematic(char *name);
