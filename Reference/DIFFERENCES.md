# How the reference differs from the retail game

The reference is id's own C, built for arm64 by `build.py`. This file lists everything about it that isn't what a player ran in 1998, and why each difference is safe or what it costs.

## Changes to id's code

Each is a diff in `patches`, applied to a copy. id's folders are never changed, and `sources.sha256` pins the exact files.

| Patch | Why | Effect on results |
| --- | --- | --- |
| `01-armour-index-linkage` | `g_items.c` defines as `static` what `g_local.h` declares `extern`. Visual C++ 6 allowed it; C doesn't | None |
| `02-brush-side-without-texture` | Bug B-0.8: a brush side without a texture pointed at the memory in front of an array | None in twenty maps of 600 frames, where that memory held zeros. Retail may have held something else |
| `03-md4-word-size` | Bug B-0.9: `md4.c` used 64-bit words on arm64 | Gives back the checksums of the 32-bit retail game |
| `04-info-string-overlap` | Bug B-1.6: `strcpy` onto itself | None |
| `05-macro-length` | Bug B-1.7: a wrong length after a `$name` | Lines that retail wrongly discarded now run |
| `06-turned-plane-normal` | Bug B-4.4: a wrong direction for the surface of something turned two ways or more | The direction that a trace gives for such a thing. For one angle only the sign of a zero can differ |
| `07-view-limit` | Bug B-4.9: looking up wasn't limited | A player's view and movement after a command that looks more than 89 degrees up |
| `08-view-kick-limit` | Bug B-5.1: a strong kick of the view went the other way | A kick beyond -32 or 31.75 degrees is sent as the strongest that fits |
| `09-gun-sway` | Bug B-5.2: the gun's place was sent only with a new frame of its animation | More player states have the gun's 7 bytes |
| `10-text-and-skin` | Bug B-5.3: the byte 255 ended a text, and large skins were read as negative | Texts and skins with such values. No retail demo has one |
| `11-unchanged-entities` | Bug B-5.5: an unchanged entity numbered 256 or higher was sent in every frame | Those empty changes are left out. A client ends up with the same entities |
| `12-enter-once` | Bugs B-6.5 and B-6.6: a player could enter the game twice, and give it commands before entering | A second `begin` for the same map, and commands before the first, do nothing |
| `13-reconnect` | Bugs B-6.7 and B-6.8: reconnecting after a change of map, and a refused reconnect | A player who comes back after a change of map is let in, and one who is refused leaves the game |
| `14-sound-limits` | Bugs B-6.9 to B-6.11: sound numbers out of range, the fastest fade, and reliable sounds for everyone | Such numbers no longer end the program, a fade of 4 is sent as 255 of 64 parts, and such a sound goes into the reliable part |
| `15-map-star` | Bug B-6.23: the star in front of a map's name was taken off by copying the text over itself | The program no longer stops on arm64. The result is the one that x86 gave |
| `16-old-entities` | Bug B-6.21: the ring with the entities of old frames was too small when a player saw more than 64 | A frame that is described from an old one is described from what was really sent, as in the port |
| `17-body-without-player` | Bug B-6.24: a player who reconnected and then left before entering again left a body behind | The body goes with the player, and a message to it no longer ends the program |
| `18-real-address` | Bug B-6.25: a player could hide the address by which the game bans | The real address is in the settings after every change, and settings that hide it are refused |
| `19-without-monsters` | Not a bug: a switch for the captures of Phase 7 (design doc, D-24). Monsters are ported in Phase 9 | None unless a capture sets `reference_monsters` to 0. Monsters, actors, insane marines and turret drivers are then removed as they spawn |
| `20-without-players` | Not a bug: a switch for the captures of Phase 7 (design doc, D-24). The players' own frames are ported in Phase 8 | None unless a capture sets `reference_players` to 0. `ClientBeginServerFrame` and `ClientEndServerFrames` are then left out |
| `21-pointers-to-removed-entities` | Bug B-7.1: pointers to a removed entity lead to whatever comes to its place next | They are null from then on, except the ground, which the game checks by a count |
| `22-spawned-and-removed` | Bug B-7.2: `target_spawner` goes on with an entity that removed itself as it was made | It stops there. Retail's `fact2` reaches it in a deathmatch |
| `23-turn-of-a-pushed-player` | Bug B-7.3: `SV_Push` puts a player's view back to a turn it never saved | The turn is saved with the rest |
| `24-no-item-selected` | Bug B-7.10: `ValidateSelectedItem` reads the number before the inventory if nothing is selected | None: that number always made the answer "valid" |
| `25-everyone-in-a-trigger-hurt` | Bug B-7.6: a `trigger_hurt` hurts one victim at a time | Everyone in it is hurt when it goes off, each once |
| `26-map-settings` | Bugs B-7.7 to B-7.9: `target_blaster`, `trigger_gravity` and barrels ignore or cut what the map says | They do as it says |
| `27-long-name-of-the-next-map` | Bug B-7.5: the name of the next map is copied unchecked into 64 bytes | A longer one is ignored |
| `28-broken-steps` | Bug B-7.4: steps that lead through a null pointer, or to an entity that is gone | They do nothing, as in the port. No retail map reaches them in the captures; the made-up rooms of `refgame rooms` do |
| `29-pain-of-a-dead-soldier` | Bug B-7.4: a dead soldier with the key `health` has no function for pain | Nothing is called |
| `30-turning-with-a-mover` | Bug B-7.11: a player hardly turns with what turns under the feet | The view turns by the same angle |
| `31-players-of-320` | Not a bug: what retail 3.20 changed in the players' code (design doc, D-23): `needpass`, joining during an intermission, clean flags on joining, and a railgun's shot that goes through gibs | As in retail 3.20 |
| `32-speed-out-of-range` | Bug B-8.15: a speed that is too large for 16 bits | None on x86: C left it open, and now it is what retail's compiler did |
| `33-item-before-the-first` | Bug B-8.4: the item before none | No read in front of the list. The same item is chosen |
| `34-endless-shots` | Bug B-8.2: shots that never end between two players in one place | The shot ends when it comes to someone again |
| `35-steps-of-others` | Bug B-8.9: one step of the bobbing view for all players | Each player has their own |
| `36-dead-player-without-name` | Bug B-8.8: a dead player loses name and settings on the way to the next map | They are kept |
| `37-talk-out-of-bounds` | Bug B-8.3: `say "` and `flood_msgs` out of range | No memory outside is touched, and the limit counts as 1 to 10 |
| `38-address-filters` | Bug B-8.6: addresses that aren't any | They are refused, and take up no place |
| `39-give-a-forbidden-item` | Bug B-8.1: `give` with an item that the rules leave out | Nothing is given, and the program goes on |
| `40-quad-damage-of-others` | Bug B-8.10: a dying player's grenade with another's quad damage | The grenade has the player's own |
| `41-gravity-of-players` | Bug B-8.7: `trigger_gravity` and players | Players feel it, and have the usual gravity in a new life |
| `42-nearest-two-starts` | Bug B-8.11: the second nearest start was forgotten | Both of the nearest are left out |
| `43-grenade-below-zero` | Bug B-8.12: a count of -1 | It stops at 0 |
| `44-scores-at-death` | Bug B-8.14: death closed an open scoreboard | Death always shows it |
| `45-attack-without-an-enemy` | Bug B-9.2: monsters that aim at an enemy who is gone | They skip the attack, and the program goes on |
| `46-prisoner-without-an-attack` | Bug B-9.1: a prisoner who is told to attack | He does nothing, and the program goes on |
| `47-monster-removed-by-its-step` | Bug B-9.3: a monster that dies by its own step | Its functions stop there |
| `48-turret-driver-without-a-turret` | Bug B-9.4: a driver without a turret, and an actor's corner touched by somebody without a goal | The driver is left out, and the program goes on |
| `49-diagonal-of-a-chase` | Bug B-9.7: 215 degrees for 225 | Monsters go straight in all four diagonals |
| `50-reach-of-a-floater` | Bug B-9.5: sparks without a reach | They hurt within 80 units and in sight |
| `51-full-health-of-a-soldier` | Bug B-9.8: a full health of 0 | Wounded soldiers show it |
| `52-four-slips-of-the-makron` | Bug B-9.9: how the Makron flinches, walks, fires and is named | As id meant it |
| `53-fourth-line-of-an-actor` | Bug B-9.10: a line that is never said | All four are |
| `54-corpses-that-think` | Bugs B-9.12 and B-9.13: dead infantry, mutants and hovers | They lie still, and flies don't keep a medic away |
| `55-medic-who-breaks-off` | Bug B-9.14: a body that stays with a medic who has turned away | It is free again |
| `56-no-room-to-revive` | Bug B-9.15: revived inside somebody else | The medic leaves the body, for 5 seconds at least |
| `57-keys-left-for-later` | Bug B-9.17: the keys of the map's last entity | None |
| `58-shot-of-a-player-who-left` | Bug B-9.26: a killer without a class name | The program goes on |
| `59-eyes-of-another-monster` | Bug B-9.22: one variable for whether a monster sees its enemy | A monster that follows a sound doesn't act by what another saw |
| `60-jorg-keeps-spinning` | Bug B-9.27: any hit silences Jorg's guns | Only one that he feels does |

