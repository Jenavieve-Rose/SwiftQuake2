/* SPDX-License-Identifier: GPL-2.0-or-later */
/*
 * refnetwork channel: id's net_chan.c between three clients and a server, on a line that loses, repeats and
 * reorders packets. What reaches the server goes through id's SV_ReadPackets, which finds the client by its address
 * and qport and takes on a changed port. Its clients are zombies, whose messages it takes but doesn't carry out.
 */
#include "../server/server.h"
#include "network_capture.h"
#include "reference.h"

#define CLIENTS 3
#define BLOCKS 10
#define STEPS 2000
#define HELD 4

typedef struct { int length; byte data[MAX_MSGLEN]; } packet_t;

/* Clients 0 and 1 share an address, and clients 0 and 2 a qport. */
static const byte hosts[CLIENTS] = {1, 1, 2};
static const int qports[CLIENTS] = {1000, 2000, 1000};

static netchan_t channels[CLIENTS];
static int ports[CLIENTS];
static packet_t held[CLIENTS][2][HELD];
static int held_count[CLIENTS][2];
static packet_t sent, *arriving;
static netadr_t arriving_from;
static int was_sent;

static netadr_t address_of(int client)
{
    netadr_t address;

    memset(&address, 0, sizeof(address));
    address.type = NA_IP;
    address.ip[0] = 10;
    address.ip[3] = hosts[client];
    address.port = (unsigned short)ports[client];
    return address;
}

static void take_packet(int length, void *data, netadr_t to)
{
    sent.length = length;
    memcpy(sent.data, data, length);
    was_sent = true;
}

static qboolean next_packet(netadr_t *from, sizebuf_t *message)
{
    if (!arriving)
        return false;
    *from = arriving_from;
    memcpy(message->data, arriving->data, arriving->length);
    message->cursize = arriving->length;
    arriving = NULL;
    return true;
}

static void connect_client(int client)
{
    netadr_t server;

    memset(&server, 0, sizeof(server));
    server.type = NA_IP;
    Netchan_Setup(NS_CLIENT, &channels[client], server, qports[client]);
    Netchan_Setup(NS_SERVER, &svs.clients[client].netchan, address_of(client), qports[client]);
    svs.clients[client].state = cs_zombie;
    held_count[client][0] = held_count[client][1] = 0;
}

static void add_channel(netchan_t *channel)
{
    add_integer(channel->remote_address.port);
    add_integer(channel->dropped);
    add_integer(channel->last_received);
    add_integer(channel->last_sent);
    add_integer(channel->incoming_sequence);
    add_integer(channel->incoming_acknowledged);
    add_integer(channel->incoming_reliable_acknowledged);
    add_integer(channel->incoming_reliable_sequence);
    add_integer(channel->outgoing_sequence);
    add_integer(channel->reliable_sequence);
    add_integer(channel->last_reliable_sequence);
    add_integer(channel->message.cursize);
    add_integer(channel->reliable_length);
}

/* ---- What arrives ---- */

static int deliver(int client, int to_client, packet_t *packet)
{
    int index, accepted;

    if (to_client) {
        SZ_Init(&net_message, net_message_buffer, sizeof(net_message_buffer));
        memcpy(net_message_buffer, packet->data, packet->length);
        net_message.cursize = packet->length;
        accepted = Netchan_Process(&channels[client], &net_message);
        add_integer(accepted);
        add_channel(&channels[client]);
        return accepted;
    }
    if (number_below(30) == 0)
        ports[client] = 1024 + number_below(60000);
    accepted = svs.clients[client].netchan.incoming_sequence;
    arriving = packet;
    arriving_from = address_of(client);
    SV_ReadPackets();
    accepted = svs.clients[client].netchan.incoming_sequence != accepted;
    add_integer(accepted);
    for (index = 0; index < CLIENTS; index++)
        add_channel(&svs.clients[index].netchan);
    return accepted;
}

