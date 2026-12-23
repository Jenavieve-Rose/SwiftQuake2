# Audit: Phase 3, game data

22 December 2026, on an Apple Silicon Mac with macOS 27.3, Xcode 27.3 and Swift 6.4.3.

## Gate

| Check | Result |
| --- | --- |
| `Scripts/verify.sh` | Passed: Debug and Release from nothing, the phase's tests optimised and again under the Thread Sanitizer, and the app's own |
| `Scripts/parity.sh --phase 3`, twice | Passed: five captures, each the same in three runs (two normal, one under the sanitizers) and the same both times |
| `Scripts/parity.sh`, every phase | Passed: all 19 captures. It was run in full because this phase changed how the reference is built |
| Every retail asset decodes and matches the reference | Yes: 104 maps, 767 PCX, 4,372 WAL and 114 TGA pictures, 219 models, 10 sprites, 730 sounds and 26 films |

The phase has 60 tests. The 128 engine tests of earlier phases were run again and pass, because `MD4.swift` and `BinaryReader.swift` were made faster.

The tests were tried on copies of the code with one deliberate mistake each. Of 24, one didn't compile and was tried again in another form, and 17 were caught at once. Four make no difference to the result: the file is refused one step later. Three showed gaps: nothing tested 33 skins in a file long enough for them, a film's frame with too many pixels, or a music page that wrongly claims to go on with a packet. Tests now do, and catch them.

One mistake is still not noticed: in stereo music, a channel with detail whose partner has none must be read all the same (section 4.3.3 of the specification). The code follows the specification, but the five retail tracks that were tried decode the same without it, so no test holds it.

## Tests

| Id | Result |
| --- | --- |
| T3.1, T3.2 | `RetailMapTests`: the counts of `base1` and `q2dm1`, and all 104 maps, each with the counts and checksum of id's `cmodel.c`. Writing a map's records out again gives the file's own bytes |
| T3.3 | `RetailDecodingTests`: every PCX, WAL and TGA file, in one SHA-256 sum for each kind and archive. The colour table is one of the PCX files |
| T3.4 | `RetailDecodingTests`: every MD2 model and SP2 sprite, whole |
| T3.5 | `RetailDecodingTests`: every WAV sound's rate, loop and samples |
| T3.6 | `RetailCinematicTests`: all 26 films. The optimised build compares every frame, and the Debug build the first two seconds of each |
| T3.7 | `RetailMusicTests`: the ten tracks of *Quake II* against ffmpeg. The lengths are exact. The largest difference in the track that was measured on its own is 0.0000005, and the limit is 0.00003. The optimised build compares whole tracks, and the Debug build 15 seconds |
| T3.8 | `HostileInputTests`: each decoder with files cut short, random bytes, and the largest and smallest numbers all over the header. A music file's check values are repaired after the damage, so that it reaches the decoder. `VorbisTests` adds 400 damaged tracks |

## Phase items

| Id | Result |
| --- | --- |
| A3.1 | Files are read only through `BinaryReader`, which checks every range. Every place that sets memory aside was read again: each has a size that the file's own length, a fixed limit or a block's size bounds. Codebooks may have 4 million values together |
| A3.2 | Maps, pictures, models, sprites and sounds are values that hold copies of what they need. A film and a music track keep their packed file on purpose, because they are unpacked while they play; they are `Sendable` values too |
| A3.3 | `RetailDecodingTests` decodes every retail file with `com_parallel` 0 and 1 and compares the results, and `LibraryTests` does so for missing and damaged files |

## Standard audit

| Id | Result |
| --- | --- |
| S1 | Swift 6 mode, Debug and Release built from nothing with no warning |
| S2 | `swift format lint --strict` reports nothing |
| S3 | None of the listed escapes, and no `unsafe` expression |
| S4 | No C idioms: flags are option sets, records are types, and there are no globals |
| S5 | Every declaration has its comment, private ones and test helpers included; test functions are named by their titles |
| S6 | The longest new file has 250 lines |
| S7 | Every decoder throws `MalformedDataError`, which names the file, part, byte and reason. `AssetLibrary` turns it into an answer, so no damaged file ends the game |
| S8 | Limits, damaged data and refused files are tested. The deferred-test ledger is empty |
| S9 | `verify.sh` checks the licence lines. The captures hold counts, names, sizes and SHA-256 sums, and nothing of the files themselves. `two-tones.ogg` is the project's own: half a second of two tones |
| S10 | `check-imports.sh` passes. Comments cite id's files, and the Ogg and Vorbis specifications for the music (Q-3) |
| S11 | Decoding many files at once gives the same results and order as one at a time. B-3.1 to B-3.12 are recorded in `id-bugs.md` with their decisions and tests |

## Found in this phase

Twelve bugs, B-3.1 to B-3.12, listed in [id-bugs.md](id-bugs.md) and all decided by the owner. The security holes among them are closed with no switch. The reference keeps id's behaviour for all twelve; its captures read only the retail files, none of which has a fault.

The retail game couldn't be checked (D-20): no Windows copy of *Quake II* was found on this Mac.

`q2tool assets census` decodes every file that the three games can open, films and music included, and reports no fault.

## A second opinion on the music decoder

ffmpeg's own Vorbis encoder made the test file `two-tones.ogg`. On that file ffmpeg's decoder gives another right channel than the port. The decoder of macOS agrees with the port in both channels, to within 0.0000002, so the test holds the port's result. On the retail music, which another encoder made, ffmpeg and the port agree.

## Differences from id's code that aren't bugs

- A damaged file is refused whole. id's loaders used what they could read, or ended the game.
- A film whose pixels follow a colour that nothing follows, or always the same one, is read as id's code reads it: the next pixel is 0. No retail film has one.
- Vorbis floors of type 0 are refused. No encoder has made them since 2001.
- Music has one or two channels.

## Left for later

- B-1.14's check is done: no retail map has a letter outside ASCII in its entity text.
- B-0.8: Phase 4, with the clip map.
- The renderers bring sky names, the crosshair and players' skins (Phases 11 to 14), and the client the layout of the status bar (Phase 10).