## Differences without a patch

| Difference | Why | Effect on results |
| --- | --- | --- |
| `rand` is Microsoft's sequence, in a stream each for the server, the client and the game | Retail was built with Microsoft's library, whose sequence isn't macOS's. Nothing ever seeds it. The port's server and client run at the same time, so they can't share a stream | Retail's client and server shared one stream, so a local game's random sparks and its spawn count differ from retail's. The game's own stream is retail's |
| Floating point is IEEE 754 single and double precision, with no fused operations (`-ffp-contract=off`) | arm64 has no x87 unit | Retail's x87 kept some values at higher precision, so the last bits can differ |
| `C_ONLY`: id's C versions of the functions that also exist as x86 assembly | There is no x86 | The software renderer's pixels, from Phase 11 |
| `-fwrapv` and `-fno-strict-aliasing` | id's code counts on integers that wrap and on reading memory as another type | Gives the code the meaning its compiler gave it |
| File searches use id's `linux/glob.c`, and list names in the order of their bytes | `win32/q_shwin.c` needs Windows, and a disk gives names in any order | Windows ignores case in a pattern and orders names as its disk does. The captures search only for names where the two agree |
| `refverbs files` and `refverbs mount` clear `dedicated` while the file system starts | Retail starts its file system before that variable exists | None: it is as in retail |
| There is no network. A capture program can hand packets to the server and take what it sends | A capture can't depend on a real network | None on the packets themselves. Phase 6 adds the loopback |
| `refnetwork channel` runs three clients and the server's `SV_ReadPackets` on a line that loses, repeats and reorders packets by a seeded generator | A real line does so at random | None on what is taken or refused |
| `refnetwork demos` runs the files of the client that take messages apart, with stand-ins for the console, the sound, the screen and the renderer, and writes down each value as it is read (`traced_reads.h`) | The real client needs a window, a renderer and sound | None on the values. What the client then shows isn't seen |
| `refkeys` runs id's `keys.c` with a stand-in for the rest of the client, which only writes down what it is asked to do | The real client needs a window and a renderer | None on the keys. What the client then does isn't shown |
| `refassets` runs the loaders of both renderers without a window, with a stand-in for OpenGL's headers | The sky pictures' loader is only in `ref_gl` | None on what the loaders read. What OpenGL then does isn't shown |
| `refgame` sets off, touches, hits and picks up things with a scripted player (`game_script.c`), and writes down what the game library knows (`game_state.c`) | So that the world could be compared before the players' own code was ported, in Phase 7 | None on what the game then does |
| `refplay base1`, `frags` and the five others play id's own game with scripted clients and a scripted operator (`play_script.c`), without monsters, as they were recorded before Phase 9 | A capture has to be the same every time | None on what the game then does. The operator moves players about, so that they meet more of the game |
| `refplay arena`, `brawl`, `tour` and the five hunts play id's game with its monsters, and an operator who brings the player to them, hurts them and sets them off (`hunt_script.c`) | A capture has to be the same every time | None on what the game then does. Each round of a battle has a process of its own |
| A capture compares the last monster to see a player only while the game can still read it | id's pointer stays behind, and may point at a place that somebody else has since | None: the game doesn't look at it either |
| `refplay` writes in a temporary folder of its own | `gamemap` loads the levels that an earlier run left in the game's folder | None: each run begins without saved levels |
| `refcollision` calls the collision and movement code without a server or a client, and puts doors and monsters into the player's way as `cl_pred.c` does | Only so can the queries be seeded | None on what the functions answer |
| `refcollision` doesn't ask whether a box in a single leaf can be seen by its node | id's code would then look at leaf 0. The server asks only about a box in many leafs | None: the game never asks |
| `refassets` leaves out the bytes after the zero of a model's names | id's tools left stray bytes there in more than half of the models. The game never reads them | None |
| The clock moves only when the capture program says so | A capture has to be the same every time | A steady 100 ms for each server frame |

## The sanitizers

`parity.sh` also runs every capture under the address and undefined-behaviour sanitizers. Three checks are off:

- `null` and `object-size`, because id's `FOFS` and `STRUCT_FROM_LINK` work out a field's offset from a null pointer without reading it. A real read through a null pointer still stops the run.
- `detect_odr_violation`, because the server and the game library each have their own copy of `q_shared.c`, as in retail.