/* A packet is lost, comes twice, or waits for the next ones; then all that wait come, in either order. */
static int carry(int client, int to_client)
{
    packet_t *line = held[client][to_client];
    int *count = &held_count[client][to_client];
    int fate = number_below(10), index, accepted = 0, is_reversed;

    if (fate < 2)
        return 0;
    line[(*count)++] = sent;
    if (fate == 2 && *count < HELD)
        line[(*count)++] = sent;
    if (fate < 5 && *count < HELD)
        return 0;
    is_reversed = number_below(2);
    for (index = 0; index < *count; index++)
        accepted += deliver(client, to_client, &line[is_reversed ? *count - 1 - index : index]);
    *count = 0;
    return accepted;
}

/* ---- What is sent ---- */

static void random_bytes(byte *data, int length)
{
    while (length-- > 0)
        *data++ = (byte)next_number();
}

static void step(int *packets, int *accepted, int *failures)
{
    static byte data[MAX_MSGLEN];
    int client = number_below(CLIENTS), to_client = number_below(2), length, kind;
    netchan_t *channel = to_client ? &svs.clients[client].netchan : &channels[client];

    curtime += number_below(40);
    svs.realtime = curtime;
    if (number_below(3) == 0) {
        length = number_below(20) ? 1 + number_below(300) : 1 + number_below(1384);
        random_bytes(data, length);
        SZ_Write(&channel->message, data, length);
    }
    kind = number_below(8);
    length = kind < 2 ? 0 : kind == 2 ? 1200 + number_below(191) : number_below(300);
    random_bytes(data, length);
    Cvar_ForceSet("qport", va("%i", qports[client]));
    was_sent = false;
    add_integer(Netchan_CanReliable(channel));
    Netchan_Transmit(channel, length, data);
    add_channel(channel);
    add_integer(channel->fatal_error);
    if (channel->fatal_error) {
        ++*failures;
        connect_client(client);
        return;
    }
    add_integer(sent.length);
    add_block(sent.data, sent.length);
    ++*packets;
    *accepted += carry(client, to_client);
}

static void out_of_band(void)
{
    int index;

    Netchan_OutOfBandPrint(NS_CLIENT, address_of(0), "getchallenge\n");
    printf("out of band\t0\t%i\t0\t0\t", sent.length);
    for (index = 0; index < sent.length; index++)
        printf("%02x", sent.data[index]);
    printf("\n");
}

static void no_console(char *text) {}

void channel_verb(void)
{
    static client_t clients[CLIENTS];
    int block, index;

    reference_take_packet = take_packet;
    reference_next_packet = next_packet;
    reference_console = no_console;
    Netchan_Init();
    maxclients = Cvar_Get("maxclients", va("%i", CLIENTS), 0);
    svs.clients = clients;
    SZ_Init(&net_message, net_message_buffer, sizeof(net_message_buffer));
    printf("# id's net channel on a bad line, 2,000 steps in a row\n"
           "kind\tblock\tpackets\taccepted\tfailures\tdigest\n");
    out_of_band();
    for (block = 0; block < BLOCKS; block++) {
        int packets = 0, accepted = 0, failures = 0;

        seed = (unsigned)(0x5300 + block);
        curtime = 0;
        for (index = 0; index < CLIENTS; index++) {
            ports[index] = 27901 + index;
            connect_client(index);
        }
        begin_digest();
        for (index = 0; index < STEPS; index++) {
            step(&packets, &accepted, &failures);
            end_item(va("channel %i", block), index);
        }
        printf("channel\t%i\t%i\t%i\t%i\t", block, packets, accepted, failures);
        write_digest();
    }
}

/* ---- id's server writes a player's state ---- */

void SV_WritePlayerstateToClient(client_frame_t *from, client_frame_t *to, sizebuf_t *message);

void write_player(player_state_t *from, player_state_t *to, sizebuf_t *message)
{
    static client_frame_t old_frame, new_frame;

    if (from)
        old_frame.ps = *from;
    new_frame.ps = *to;
    SV_WritePlayerstateToClient(from ? &old_frame : NULL, &new_frame, message);
}
