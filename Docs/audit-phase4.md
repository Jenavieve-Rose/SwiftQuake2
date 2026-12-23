# Audit: Phase 4, collision and movement

23 December 2026, on an Apple Silicon Mac with macOS 27.3, Xcode 27.3 and Swift 6.4.3.

## Gate

| Check | Result |
| --- | --- |
| `Scripts/verify.sh` | Passed: Debug and Release from nothing, the phase's tests optimised and again under the Thread Sanitizer, and the app's own |
| `Scripts/parity.sh --phase 4`, twice | Passed: five captures, each the same in three runs (two normal, one under the sanitizers) and the same both times |
| `Scripts/parity.sh`, every phase | Passed: all 24 captures. It was run in full because this phase patches id's `cmodel.c` and `pmove.c` |
| The seeded traces and movement match the reference bit for bit | Yes: 30,000 box traces, 3,000 traces of moved and turned models, 3,000 questions about leafs, 100,000 commands, and 10,000 single commands with any numbers |

The phase has 31 tests. The 12 map file tests of Phase 3 were run again and pass, because a map's tree is now checked for its depth.

The tests were tried on copies of the code with one deliberate mistake each. Of 24, 18 were caught. Three showed gaps: a trace that hits a corner, one that only grazes an edge, and the least command that counts as a jump. Tests now catch them. Three are still not noticed, because they hardly ever change a result: how the reach of a box is rounded, which only chooses the branches to search; a speed at exactly a right angle to the first one; and a ladder at exactly 200 units a second.

The tests run about 98 in 100 lines of the collision module. Two that they never reached led to a function without a use, now gone, and to bug B-4.9.

## Tests

| Id | Result |
| --- | --- |
| T4.1 | `RoomTests` and `AreaTests`: traces, contents, leafs, clusters, doors between areas, and a floor without a texture (B-0.8) |
| T4.2 | `RetailTraceTests`: 10,000 box traces, 1,000 model traces and 1,000 questions about leafs on each of `base1`, `strike` and `rhangar1` |
| T4.3 | `RetailVisibilityTests`: all 104 maps, each with its checksum, its number of clusters and models, and what is seen and heard from every cluster |
| T4.4 | `RetailVisibilityTests`: 500 seeded changes of the doors of `bunk1` (24 numbers) and `xship` (13), with the saved state |
| T4.5 | `RetailMovementTests`: 100,000 commands on ten maps, through ladders, liquids, currents, doors, lifts and monsters' boxes, with every field compared after every command |
| T4.6 | `RetailMovementTests`: 10,000 single commands from places that are mostly rock, of 0 to 255 ms, with any numbers. `MovementTests` holds the rules one by one, without retail data |

## Phase items

| Id | Result |
| --- | --- |
| A4.1 | `CollisionMap` is a value without a changing part. Doors are in `AreaConnections`, and what a trace writes is in its `TraceWorkspace`. Traces side by side give the same as one after the other |
| A4.2 | `MovementRules` names every number of `pmove.c` with the function it comes from; the clip map's three are named where they are used |
| A4.3 | Counted in an optimised build on `base1`: 100,000 traces and 20,000 commands set no memory aside once their workspace had been used. A trace took 1.1 µs and a command 2.8 µs |

## Standard audit

| Id | Result |
| --- | --- |
| S1 | Swift 6 mode, Debug and Release built from nothing with no warning |
| S2 | `swift format lint --strict` reports nothing |
| S3 | None of the listed escapes, and no `unsafe` expression |
| S4 | No C idioms: id's globals are values that are passed along, and numbers for leafs and nodes stay inside the module |
| S5 | Every declaration has its comment, private ones and test helpers included; test functions are named by their titles |
| S6 | The longest new Swift file has 266 lines |
| S7 | A damaged map or saved state throws `MalformedDataError`. A door that can't exist is ignored, and the caller is told |
| S8 | Limits, damaged data and extreme numbers are tested. The deferred-test ledger is empty |
| S9 | `verify.sh` checks the licence lines. The captures hold counts, names and SHA-256 sums, and nothing of the maps themselves |
| S10 | `check-imports.sh` passes. Comments cite id's files |
| S11 | `com_parallel` 0 and 1 give the same traces. B-4.1 to B-4.12 are recorded in `id-bugs.md` with their decisions, and with their tests or the phase that brings them |

## Found in this phase

Twelve bugs, B-4.1 to B-4.12, listed in [id-bugs.md](id-bugs.md) and all decided by the owner. B-4.4 and B-4.9 are fixed in the reference too, with a patch each, so that it and the port still agree.

## The retail game

The retail game, version 3.20 for Windows from GOG, was checked in CrossOver (D-20) on 23 December 2026, after the phase was committed. It played scripts on copies of retail maps with another list of entities, and recorded demos, which hold the player's place and speed to an eighth of a unit.

| Bug | What the retail game did |
| --- | --- |
| B-4.4 | Confirmed. A blaster bolt that hit a box turned two or three ways sent the wrong direction of id's source in all four cases, 10 to 60 degrees off. Turned one way or not at all, the direction was right |
| B-4.5 | Corrected. The rise is always the slow one, 59.25 units a second, in water, in slime and in water that one can see through, because the server counts the player's own box (B-4.11) |
| B-4.7 | Confirmed. Pushes of 4,000, 4,090, 4,100, 5,000, 9,200 and 10,000 units a second gave 4,000, 4,090, -4,092, -3,192, 1,008 and 1,808 |
| B-4.8 | Confirmed. With OpenGL and frames of 1, 8, 11, 12, 25 and 50 ms, all 115 recorded places and speeds in the air were bit for bit those of id's code built for arm64 |
| B-4.11 | New. The game's own `cl_showmiss` reported a wrong prediction in every frame of a swim in water and in slime, and none in water that one can see through |
| B-4.12 | New. With the software renderer, commands were 1 ms short. All 83 places and speeds at 8, 12, 25 and 50 ms fit that; at 11 ms only 5 of 28 did, so its rounding touches more than the length; at 1 ms the player couldn't move |

B-4.1 to B-4.3, B-4.6, B-4.9 and B-4.10 weren't tried: they need a damaged map, a server's setting, a changed client or a spectator.

id's released source is 3.19 and lacks fixes of 3.20. The port will include them (D-23), so a difference from the retail game isn't always a mistake.

## Differences from id's code that aren't bugs

- The walks through a tree keep a list instead of calling themselves. The order is id's.
- A trace that doesn't move looks at every leaf the box touches. id's code stops after 1,024.
- A trace gives the direction of the surface it hit, but not the rest of its plane. Nothing in id's code reads that.
- Where a box lies in one leaf, there is no node to ask about. id's code gives -1, which it would then take for leaf 0; the server never asks.
- Area 0 keeps the last group it was given, as in id's code, because that goes to the players as one bit.

## Left for later

- B-4.1: the console's message, with the server (Phase 6).
- B-4.11 and B-4.12: the prediction that expects the slow rise, and commands of the full length (Phase 10).
- B-4.8: the limit of 90 commands a second, with prediction (Phase 10), and how the view is drawn between them (Phase 16, Q-7).
