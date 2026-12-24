<!-- SPDX-License-Identifier: GPL-2.0-or-later -->
<p align="center">
  <a href="https://store.steampowered.com/app/2320/"><img src="https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2320/library_hero.jpg" width="100%" alt="Quake II key art"></a>
  <br>
  <sub><i>Quake II</i> key art: id Software / Bethesda Softworks, shown from <a href="https://store.steampowered.com/app/2320/">Steam</a>.</sub>
</p>

<h1 align="center">SwiftQuake2</h1>

<p align="center">
  <b>A native Swift port of id Software's <i>Quake II</i> (1997) for Apple Silicon Macs</b><br>
  id's 3.19 engine and its four games rewritten in Swift 6.4, with Metal 4, id's own software renderer, PHASE spatial audio and nothing but Apple's frameworks.
</p>

<p align="center">
  <a href="#roadmap-and-progress"><img src="https://img.shields.io/badge/roadmap-9%20of%2020%20phases%20closed-e67e22" alt="Roadmap: 9 of 20 phases closed"></a>
  <a href="https://swift.org"><img src="https://img.shields.io/badge/Swift-6.4%20strict-F05138?logo=swift&amp;logoColor=white" alt="Swift 6.4, strict"></a>
  <a href="https://www.apple.com/macos/"><img src="https://img.shields.io/badge/macOS-27%2C%20Apple%20Silicon-000000?logo=apple&amp;logoColor=white" alt="macOS 27, Apple Silicon"></a>
  <a href="https://developer.apple.com/metal/"><img src="https://img.shields.io/badge/renderers-Metal%204%20%2B%20software-2980b9" alt="Renderers: Metal 4 and software"></a>
  <a href="https://developer.apple.com/documentation/phase"><img src="https://img.shields.io/badge/audio-PHASE-8e44ad" alt="Audio: PHASE"></a>
  <a href="COPYING"><img src="https://img.shields.io/badge/licence-GPL--2.0--or--later-blue" alt="Licence: GPL-2.0-or-later"></a>
</p>

> [!IMPORTANT]
> **You need your own copy of the game.** No game data is included in this repository, and none ever will be.

> [!NOTE]
> **There is nothing to play yet.** The groundwork is done: the checks, a build of id's own C to measure the port against, the console's language, settings, keys, text and math in Swift, the reading of the game's archives and of every map, picture, model, sound and film in them, collision, movement and network messages, a server that sends the same bytes as id's, and the doors, lifts, traps, triggers and items of its maps, and its players with their weapons. The game becomes playable in Phase 16. The whole plan is the design document, [Docs/DesignDoc.html](Docs/DesignDoc.html); download it and open it in a browser.

---

## Contents

