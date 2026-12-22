# Audit: Phase 0, project foundation

22 December 2026, on an Apple Silicon Mac with macOS 27.3, Xcode 27.3 and Swift 6.4.3.

## Gate

| Check | Result |
| --- | --- |
| `Scripts/verify.sh` on a clean checkout | Passed |
| `Scripts/parity.sh`, twice | Passed: two captures, each the same in three runs (two normal, one under the sanitizers) and the same both times |
| The reference server writes a repeatable state hash for `base1` | Yes: 100 frames, 357 entities in use, a different hash in every frame |

`verify.sh` was also run on copies with one fault each, to see it fail: bad formatting, a file with no licence line, a project not made again from `project.yml`, an import of another library, and code without tests. It stopped at each one with a non-zero exit code.

## Phase items

| Id | Result |
| --- | --- |
| A0.1 | Every target takes `strictSettings` in `Engine/Package.swift`, and the app has the same in `project.yml`. The two parts with code, `Quake2Foundation` and `Quake2TestSupport`, have test targets, and `check-test-targets.sh` fails for a module that gains code without them. `q2tool` is run by `verify.sh` |
| A0.2 | The reference compiles id's files from `Quake-2` only so far, pinned by `sources.sha256`, and our own programs in `Reference/headless`. The mission packs' folders join in Phase 19. Each of the three patches says why it is needed. `01` changes no result. `03` gives back the 32-bit game's results. `02` is a fix the owner chose: it changed nothing in twenty maps of 600 frames, but retail may have read something else (B-0.8) |
| A0.3 | Every file under `Engine` and `App` was written for this project. A search for lines in common with the sibling ports found only names of compiler settings, the published SplitMix64 constants and a few one-line signatures. Nothing was taken from Yamagi Quake II |

## Standard audit

| Id | Result |
| --- | --- |
| S1 | Swift 6 mode, Debug and Release built from nothing with no warning. The app holds arm64 only. The one line not counted is Xcode's remark that the app has no App Intents |
| S2 | `swift format lint --strict` reports nothing |
| S3 | None of the listed escapes, in the tests either, and no `unsafe` expression |
| S4 | No C idioms in the Swift code. The reference's own C is outside the rule |
| S5 | Read through. Every declaration has its comment, private ones and test helpers included; test functions are named by their titles |
| S6 | The longest Swift file has 125 lines |
| S7 | The phase has one decoder, `Fixture`, for captures: it rejects a file without columns and a row of the wrong length by its number. The game's own formats start in Phase 2 |
| S8 | Missing folder, missing archive, archives changed in length and in content, and damaged captures are tested. The deferred-test ledger is empty |
| S9 | `verify.sh` checks the licence lines. No game file is tracked, and `.gitignore` refuses the game's file types |
| S10 | `check-imports.sh` passes, and catches a planted import. Comments cite id's files |
| S11 | No parallel work in the port yet. B-0.8 and B-0.9, found in this phase, have their decisions, records and tests |

## Found in this phase

- **B-0.8**, a brush side with no texture points outside its array, by the undefined-behaviour sanitizer on the first map loaded. The sanitized run stops at the same line again if the patch is left out.
- **B-0.9**, MD4 on 64-bit words, by comparing id's checksum with another program's.

## Left for later

- The reference has no network and no player yet. Phase 6 adds scripted clients over loopback, which is also when the state hash starts to cover the game's own part of an entity.
- What retail holds in front of `map_surfaces` (B-0.8) can't be checked without the retail program, which isn't among the data here.
