# Audit: Phase 5, network messages

23 December 2026, on an Apple Silicon Mac with macOS 27.3, Xcode 27.3 and Swift 6.4.3.

## Gate

| Check | Result |
| --- | --- |
| `Scripts/verify.sh` | Passed: Debug and Release from nothing, the phase's tests optimised and again under the Thread Sanitizer, and the app's own |
| `Scripts/parity.sh --phase 5`, twice | Passed: four captures, each the same in three runs (two normal, one under the sanitizers) and the same both times |
| `Scripts/parity.sh`, every phase | Passed: all 28 captures. It was run in full because this phase patches id's `common.c`, `sv_ents.c` and `cl_ents.c`, and changes the reference's stand-in for the network |
| Every retail demo decodes to the reference's values | Yes: all eight, value by value, with every frame's player and entities |
| The protocol 34 demos encode again unchanged | Yes, and so do the five of protocols 26 and 32 |

The phase has 50 tests. The collision tests of Phase 4 ran again in the same gate, because their seeded numbers and sums moved to the shared test support.

The tests were tried on copies of the code with one deliberate mistake each. Of 16, 13 were caught. Two showed gaps: a frame with 33 bytes of areas, whose test was refused for another reason, and the silencer's bit of a player's shot. Tests now catch both. The last one changes nothing that can be seen: a piece of a file of -2 bytes is refused one step later instead.

The tests run 1,249 of the 1,250 lines of the module. The last one stands for a monster's weapon without flashes, and there is none.

## Tests

| Id | Result |
| --- | --- |
| T5.1 | `PrimitiveTests`: every byte and short, the steps of coordinates and angles and what is beside them, all 162 directions, and 10,000 seeded values of each kind |
| T5.2 | `DeltaTests`: 10,000 changes each of an entity, a player and a command, written byte for byte as the reference does and read back |
| T5.3 | `ChannelTests`: three clients and a server on a line that loses, repeats and reorders, ten runs of 2,000 steps. Every packet's bytes, what was taken, and 13 values of each channel are compared after every step. Clients change their port, and connections end because too much waits |
| T5.4 | `RetailDemoTests`: every value of every message of the eight retail demos, each frame as a whole, and every baseline |
| T5.5 | `RetailDemoTests`: all eight demos written again from the decoded messages, byte for byte. For protocol 34 the port also finds the changes between two frames itself, and they are the ones that id's server sent, less the empty ones of B-5.5 |
| T5.6 | `HostileMessageTests`: 36 kinds of damaged message, the eight demos cut off and changed at seeded places, and in `ChannelTests` 5,000 packets of random bytes |

## Phase items

| Id | Result |
| --- | --- |
| A5.1 | `EntityFields.table` and `PlayerFields.table` list each field once, with its bits, its form and its place in the state. Finding, writing, reading and applying a change all walk that table. A command's eight fields stand once in `CommandDelta` |
| A5.2 | Every read of a number was gone through. Entities, models, sounds, players, config strings, monster flashes, directions, kinds of messages and effects, the bytes of areas and the size of a piece of a file are checked where they are read, or can't be out of range in their type. `HostileMessageTests` tries each limit |

## Standard audit

| Id | Result |
| --- | --- |
| S1 | Swift 6 mode, Debug and Release built from nothing with no warning |
| S2 | `swift format lint --strict` reports nothing |
| S3 | None of the listed escapes, and no `unsafe` expression. `LoopbackTransport` guards its packets with a `Mutex` |
| S4 | No C idioms: bits are option sets, numbers of entities, models and sounds are types of their own, and a message is an enum with its values |
| S5 | Every declaration has its comment, private ones and test helpers included; test functions are named by their titles |
| S6 | The longest new Swift file has 272 lines |
| S7 | A damaged message throws `MalformedDataError` with the byte and the reason, and nothing of its packet is returned. A packet that isn't taken changes nothing |
| S8 | Limits, damaged data and random packets are tested. The deferred-test ledger is empty |
| S9 | `verify.sh` checks the licence lines. The captures hold counts, names and SHA-256 sums, and nothing of the demos themselves |
| S10 | `check-imports.sh` passes. Comments cite id's files |
| S11 | Nothing in this phase runs side by side but the loopback's two ends, which are tested under the Thread Sanitizer. B-5.1 to B-5.5 are recorded in `id-bugs.md` with their decisions and tests |

## Found in this phase

Five bugs, B-5.1 to B-5.5, listed in [id-bugs.md](id-bugs.md) and all decided by the owner. B-5.1, B-5.2, B-5.3 and B-5.5 are fixed in the reference too, with a patch each, so that it and the port still agree.

The owner also looked at B-2.1 again, because retail 3.20 ignores a damaged archive: SwiftQuake2 keeps stopping with a message that names the archive.

## The retail game

The retail game, version 3.20 for Windows from GOG, was checked in CrossOver (D-20).

| Bug | What the retail game did |
| --- | --- |
| B-5.1 | Confirmed. After a shot of the BFG, which kicks the view up by 40 degrees, the first frames were sent as 24 degrees down, and later ones as -32 and less |
| B-5.2 | Confirmed. In 49 frames of a walk with the blaster, its animation rested in 29, and the gun's place was sent in none of these |

The 27 demos that it recorded in this phase's checks and the last one's hold 700 packets with 5,505 messages. All of them decode, encode again byte for byte, and give the changes that the port finds itself. They hold no entity numbered 256 or higher that didn't change, so B-5.5 was seen only in the *Ground Zero* demos.

B-5.3 and B-5.4 weren't tried: they need a changed server or client. None of the 109 retail maps holds the byte 255 in its entities' texts.

## Differences from id's code that aren't bugs

- A message is taken apart as a whole first, and acts only then. id's client acts on each part as it reads it.
- `Quake2Networking` is a layer above `Quake2Collision`, whose movement state and commands it sends.
- Only a demo may be of an older protocol, from 26 on. A live server must have 34, as for id's client.
- What doesn't fit into a message is left out and marks it as overflowed, as in id's code. Something larger than the whole message does the same, where id's code stops the game.

## Left for later

- The server's use of all this, and how fast a sound fades where the value doesn't fit into its byte (Phase 6).
- The client's half: disconnecting on a refused message, and config strings that run over several places, such as the status bar (Phase 10).
- UDP behind `DatagramTransport`, for IPv4 and IPv6 (Phase 17).
