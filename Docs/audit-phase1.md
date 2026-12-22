# Audit: Phase 1, core runtime

22 December 2026, on an Apple Silicon Mac with macOS 27.3, Xcode 27.3 and Swift 6.4.3.

## Gate

| Check | Result |
| --- | --- |
| `Scripts/verify.sh` | Passed: Debug and Release from nothing, the phase's tests optimised and again under the Thread Sanitizer, and the app's own |
| `Scripts/parity.sh --phase 1`, twice | Passed: nine captures, each the same in three runs (two normal, one under the sanitizers) and the same both times |
| No test needs retail data | Yes: none of the phase's 74 tests looks for it |

The tests were tried on copies of the code with one deliberate mistake each. Of twelve, ten were caught. One of the others makes no difference: another way of turning degrees into radians that gave the same bits for all 1,000 inputs. The last showed that no test ran an alias after the sixteenth in the same frame. The script now has that case, and looking into it led to B-1.17.

## Tests

| Id | Result |
| --- | --- |
| T1.1 | `CommandTraceTests` gives the same trace as id's `cmd.c` for the scripts `commands` and `exec`. `CommandBufferTests`, `MacroExpansionTests`, `CommandInterpreterTests` and `LaunchArgumentsTests` hold the limits and the fixes, B-0.3 and B-0.5 among them |
| T1.2 | The script `variables` gives the same trace as `cvar.c`; `ConsoleVariablesTests` holds the fixes |
| T1.3, T1.4 | `TextTraceTests` gives the same results as `COM_Parse` and the `Info_` functions; `TextParserTests` and `InfoStringTests` hold the fixes |
| T1.5 | `MathReferenceTests`: the same bits for 1,000 seeded inputs of each function, and for the 162 directions |
| T1.6 | `ChecksumTests`: the same CRC, MD4 (B-0.9) and movement check as id's code, and MD4 as in RFC 1320 |
| T1.7 | `KeyboardTraceTests` gives the same trace as `keys.c`; `KeyboardTests` holds the fixes |
| T1.8 | `GameRandomTests`: the same 10,000 values as the reference, which begin with Microsoft's well-known 41, 18467, 6334 |

## Phase items

| Id | Result |
| --- | --- |
| A1.1 | `KeyCode`, `SystemEvent`, `KeyCommand`, `KeyboardAction` and `CommandAction` are types, and a command's handler is a type of its owner's choice. `VariableReference` gives a variable's name and type in one place. Names are strings only where a player, a script or a server types them |
| A1.2 | Every limit is a named constant, with id's name for it or the id file it comes from. The one limit that isn't id's, 1,024 aliases and scripts in a frame, says so (B-1.17) |
| A1.3 | No global variables, singletons or classes. The commands, variables, keys, clock and random streams are values that their owner holds |

## Standard audit

| Id | Result |
| --- | --- |
| S1 | Swift 6 mode, Debug and Release built from nothing with no warning |
| S2 | `swift format lint --strict` reports nothing |
| S3 | None of the listed escapes, in the tests either, and no `unsafe` expression |
| S4 | No C idioms in the Swift code: words are arrays of bytes or strings, codes are enumerations, flags are option sets |
| S5 | Every declaration has its comment, private ones and test helpers included; test functions are named by their titles |
| S6 | The longest Swift file has 273 lines |
| S7 | `BinaryReader` checks every read and names the file, section, offset and reason. The text parser, info strings and commands take any bytes |
| S8 | Limits, damaged data and refused input are tested. The deferred-test ledger is empty |
| S9 | `verify.sh` checks the licence lines. The captures hold no game data: their input is written by hand or made from a seed |
| S10 | `check-imports.sh` passes. Comments cite id's files |
| S11 | No parallel work in this phase. B-1.1 to B-1.17, found in it, are recorded in `id-bugs.md` with their decisions and tests |

## Found in this phase

Seventeen bugs, B-1.1 to B-1.17, listed in [id-bugs.md](id-bugs.md). The owner decided sixteen; B-1.6 changes no result and needed no decision. The security holes among them, B-1.1 to B-1.5, B-1.16 and B-1.17, are closed with no switch.

B-1.3 is closed more strictly than first described: `$rcon_password`, `$password` and `$spectator_password` read as empty in the player's own commands too. An alias or a key binding would otherwise let a server get round a check on where the text came from.

## Differences from id's code that aren't bugs

- The interpreter never calls a command itself. It hands each action to its owner, one at a time and in id's order, so the engine needs no global state.
- `COM_SkipPath`, `COM_FileExtension`, `COM_FileBase` and `COM_DefaultExtension` have no port: nothing in id's engine or its games calls them.

## Left for later

- B-1.3, the server's half: Phase 6 splits a player's text without replacing `$name`.
- B-1.14: Phase 3 checks that the entities of the retail maps read the same now that accented letters aren't spaces.
- The console's own lines and their scrolling come with the client in Phase 10; this phase only asks for them.
