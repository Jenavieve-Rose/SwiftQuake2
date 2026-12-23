# Audit: Phase 7, native game I: world

23 December 2026, on an Apple Silicon Mac with macOS 27.3, Xcode 27.3 and Swift 6.4.3.

## Gate

| Check | Result |
| --- | --- |
| `Scripts/verify.sh` | Passed: Debug and Release from nothing, the phase's tests optimised under Metal's validation and again under the Thread Sanitizer, and the app's own. The long tests on retail maps now share the maps among six processes under the Thread Sanitizer |
| `Scripts/parity.sh --phase 7` | Passed: eight captures, each the same in three runs (two normal, one under the sanitizers) |
| `Scripts/parity.sh`, every phase | Passed: all 42 captures. It was run in full because this phase changes the reference's stand-in for the platform |

The phase has 27 tests. The players' own frames come with Phase 8 and the monsters with Phase 9. Patches 19 and 20 leave both out of the reference, so that the rest can be compared now.

## Tests

| Id | Result |
| --- | --- |
| T7.1 | `RetailGameTests`: all 47 retail maps as they begin, at each skill, in co-operative play and in a deathmatch. Every field of every entity, the level's own state and the number of random calls, bit for bit |
| T7.2 | `RetailGameTests`: a player uses, touches and hurts 1,500 entities on each of the 47 maps, three in each frame. The state after every frame is part of the sums. Because the retail maps leave out some classes and most settings, 24 made-up rooms (`rooms.txt`) add every class that isn't a monster, with keys drawn by a seed, and 1,500 deeds in each. Bit for bit |
| T7.3 | `RetailGameTests`: 1,000 frames of `base1`, `fact1` and `jail1` without a player: state and random calls equal in every frame |
| T7.4 | `RetailGameTests`: hits against each armour, power armour, flag, skill and team, equal to the reference |
| T7.5 | `RetailGameTests`: every item in every mode, for a player with three different stocks, equal to the reference |
| T7.6 | `HandlerTests`: every spawn class and every action has a handler. A class or an action without one stops a debug build |

`AddedRulesTests` holds a small module that adds a class, an item and a rule, as the mission packs will.

## Phase items

| Id | Result |
| --- | --- |
| A7.1 | Entities refer to each other only through `EntityReference`, the one being run now included (`LevelState.currentEntity`). A plain `EntityNumber` is a parameter, a local or a field of a message |
| A7.2 | Each expression was ported with C's rules for `double`. The comparisons above cover them: a single rounding out of place changes the sums |
| A7.3 | B-7.1 to B-7.11 have the owner's decision, but for B-7.10, whose fix in the reference changes no result |

## Standard audit

| Id | Result |
| --- | --- |
| S1 | Swift 6 mode, Debug and Release built from nothing with no warning |
| S2 | `swift format lint --strict` reports nothing |
| S3 | No escape and no `unsafe` expression in the game |
| S4 | No C idioms: what an entity thinks, touches, uses and dies by are enums and not function pointers; spawn classes, movements, solidity and causes of death are enums; the game's state is one value |
| S5 | Every declaration has its comment, private ones and test helpers included |
| S6 | 82 new source files with 12,600 lines. Two pass 300 lines: `SpawnClass.swift` (342), which is one list, and `GameWorld+Lasers.swift` (303). The longest function has 43 |
| S7 | What a map asks for and can't have is skipped with id's message, and the level goes on (B-7.4, B-7.5) |
| S8 | Broken maps, long names, endless loops and entities that vanish in the middle of a step are tested. The deferred-test ledger holds T7.1 and T7.3 with their monsters, for Phase 9 (D-24) |
| S9 | `verify.sh` checks the licence lines. The captures hold counts and sums, and `rooms.txt` was made up for the test: nothing of the maps |
| S10 | `check-imports.sh` passes. Comments cite id's files |
| S11 | The game's frame is serial, as designed. B-7.1 to B-7.11 are recorded in [id-bugs.md](id-bugs.md) with their decisions and tests |

## Found in this phase

Eleven rows, B-7.1 to B-7.11, listed in [id-bugs.md](id-bugs.md). The comparisons and the sanitizers showed five of them, and reading the others. The made-up rooms crashed id's own game in five of 24, always by a step that B-7.4 describes; patches 28 and 29 skip those, so that both games can be compared to the end.

The comparison found one mistake in the port: damage left out the check for team-mates.

Trying each fix of `SV_Push` by taking it out again showed that the test for B-7.3 had tested nothing: right after a map is loaded, the first tenth of a second plays no frame, and the player of the test wasn't standing on the mover. `GameRoom.run` now counts the game's frames, and the tests for B-7.3 and B-7.11 fail without their fixes.

## The retail game

The retail game, version 3.20 for Windows from GOG, was checked in CrossOver (D-20), with `phase7.py`.

| Bug | What the retail game did |
| --- | --- |
| B-7.7 | Confirmed. A `target_blaster` sends the same glow with each of its settings |
| B-7.11 | Confirmed. A disc turned 60 degrees and carried its player around, and the player's view turned by a third of a degree |

The others weren't tried: they crash the program, need a second player, or don't show in a demo.

No change of retail 3.20 (D-23) belongs to this phase.

## Differences from id's code that aren't bugs

- An entity's functions are named by enums, and `GameWorld` carries them out. A mission pack adds its own through `GameRules`.
- An action without a handler stops a debug build.
- The state of the level, the players and the entities is one value, `GameWorld`, which only the server's actor holds.

## Left for later

- The players' own frames, weapons and commands, and the 3.20 changes that belong to them (Phase 8).
- `ClientThink` takes gravity only from `sv_gravity`, so a `trigger_gravity` never touches a player: for the owner in Phase 8.
- The monsters, what a map does with them, and saves (Phase 9).