1. [At a glance](#at-a-glance)
2. [Current state](#current-state)
3. [Build](#build)
4. [Play](#play)
5. [The history of Quake II](#the-history-of-quake-ii)
6. [How the original engine worked](#how-the-original-engine-worked)
7. [Why port it, and how](#why-port-it-and-how)
8. [Architecture](#architecture)
9. [Where the code comes from](#where-the-code-comes-from)
10. [Roadmap and progress](#roadmap-and-progress)
11. [Asset formats](#asset-formats)
12. [Testing](#testing)
13. [Bugs in id's code](#bugs-in-ids-code)
14. [Tools](#tools)
15. [Repository layout](#repository-layout)
16. [FAQ](#faq)
17. [Credits and licence](#credits-and-licence)

---

## At a glance

| | |
| --- | --- |
| **Version** | 0.1.0 in the Xcode project; 1.0 is the end of Phase 19 |
| **Status** | Phase 0, the foundation, Phase 1, the core runtime, Phase 2, the file system, Phase 3, the game's data, Phase 4, collision and movement, Phase 5, network messages, Phase 6, the server and the game's interface, Phase 7, the world of the native game, Phase 8, its players, and Phase 9, its monsters and saved games, are done. Phase 10, the client, is next |
| **Behaviour target** | *Quake II* 3.19, as in id's GPL source, with the fixes of the retail game's 3.20. What that code really does decides what is right |
| **Games** | *Quake II*, *The Reckoning*, *Ground Zero* and *Capture the Flag*, all before 1.0 |
| **Platform** | macOS 27 on Apple Silicon only (arm64), built with Xcode 27 and Swift 6.4 |
| **Renderers** | Metal 4 by default; id's software renderer in Swift, checked pixel for pixel |
| **Audio** | Apple PHASE, with room reverb and walls that block sound, or id's dry stereo if you prefer |
| **Language rules** | Swift 6 language mode, strict concurrency and memory safety, warnings as errors, no force unwraps, an actor each for the server, client, renderer and audio |
| **Dependencies** | Apple's frameworks and the Swift standard library only; no C in the app; nothing is downloaded |
| **After 1.0** | The 2023 re-release is a line of its own, 2.0 |

---

## Current state

**Working today**

- **The engine package:** sixteen modules in layers that the compiler enforces, each with the strictest settings Swift has. Most are still empty, waiting for their phase.
- **The core runtime:** the console's language with its aliases, macros and scripts, the console variables, the key bindings and the console's line, and beneath them id's text parser, vector math, checksums, clock and random numbers. Each is checked against what id's own C does with the same input, bit for bit where it is a number.
- **The file system:** PAK archives, loose files, game folders and links, searched in id's order. Every file in the archives of *Quake II* and both mission packs comes out as id's own code reads it. What the port writes goes to a folder of its own, never to yours.
- **The game's data:** every map, picture, texture, sky, model, sprite, sound and film in *Quake II* and both mission packs decodes to exactly what id's own loaders read, and the ten music tracks of *Quake II* to within a rounding error of what ffmpeg makes of them. A damaged file is refused with a message and never crashes the game.
- **Collision and movement:** what a shot, a step or a falling body meets in a map, and how a player walks, jumps, swims and slides, to the last bit of id's answer.
- **Network messages:** protocol 34, with every message of the eight retail demos read and written again byte for byte.
- **The server:** maps, players who join, leave and come back, sounds and messages for those who can hear or see them, and each player's view of the world, made side by side on every core. In five scripted games with up to 32 players and a bad line, all of its 21,000 packets are those of id's server.
- **The game's world:** everything in a map that isn't a monster: doors, lifts, trains, buttons, traps, triggers, lasers, items, damage and physics. On all 47 retail maps and in 24 made-up rooms, a scripted player uses, touches and hurts 1,500 things in each, and the game's state stays that of id's, bit for bit.
- **The players:** joining, dying and coming back, the view and its bobbing, all eleven weapons, the scoreboard, the commands, the chat with its flood control, and the rules of deathmatch and co-operative games. In seven scripted games with up to eight players, every packet and everything that the game knows is what id's own game gives, after each of 21,700 steps.
- **The monsters:** all of them, with their senses, hunts, attacks and quarrels, the medic who revives the others, and the bosses. In 125 rounds in an arena, four battles, five retail maps and a journey through the first unit, everything that the game knows is what id's own game gives, bit for bit.
- **Saved games:** a game can be saved anywhere and goes on as if it had never stopped. A file that is damaged, or belongs to another game or a later version, is refused with a message before anything changes.
- **`q2tool assets`:** counts, describes and copies the files of your game from the command line.
- **The app:** a window that says what it will be. It builds for Debug and Release without a warning.
- **The gate:** one script that checks formatting, licences, imports and test coverage, builds everything from nothing, and runs the tests optimised and under the Thread Sanitizer.
- **The reference:** id's own server and game, built for arm64 without a window, a network or a sound card. It loads `base1`, runs it, and writes down a fingerprint of every entity after each frame, the same every time. The same run under the address and undefined-behaviour sanitizers is clean.
- **Test support:** finding and checking your copy of the game, building small files for tests, and reading what the reference recorded.

**Not yet**

- Everything you would see or hear: the picture, the sound and the controls. That is Phases 10 to 16.

---

## Build

You need a Mac with Apple silicon, macOS 27, Xcode 27 with Swift 6.4 and, for the gate, [XcodeGen](https://github.com/yonaskolb/XcodeGen).

Build and test the engine:

```bash
swift test --package-path Engine
```

Or open the project and run the `SwiftQuake2` scheme:

```bash
open SwiftQuake2.xcodeproj
```

Run the whole gate, with every test:

```bash
Scripts/verify.sh --all
```

Without `--all` it runs only the tests that changed since the last phase was committed, and stops if there are none.

---

## Play

Nothing plays yet. When it does, the app will read the folders of your own *Quake II* and never write to them; settings and saved games go to a folder of the app's own.

| Game | Folder | What it must hold |
| --- | --- | --- |
| *Quake II* | `baseq2` | `pak0.pak`, `pak1.pak` and `pak2.pak`: the game updated with its last official patch |
| *The Reckoning* | `xatrix` | `pak0.pak` |
| *Ground Zero* | `rogue` | `pak0.pak` |
| *Capture the Flag* | `ctf` | `pak0.pak` |

Until then, the tests can use your copy. They look in the folder that `SWIFTQUAKE2_DATA` names, or for a folder named `Game2` in any folder above this one:

```bash
SWIFTQUAKE2_DATA="/path/to/quake2" swift test --package-path Engine
```

They check that each archive is the one that was sold. Without data, the tests that need it are skipped, and say so.

---

## The history of Quake II

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Docs/Images/timeline-dark.svg">
  <img src="Docs/Images/timeline-light.svg" alt="Timeline. March 1997: the game code leaves QuakeC. October 1997: a public test. December 1997: Quake II is released. May 1998: The Reckoning. September 1998: Ground Zero. July 1999: the Mac version. December 2001: source under the GPL. June 2019: Quake II RTX. August 2023: the re-release.">
</picture>

### A sequel in name

*Quake II* was meant to be a new series. The team tried names such as *Strogg* and *Lock and Load*, most of the ones they liked were already taken, and the working title stayed.[^wiki] So the sequel to a gothic horror game is a war story: a marine lands on Stroggos, alone, among a race that turns its prisoners into cyborgs. Tim Willits has named *The Guns of Navarone* as the model for its mission against an impossible fortress.[^wiki]

<p align="center">
  <a href="https://store.steampowered.com/app/2320/"><img src="https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2320/ss_8b699b0ffdb585386e3092b31efbd487f9dcf011.600x338.jpg" width="49%" alt="A tank fires from between metal walls under a red sky"></a>
  <a href="https://store.steampowered.com/app/2320/"><img src="https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2320/ss_863a58fb51dbc1d64b05358b61359ad297fe9459.600x338.jpg" width="49%" alt="An armoured Strogg advances through a warehouse of crates"></a>
</p>

<sub>*Quake II* as it is sold today, in the re-release of 2023. Screenshots: id Software / Bethesda Softworks, from [Steam](https://store.steampowered.com/app/2320/).</sub>

Thirteen people made it in about a year, with Kevin Cloud in charge.[^wiki] John Carmack thought the first game had been, as a game, "pretty messed up", and said that they didn't plan on doing that again.[^plan] A public test followed in October 1997, without multiplayer. The game came out on 9 December 1997, with music by Sonic Mayhem and a main theme by Bill Brown and Rob Zombie.[^wiki]

### The end of QuakeC

<a href="https://commons.wikimedia.org/wiki/File:John_Carmack_-_QuakeCon_2008_-_07.jpg"><img align="right" hspace="12" width="230" src="https://thumb.wikimedia.org/wikipedia/commons/thumb/5/50/John_Carmack_-_QuakeCon_2008_-_07.jpg/960px-John_Carmack_-_QuakeCon_2008_-_07.jpg" alt="John Carmack on stage with a microphone"></a>

The rules of the first *Quake* were written in QuakeC, a small language that the engine interpreted. In March 1997 Carmack asked in public whether to drop it and put the game's rules in a native library instead. He expected 5 to 10 percent more speed in full levels, and a real debugger. He listed the price as well: each mod compiled for each system, no protection from harmful code, and a compiler needed to change anything.[^plan]

The library won, and in June the team was still turning finished QuakeC into C.[^plan] The choice is why this port exists in the form it does. A *Quake* or *Quake III* engine can run the rules that came with your copy, because they are bytecode. *Quake II*'s rules are Windows machine code, so a port has to bring its own. Here, all four games become Swift.

<br clear="right">

<sub>Photo: John Carmack at QuakeCon 2008, by [QuakeCon](https://commons.wikimedia.org/wiki/File:John_Carmack_-_QuakeCon_2008_-_07.jpg), [CC BY 2.0](https://creativecommons.org/licenses/by/2.0).</sub>

### The mission packs

| The Reckoning (Xatrix, May 1998) | Ground Zero (Rogue, September 1998) |
| :---: | :---: |
| <a href="https://store.steampowered.com/app/2330/"><img src="https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2330/0000002459.600x338.jpg" width="400" alt="The Reckoning: a Strogg soldier attacks at close range under a burning sky"></a> | <a href="https://store.steampowered.com/app/2340/"><img src="https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/2340/0000002458.600x338.jpg" width="400" alt="Ground Zero: a yellow beam hits a flying machine"></a> |

Both studios copied id's game code and changed it. *Capture the Flag* did the same. That makes four versions of the same 74 files or so, with many of them identical: a puzzle the port solves with [one game and three sets of differences](#architecture).

### The games built on it

The engine was licensed widely. id released its source under the GPL in December 2001, and source ports have kept the game alive since.[^engine] In 2019 Nvidia's *Quake II RTX* lit it with ray tracing, and in August 2023 Nightdive Studios remade it for today's machines.[^wiki]

| SiN (1998) | Kingpin: Life of Crime (1999) | Soldier of Fortune (2000) |
| :---: | :---: | :---: |
| <a href="https://store.steampowered.com/app/1313/"><img src="https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1313/ss_f89e0b8fabc17ade5a8fb6181364420ff8c7f8c1.600x338.jpg" width="270" alt="SiN: sparks fly in a dark blue yard"></a> | <a href="https://store.steampowered.com/app/38430/"><img src="https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/38430/ss_2f4456a093004b6f2f6428c05412e1dbbed2d1c1.600x338.jpg" width="270" alt="Kingpin: two thugs in a hallway"></a> | <a href="https://www.gog.com/en/game/soldier_of_fortune_platinum_edition"><img src="https://images.gog-statics.com/9d5485cd9b60f61150a1c3dd4b42e3054d54545d057e151fb76c0f83efa9e5e7_product_card_v2_mobile_slider_639.jpg" width="270" alt="Soldier of Fortune: an explosion in a dark street"></a> |
| **Daikatana (2000)** | **Anachronox (2001)** | |
| <a href="https://store.steampowered.com/app/242980/"><img src="https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/242980/ss_e85e7fbb0ad5453dc92f63d7485a6c3efa635d62.600x338.jpg" width="270" alt="Daikatana: skeletons and spiders in a torchlit hall"></a> | <a href="https://store.steampowered.com/app/242940/"><img src="https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/242940/ss_3515f2352982a290f148490a9c36b5b46c4632e2.600x338.jpg" width="270" alt="Anachronox: travellers beside a glowing jump gate"></a> | |

Raven's *Heretic II* is another, and Valve built *Half-Life* on it for a while before settling on its own version of the first *Quake* engine.[^wiki] Each picture links to its source; they are all listed under [picture credits](#picture-credits).

---

## How the original engine worked

```mermaid
flowchart LR
    subgraph EXE["quake2.exe"]
        SV["Server<br/>10 frames a second"]
        CL["Client<br/>prediction, effects, HUD, menus"]
        SV <-->|"packets, or loopback"| CL
    end
    GAME["gamex86.dll<br/>the game's rules"]
    GL["ref_gl.dll<br/>OpenGL"]
    SOFT["ref_soft.dll<br/>software"]
    SV <-->|"two tables of functions"| GAME
    CL --> GL
    CL --> SOFT
    style GAME fill:#b4530a,color:#fff
```

### One program and three libraries

*Quake II* swaps its large parts while it runs. The game's rules, the OpenGL renderer and the software renderer are each a library that the program loads when it needs it, through a table of functions. A mod replaces one file. Choosing another renderer in the menu unloads one library and loads the other.

### A server that thinks ten times a second

Even alone, you play a network game: a server and a client share one program. The server moves the world 10 times a second. Your screen would stutter at that rate, so the client draws everything in between the last two frames it was sent, and predicts your own movement with the same code the server uses.

### Network: send what changed

Packets may be lost, and *Quake II* doesn't ask for them again, apart from the few messages that must arrive. The server keeps the last 16 frames it built for each player. A new frame holds only what differs from the newest one the player has confirmed; a player who has fallen too far behind gets everything. Things that can't be seen from where you stand aren't sent at all, and a sound you couldn't hear is left out too.

### Two renderers, one picture

- **The software renderer** draws in 256 colours. It combines each wall's texture with its light once, keeps the result in a cache, and draws the screen in horizontal spans so that no pixel of a wall is painted twice. Glass and water look up every mix of two colours in a table made in advance.
- **The OpenGL renderer** lets the graphics card combine them, and adds coloured light: a level's lamps were traced through its rooms beforehand, light bouncing from walls included.[^engine]

Fabien Sanglard's [review of the source](https://fabiensanglard.net/quake2/) is the best tour of both.

---

## Why port it, and how

id's 3.19 is a 32-bit program for Windows and Linux PCs of its time. [Yamagi Quake II](https://www.yamagi.org/quake2/) keeps it running today, on the Mac too, and is excellent. SwiftQuake2 asks another question: what does id's engine look like as a native Mac program in modern Swift, with nothing borrowed but the behaviour?

1. **id's source decides what is right.** The port is compared with the real output of id's released code. State, network messages and the software renderer's pixels have to match bit for bit.
2. **One language, one platform.** Swift 6.4 in strict mode and Apple's frameworks. Every owner of state is an actor, and parallel work must give the same answer as serial work.
3. **All of it native.** With no bytecode to run, all four games are ported, each checked against id's C.
4. **Fix what was broken.** id's bugs are fixed as they are found, one decision at a time, [in writing](Docs/id-bugs.md). A security hole is always closed.
5. **Prove it, phase by phase.** Twenty gated phases. A phase closes only when its tests pass and its audit is clean.

| | Quake II 3.19 | SwiftQuake2 |
| --- | --- | --- |
| Language | C, with x86 assembly | Swift 6.4, strict; Metal Shading Language on the GPU |
| Processor | 32-bit x86 | 64-bit arm64 only |
| Graphics | OpenGL 1.1, or 8-bit software | Metal 4, or the same 8-bit software renderer shown through Metal |
| Audio | A software mixer | Apple PHASE, spatial, with reverb and occlusion; a classic stereo mode |
| Music | CD audio | The music tracks from disk, decoded in Swift |
| Game code | A native library for each game | Swift modules inside the app |
| Threads | One | An actor each for the server, client, renderer and audio, and parallel stages inside a frame |
| Networking | IPv4 and IPX, protocol 34 | IPv4 and IPv6, protocol 34: it plays with the original |
| Saved games | Memory copied to disk | A versioned format of the port's own |

---

## Architecture

The engine is one Swift package of sixteen modules, plus the app and `q2tool`. Nothing depends upward, and the compiler enforces it: a module can import only what [`Engine/Package.swift`](Engine/Package.swift) works out for its layer.

```mermaid
flowchart TB
    subgraph APPS["Apps"]
        APP["SwiftQuake2<br/>SwiftUI launcher, AppKit game view"]
        TOOL["q2tool<br/>inspection, dedicated server, demos"]
    end
    subgraph BACKENDS["Backends"]
        METAL["Quake2MetalRenderer<br/>Metal 4, MSL shaders"]
        SOFTWARE["Quake2SoftwareRenderer<br/>id's 8-bit span renderer"]
        AUDIO["Quake2Audio<br/>id's sound rules, PHASE output"]
    end
    HOST["Quake2Host<br/>events, clock, frame order, choice of game"]
    subgraph PLAY["Play"]
        CLIENT["Quake2Client<br/>prediction, effects, HUD,<br/>menus, console, demos"]
        SERVER["Quake2Server<br/>world, clients, frames, saves"]
    end
    subgraph MODULES["Game modules"]
        XATRIX["Quake2Reckoning"]
        ROGUE["Quake2GroundZero"]
        CTF["Quake2CTF"]
    end
    GAME["Quake2Game<br/>the base game's rules"]
    subgraph RUNTIME["Runtime"]
        COLL["Quake2Collision<br/>traces, visibility, movement"]
        NET["Quake2Networking<br/>messages, deltas, net channel"]
    end
    subgraph DATA["Data"]
        ASSETS["Quake2Assets<br/>BSP38, MD2, SP2, WAL, PCX,<br/>TGA, WAV, CIN, Ogg Vorbis"]
        FS["Quake2FileSystem<br/>PAK archives, search path"]
    end
    subgraph CORE["Core"]
        CMD["Quake2Commands<br/>commands, variables, key bindings"]
        FOUND["Quake2Foundation<br/>binary reading, maths, text, checksums"]
    end
    PAK[("Your baseq2<br/>pak0 to pak2")]

    APPS --> BACKENDS --> HOST --> PLAY --> GAME
    HOST --> MODULES --> GAME
    GAME --> RUNTIME --> DATA --> CORE
    FS --> PAK

    style GAME fill:#b4530a,color:#fff
    style XATRIX fill:#b4530a,color:#fff
    style ROGUE fill:#b4530a,color:#fff
    style CTF fill:#b4530a,color:#fff
```

- **One game, extended.** `Quake2Game` holds the base game's rules and has named places to extend them: what can spawn, the items, the weapons, the monsters. Each of the other three modules supplies only what it does differently.
- **The engine never sees a game's insides.** The server and a game talk through two protocols, the Swift form of id's two tables of functions.
- **Two renderers behind one protocol.** The client describes a scene; either renderer draws it. In tests a recorder takes their place, so a demo can be played with no screen.

### Threads

A server frame runs the game over one array of entities, in order, and id's results depend on that order. So the port never splits a game frame. It splits everything around it: the server, the client, the renderer and the sound are an actor each, and work such as building each player's frame, preparing a scene or loading a level runs on every core.

One rule covers all of it: no result may depend on scheduling. `com_parallel 0` runs everything in order, and the tests require the same bytes either way.

### One frame

```mermaid
sequenceDiagram
    autonumber
    participant H as Host
    participant CL as ClientActor
    participant SV as ServerActor
    participant G as Game module
    participant R as RenderActor
    participant S as AudioActor
    H->>CL: keys, mouse, window events
    CL->>SV: user command (loopback)
    SV->>G: run the frame, 10 a second
    G-->>SV: entities and player states
    SV-->>CL: each player's frame, built on all cores
    CL->>CL: predict, draw between frames, add effects
    CL->>R: one immutable scene, with HUD and menus
    CL->>S: sound commands
    R-->>H: present (Metal 4 or software)
```

### Apple frameworks in place of id's

| Need | 3.19 used | SwiftQuake2 uses |
| --- | --- | --- |
| App, windows | Win32, X11 | SwiftUI scenes, an AppKit game view |
| Rendering | OpenGL 1.1, DirectDraw, GDI | Metal 4 |
| Audio | A software mixer into DirectSound | PHASE |
| Networking | Winsock | Darwin's BSD sockets |
| Input | Win32 messages, DirectInput | `NSEvent`, `GCMouse` |
| Time | `timeGetTime` | `ContinuousClock` |
| Logging | The console | The console, `os.Logger`, and signposts for Instruments |

---

## Where the code comes from

Every module ports a part of id's GPL source, with comments that cite the id file each behaviour comes from.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Docs/Images/source-dark.svg">
  <img src="Docs/Images/source-light.svg" alt="Bar charts of the C to port. The engine has 66,622 lines: client 24,689, software renderer 16,441, OpenGL renderer 10,468, common code 9,085, server 5,939. The four games have 203,691: Ground Zero 71,761, The Reckoning 54,594, Quake II 46,874, Capture the Flag 30,462.">
</picture>

| Module | Ports id's | Phase |
| --- | --- | :---: |
| `Quake2Foundation` | `q_shared.c`, `crc.c`, `md4.c` | 1 |
| `Quake2Commands` | `cmd.c`, `cvar.c`, `keys.c` | 1 |
| `Quake2FileSystem` | `files.c` | 2 |
| `Quake2Assets` | `qfiles.h`, `snd_mem.c`, and the loaders in the renderers | 3 |
| `Quake2Collision` | `cmodel.c`, `pmove.c` | 4 |
| `Quake2Networking` | The messages of `common.c`, `net_chan.c` | 5 |
| `Quake2Server` | `sv_*.c` | 6 |
| `Quake2Game` | `game`: `g_*.c`, `p_*.c`, `m_*.c` | 7–9 |
| `Quake2Client` | `cl_*.c`, `console.c`, `menu.c`, `qmenu.c` | 10 |
| `Quake2SoftwareRenderer` | `ref_soft`: `r_*.c` | 11 |
| `Quake2MetalRenderer` | `ref_gl`: `gl_*.c` | 12–14 |
| `Quake2Audio` | `snd_dma.c` | 15 |
| `Quake2Host` | The frame and start-up of `common.c` | 16 |
| `Quake2Reckoning`, `Quake2GroundZero`, `Quake2CTF` | What differs in each pack's game | 19 |

No code from Yamagi Quake II or any other port is used. It is read only where id's source has no answer, such as IPv6 and music files.

---

## Roadmap and progress

Twenty phases, 0 to 19. Each is split into chunks, each chunk has its tests, and a phase closes only when its gate passes and its audit is written.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Docs/Images/roadmap-dark.svg">
  <img src="Docs/Images/roadmap-light.svg" alt="Bar chart of the twenty phases. Phases 0 to 8 are complete and the others have not started.">
</picture>

```mermaid
flowchart LR
    P0["0 Project<br/>foundation"]:::done --> P1["1 Core<br/>runtime"]:::done
    P1 --> P2["2 Files<br/>and PAK"]:::done --> P3["3 Game<br/>data"]:::done --> P4["4 Collision,<br/>movement"]:::done
    P1 --> P5["5 Network<br/>messages"]:::done
    P4 --> P6["6 Server"]:::done
    P5 --> P6
    P6 --> P7["7 Game:<br/>world"]:::done --> P8["8 Game:<br/>player"]:::done --> P9["9 Game:<br/>monsters"]:::done
    P6 --> P10["10 Client,<br/>demos"]:::next
    P10 --> P11["11 Software<br/>renderer"]
    P10 --> P12["12 Metal:<br/>2D"] --> P13["13 Metal:<br/>world"] --> P14["14 Metal:<br/>models"]
    P10 --> P15["15 PHASE<br/>audio"]
    P9 --> P16["16 Playable<br/>game"]
    P11 --> P16
    P14 --> P16
    P15 --> P16
    P16 --> P17["17 Multi-<br/>player"] --> P19["19 Mission packs,<br/>CTF, release"]
    P16 --> P18["18 Player<br/>experience"] --> P19
    classDef done fill:#3f6b35,color:#fff,stroke:#2c4d25
    classDef next fill:#b4530a,color:#fff,stroke:#7d3a07
```

The client and the renderers don't have to wait for the game's rules: they can be built and tested on the demos that came with *Quake II*.

---

## Asset formats

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Docs/Images/data-dark.svg">
  <img src="Docs/Images/data-light.svg" alt="Bar chart of the base game's files by kind: 2,188 textures, 546 sounds, 383 PCX pictures, 119 models, 60 TGA skies, 47 maps, 8 sprites and 2 demos.">
</picture>

| Format | Holds | Notes |
| --- | --- | --- |
| PAK | Everything | An archive with no compression. A file in a later archive replaces the same file in an earlier one |
| BSP38 | Maps | 19 sections: geometry, light, visibility, areas and the text that places every entity |
| MD2 | Models | Every frame stored whole, positions in 8 bits. The soldier has 475 frames |
| SP2 | Sprites | A list of pictures, with their centres |
| WAL | Textures | 8-bit, with four sizes in one file |
| PCX, TGA | Pictures and skies | The game's palette is inside a PCX |
| WAV | Sounds | Mono, nearly all at 22,050 Hz in 16 bits |
| CIN | Films | Huffman-coded frames with their sound |
| DM2 | Demos | The packets a client received. The retail demos use protocols 26, 32 and 34 |
| Ogg Vorbis | Music | Today's stand-in for the CD |

---

## Testing

"It looks right" isn't enough for a game people know by heart. id's own C is compiled and run, what it does is recorded, and the port has to do the same.

```mermaid
flowchart LR
    ID["id's C files"] --> REF["Reference build<br/>arm64, no window"]
    DATA[("Your game data")] --> REF
    REF --> CAP["Captures<br/>kept beside the tests"]
    PORT["SwiftQuake2"] --> TEST{"The same,<br/>bit for bit?"}
    CAP --> TEST
    style PORT fill:#b4530a,color:#fff
```

- **The reference** is built by [`Reference/build.py`](Reference/build.py) from id's released source, with as few patches as it takes. [DIFFERENCES.md](Reference/DIFFERENCES.md) lists everything about it that isn't what a player ran in 1998.
- **The captures** are kept in this repository, so the tests need neither the reference nor a C compiler. `Scripts/parity.sh` rebuilds the reference and checks that every capture still comes out byte for byte: twice in the normal build, and once under the sanitizers.
- **Retail data** is never replaced by a guess. The tests that need it check the archives first, and are reported as skipped when there are none.

| Layer | What it proves | Tag |
| --- | --- | --- |
| Unit | One type's contract, against bytes built in the test | — |
| Fixture | Behaviour against the captures | `.parity` |
| Retail | Every asset in your archives decodes, and the facts match measured values | `.retailData` |
| Render parity | The software renderer exactly, Metal's scenes within a small stated tolerance | `.gpu` |
| App | The built app, the launcher, choosing your data | The Xcode scheme |

### The gate

`Scripts/verify.sh` has to pass before a phase closes. It lints, checks licences, imports and test coverage, and that the Xcode project is current; builds Debug and Release from nothing without a warning; then runs the phase's tests optimised under Metal's validation, again under the Thread Sanitizer, and the app's own. A written audit follows, such as [the one for Phase 9](Docs/audit-phase9.md).

---

## Bugs in id's code

Reading and running a 1997 engine turns up bugs. Each one is written down in [Docs/id-bugs.md](Docs/id-bugs.md) with where it is, whether the game ever reaches it, what was decided and which test holds it. The first hundred and fifty-three (two turned out to be our own mistakes) range from a server that can be made to send its own memory or its password, to two aliases that freeze the game, to a brush with no texture whose surface is read from outside an array: 100 of the 104 retail maps have those.

---

## Tools

| Command | What it does |
| --- | --- |
| `swift test --package-path Engine` | Runs the engine's tests |
| `swift run --package-path Engine q2tool assets census --data FOLDER` | Decodes every file of your game and counts them. `inspect` describes files, and `extract` copies them to another folder |
| `Scripts/verify.sh` | The gate. `--since REV` tests what changed since a commit; `--all` runs every test |
| `Scripts/parity.sh` | Rebuilds the reference and checks every capture. `--phase N` checks one phase's; `--update` records them again; `--skip-build` uses the reference as it stands |
| `Scripts/phase-tests.sh` | Lists the tests that belong to the current phase |
| `Scripts/check-imports.sh` | Fails if a file imports anything but Apple's frameworks and the port's own modules |
| `Scripts/check-test-targets.sh` | Fails if code has no tests, or a run would leave tests out |
| `Scripts/readme-figures.py` | Draws the charts on this page |
| `xcodegen generate` | Makes the Xcode project again from `project.yml` |

`Scripts/parity.sh` needs id's [released source](https://github.com/id-Software/Quake-2) in a folder named `Quake-2` beside this one, or inside the folder that `QUAKE2_SOURCE` names, and your game data.

---

## Repository layout

| Path | Contents |
| --- | --- |
| [`App`](App), [`AppTests`](AppTests) | The Mac app and its tests |
| [`Engine/Package.swift`](Engine/Package.swift) | The Swift package: every module, its strict settings and its layer |
| [`Engine/Sources`](Engine/Sources) | The sixteen engine modules, one folder each, and `q2tool` |
| [`Engine/Tests`](Engine/Tests) | The test suites, the captures beside them, and `Quake2TestSupport` |
| [`Reference`](Reference) | Builds id's C: the patches, the programs that record what it does, and [DIFFERENCES.md](Reference/DIFFERENCES.md) |
| [`Scripts`](Scripts) | The gate and the checks every phase has to pass |
| [`Docs`](Docs) | The design document, the list of id's bugs, the phase audits and this page's charts |
| [`project.yml`](project.yml) | The source of `SwiftQuake2.xcodeproj` |

---

## FAQ

**Can I play it?**
Not yet. The first playable version is Phase 16.

**Does it come with Quake II?**
No. You need your own copy.

**Will my mods work?**
Mods that change only data, such as maps, models and sounds, will. Mods with code of their own are Windows or Linux libraries, which this port can't run.

**Will it load my old saved games?**
No. id's saves are copies of the game's memory, down to the addresses in its own library. The port has a format of its own.

**Will I be able to play online?**
Yes, from Phase 17, with *Quake II* servers and players of protocol 34, over IPv4 or IPv6.

**What about the 2023 re-release?**
It is a different game in many places, with its own network protocol. It is planned as version 2.0, after the classic game is finished.

**Why not use Yamagi Quake II?**
If you want to play today, do: it is excellent. SwiftQuake2 is for a Mac-native engine in modern Swift.

**What about Intel Macs, iPhone or iPad?**
They aren't planned for version 1.0. Neither are game controllers: it is mouse and keyboard.

---

## Credits and licence

SwiftQuake2 is free software under the GPL, version 2 or later, like the source it is ported from. See [`COPYING`](COPYING) and [`NOTICE`](NOTICE). Neither the source nor the app holds any of the game's data.

*Quake II* is a trademark of id Software LLC. SwiftQuake2 is not affiliated with or endorsed by id Software, Bethesda or ZeniMax.

- **id Software**, for *Quake II* and for releasing its source.
- **Xatrix Entertainment and Rogue Entertainment**, for the mission packs.
- **The [Yamagi Quake II](https://www.yamagi.org/quake2/) project**, for keeping the game alive. None of its code is part of the port.
- The design follows two sister projects: [SwiftQuake3](https://github.com/Jenavieve-Rose/SwiftQuake3) and [SwiftF.A.K.K.²](https://github.com/Jenavieve-Rose/SwiftF.A.K.K.2).

### Picture credits

The pictures of games are the property of their owners. They are shown from the pages below, aren't covered by this project's licence, and no copies are kept in this repository.

| Picture | Owner or author | Source |
| --- | --- | --- |
| Quake II, its key art and mission packs | id Software / Bethesda Softworks | [Steam](https://store.steampowered.com/app/2320/), [Steam](https://store.steampowered.com/app/2330/), [Steam](https://store.steampowered.com/app/2340/) |
| SiN | Ritual Entertainment | [Steam](https://store.steampowered.com/app/1313/) |
| Kingpin: Life of Crime | Xatrix Entertainment / Interplay | [Steam](https://store.steampowered.com/app/38430/) |
| Soldier of Fortune | Raven Software / Activision | [GOG](https://www.gog.com/en/game/soldier_of_fortune_platinum_edition) |
| Daikatana and Anachronox | Ion Storm / Eidos | [Steam](https://store.steampowered.com/app/242980/), [Steam](https://store.steampowered.com/app/242940/) |
| John Carmack, 2008 | QuakeCon, [CC BY 2.0](https://creativecommons.org/licenses/by/2.0) | [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:John_Carmack_-_QuakeCon_2008_-_07.jpg) |

The charts in `Docs/Images` are drawn by [`readme-figures.py`](Scripts/readme-figures.py) from the project's own figures and the sources below. The flowcharts are Mermaid, which GitHub draws.

[^plan]: John Carmack, [.plan files, 1997](https://fabiensanglard.net/fd_proxy/doom3/pdfs/johnc-plan_1997.pdf): 13 and 18 March, 19 June, 19 October.
[^wiki]: Wikipedia, [Quake II](https://en.wikipedia.org/wiki/Quake_II).
[^engine]: Wikipedia, [Quake II engine](https://en.wikipedia.org/wiki/Quake_II_engine).
