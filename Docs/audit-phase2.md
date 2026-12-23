# Audit: Phase 2, file system and PAK

22 December 2026, on an Apple Silicon Mac with macOS 27.3, Xcode 27.3 and Swift 6.4.3.

## Gate

| Check | Result |
| --- | --- |
| `Scripts/verify.sh` | Passed: Debug and Release from nothing, the phase's tests optimised and again under the Thread Sanitizer, and the app's own |
| `Scripts/parity.sh --phase 2`, twice | Passed: three captures, each the same in three runs (two normal, one under the sanitizers) and the same both times |
| `Scripts/parity.sh`, every phase | Passed: all 14 captures. It was run in full because this phase changed the reference's platform layer |
| The retail census matches 3.3 | Yes: 3,386 names in `baseq2`, 202 of them in more than one archive, and 832 and 1,983 files in the mission packs' |

The phase has 54 tests. The engine tests of earlier phases weren't run again: their code didn't change, apart from one function added to `Latin1.swift`.

The tests were tried on copies of the code with one deliberate mistake each. Of eighteen, sixteen were caught, one of them because the tests never ended. One makes no difference: it says the same thing in another way. The last showed that no test noticed a folder being made on the far side of a symbolic link. A test now does, and catches it.

## Tests

| Id | Result |
| --- | --- |
| T2.1 | `PAKArchiveTests`: archives cut short, directories and entries outside the file, too many files, shared bytes and odd names. Random damage gives an error or an archive, never a crash |
| T2.2 | `FileSystemTraceTests` gives the same traces as id's `files.c` and `glob.c` for the scripts `search` and `patterns`. `RetailMountTests` finds the same bytes as id's code for every name in the retail archives, in the base game and both packs |
| T2.3 | `RetailMountTests` holds the numbers of 3.3 |
| T2.4 | `WritableLocationTests`: hostile names for every kind of file, hostile downloads, and symbolic links to files and to folders |
| T2.5 | `StagedLoadingTests` on made archives, `RetailMountTests` on every retail file, and `StageExecutionTests` for the order and the errors |

## Phase items

| Id | Result |
| --- | --- |
| A2.1 | `WritableLocation` is the only code that opens a file for writing, and it refuses to start in, at or around a data folder, whatever the case of the letters and through links. A file is written only by a `WritablePath`, which can't hold an unsafe name |
| A2.2 | Names from anywhere go through `GameFileSystem.file(named:)`, whose places on the disk come from `DataFolder` and `FileLink`. Both refuse what leaves the game's folders. `dir` and the file lists go the same way. Names inside an archive never become paths |

## Standard audit

| Id | Result |
| --- | --- |
| S1 | Swift 6 mode, Debug and Release built from nothing with no warning |
| S2 | `swift format lint --strict` reports nothing |
| S3 | None of the listed escapes, and no `unsafe` expression |
| S4 | No C idioms: games, archives, links, patterns, places and errors are types, and there are no globals |
| S5 | Every declaration has its comment, private ones and test helpers included; test functions are named by their titles |
| S6 | The longest new file has 208 lines |
| S7 | `PAKArchive` checks every range before it is read, and names the file, section, offset and reason |
| S8 | Limits, damaged data and refused names are tested. The deferred-test ledger is empty |
| S9 | `verify.sh` checks the licence lines. The capture `mount` holds a count, a size and one SHA-256 sum for each game, and nothing of the files themselves |
| S10 | `check-imports.sh` passes; Apple's `System` framework joined its list. Comments cite id's files. One names Yamagi, for the music files, where id's code has no answer (Q-3) |
| S11 | Reading many files at once gives the same bytes, order and first error as one at a time. B-2.1 to B-2.11 are recorded in `id-bugs.md` with their decisions and tests |

## Found in this phase

Eleven bugs, B-2.1 to B-2.11, listed in [id-bugs.md](id-bugs.md) and all decided by the owner. The security holes among them, B-2.1 to B-2.4, are closed with no switch. The reference keeps id's behaviour for all eleven, and its captures stay clear of them.

The retail game couldn't be checked (D-20): CrossOver is installed, but no Windows copy of *Quake II* was found in its bottles or beside the data.

## Differences from id's code that aren't bugs

- Written files have a folder of their own instead of the player's data folder. In the search path it comes after the game's archives and before its loose files, so a file that was written is found again.
- Patterns ignore the case of letters, as on Windows. `linux/glob.c` doesn't.
- File lists are in the order of their names' bytes. id's came in the order of the disk.
- A backslash separates folders, as on Windows. Inside an archive it is only a character: *Ground Zero* has a texture with one in its name.
- A name with `..` that stays inside the data folder still works, because *Quake II*'s own archives and models have such names.

## Left for later

- B-2.2 and B-2.3: Phases 10 and 17 bring the commands and downloads that write through `WritablePath`.
- B-2.10: Phase 10 brings the menus that ask which game is on.
