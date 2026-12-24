# Audit: Phase 9, native game III: monsters and saves

23 December 2026, on an Apple Silicon Mac with macOS 27.3, Xcode 27.3 and Swift 6.4.3.

## Gate

| Check | Result |
| --- | --- |
| `Scripts/verify.sh` | Passed: Debug and Release from nothing, the phase's tests optimised under Metal's validation and again under the Thread Sanitizer, and the app's own. Two tests in `MonsterBugTests` were made stricter afterwards, and that suite was run again in both ways |
| `Scripts/parity.sh --phase 9` | Passed: 16 captures, each the same in three runs (two normal, one under the sanitizers) |
| `Scripts/parity.sh`, phases 6 to 8 | Passed: 21 captures. They were run again because this phase changes the game library and the programs that these captures come from |

The phase has 37 new tests, and the 125 rounds, four battles, six runs and 47 maps are arguments of seven of them. `Scripts/verify.sh` now gives each run with monsters a process of its own, and begins the next as soon as one ends.

## Tests

| Id | Result |
| --- | --- |
| T9.1 | `HuntTests`: 125 rounds of 400 to 1,600 steps of 50 ms. Each monster stands, walks its corners, sees the player, attacks from every distance, is hurt, dies and is torn apart, at each skill. After every step everything that the game knows and the number of random calls are part of the sums, with every packet. Bit for bit |
| T9.2 | `HuntTests`: `fact1`, `jail5`, `city2`, `lab` and `strike`, for 3,000 of the game's frames each. An operator brings the player from monster to monster. Bit for bit |
| T9.3 | `HuntTests`: four battles of 4,000 steps in which monsters fight each other and medics revive the dead. Bit for bit |
| T9.4 | `HuntTests`: the runs of T9.2, each saved, thrown away and loaded at 50 places chosen by a seed. Every sum after that is still that of id's game, which never stopped. `SaveTests` does it with the console's commands |
| T9.5 | `SaveTests`: a changed bit, a cut at every length, an empty file, another game's, a later version's and one of id's own, in both files of a saved game. Each gives a message; the level, its time and the files in use stay as they were |
| T9.6 | `HuntTests`: a journey through the first unit, there and back between `base1`, `base2`, `base3` and `train`, to the film at its end, for 4,400 steps. Bit for bit |
| T7.1, T7.2, T7.3 | `MonsterMapTests`: the tests of Phase 7 again with monsters (D-24): every map as it begins at each skill and in each mode, 1,500 deeds on each, and 1,000 frames of `base1`, `fact1` and `jail1`. Bit for bit. The ledger is clear |

## Phase items

| Id | Result |
| --- | --- |
| A9.1 | A saved game's files are opened only through `WritablePath.save`, whose names are fixed or checked. Names in a file are a map's and a game's: the map has to be a plain name that the archives hold, and the game that which is running. `SaveTests` tries hostile names on the console and in files |
| A9.2 | `Reference/monster-tables.py` writes every monster's tables of frames, and the places of the 211 muzzles, from id's files. `verify.sh` checks that they are current |
| A9.3 | B-9.1 to B-9.34 have the owner's decision, but for B-9.16 and B-9.17, whose handling changes no result |

## Standard audit

| Id | Result |
| --- | --- |
| S1 | Swift 6 mode, Debug and Release built from nothing with no warning |
| S2 | `swift format lint --strict` reports nothing |
| S3 | No escape and no `unsafe` expression was added |
| S4 | No C idioms: each monster is a type with its own moves and acts as enums, and what it thinks, touches and dies by are the enums of the game |
| S5 | Every declaration has its comment, private ones and test helpers included |
| S6 | 101 new source files with 14,300 lines, none over 300. No new function has more than 40. Three older files have grown to 304, 313 and 342 lines: they are lists of classes and actions, and the server's engine. Of the tests' files `HuntedRun+Operator.swift` has 310 |
| S7 | A level or a save that can't be used gives a message, and the game goes on |
| S8 | Enemies that vanish, monsters that die by their own step, drivers without a turret, hostile files, names and maps, and a small file that would unpack to a huge one are tested |
| S9 | `verify.sh` checks the licence lines. The captures hold counts and sums only, and the saved game among the fixtures is of a made-up room |
| S10 | `check-imports.sh` passes. Saves use Apple's CryptoKit and Compression. Comments cite id's files |
| S11 | The game's frame is serial, as designed. B-9.1 to B-9.34 are recorded in [id-bugs.md](id-bugs.md) with their decisions and tests |

## Found in this phase

Thirty-four rows, B-9.1 to B-9.34, listed in [id-bugs.md](id-bugs.md). One, B-9.11, was our own mistake.

The comparisons found these mistakes in the port:

- A dying monster dropped its item as a player does, which left out shards of armour.
- Loading refused a level that the leaving player's place still pointed into.
- The first format of saved games, a property list, made 0 of -0. It is JSON now, packed with LZFSE.
- The wind of a level and the model of small gibs weren't saved.
- The places of some muzzles were a last bit off, because id's compiler multiplies their sizes in double precision.

Two mistakes were in the reference's programs: the journey never left `base1`, because the console's commands weren't carried out, and a sum covered a pointer that id's game no longer reads.

Eleven of the bugs' tests were tried with the fixes taken out. Nine failed at once, and that of B-9.1 after it was made stricter. That of B-9.3 doesn't notice a missing guard, because the port empties the place of an entity that is gone: there the comparison with id's patched game holds the fix.

The runs reach 95% of the lines of `g_ai.c`, 97% of `m_move.c`, 88% of `g_monster.c`, and between 78% and 96% of each monster's file. What is left is mostly what can't happen: functions without a caller, checks for a deathmatch, choices that a monster without a blow can't have, and bosses' last functions, which their explosion replaces.

A saved level takes 63 KB on `base1` and 118 KB on `lab`. Writing it takes 31 to 44 ms, and reading it 19 to 31 ms.

## The retail game

The retail game, version 3.20 for Windows from GOG, was checked in CrossOver (D-20), with `phase9.py`.

| What | What the retail game did |
| --- | --- |
| B-9.1 | Confirmed. The game ended when a prisoner who holds his ground was made angry 60 units from the player |
| B-9.5 | Confirmed. The sparks hurt a player who ran away 14 times in a row, up to 278 units off |
| B-9.18 | Confirmed. `save ../outside` printed "Bad savedir." and then saved there |

The others weren't tried, or don't show in what the game sends.

No change of retail 3.20 (D-23) belongs to this phase.

## Differences from id's code that aren't bugs

- A saved game has a format of the port's own (Q-1): a header with a version, a SHA-256 sum and the game's name, then JSON with a name for each action. It keeps what id's left out (B-9.21). Files of the retail game are refused with a message.
- The whole file is checked before the running game is touched.
- Moves that no monster ever begins are left out: `boss2_move_fidget` and `floater_move_activate`.

## Seen, and left as it is

- `show_hostile` is a whole number in id's game, so an alarm often ends up to a second early.
- A turret whose driver is dead goes on turning. The flyer never uses its moves for starting and stopping.
- Someone who writes a saved game by hand, with a good sum, can at worst stop the program: Swift ends it at a number out of range.

## Left for later

- The cry of a turret's driver in the reference of *The Reckoning* (B-9.23, Phase 19).
- The menus for saving and loading (Phase 10 and later).
