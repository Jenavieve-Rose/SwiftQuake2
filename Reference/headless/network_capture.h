/* SPDX-License-Identifier: GPL-2.0-or-later */
/* What the files of refnetwork share. */
#ifndef NETWORK_CAPTURE_H
#define NETWORK_CAPTURE_H

#include "seeded_digest.h"

/* Fields of the states, in the order in which the Swift tests add them too. */
void add_entity(entity_state_t *state);
void add_player(player_state_t *state);
void add_command(usercmd_t *command);

/* id's SV_WritePlayerstateToClient and CL_ParsePlayerstate need the server's and the client's own frames. */
void write_player(player_state_t *from, player_state_t *to, sizebuf_t *message);
void read_player(player_state_t *from, player_state_t *to);

/* id's client. */
void start_client(void);
int CL_ParseEntityBits(unsigned *bits);
void CL_ParseDelta(entity_state_t *from, entity_state_t *to, int number, int bits);

/* The verbs. */
void primitives_verb(void);
void deltas_verb(void);
void channel_verb(void);
void demos_verb(void);

#endif
