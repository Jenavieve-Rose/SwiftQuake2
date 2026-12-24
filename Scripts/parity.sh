#!/bin/zsh
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Build the reference from id's C and check that the captures in the repository are what it still gives.
#
#     Scripts/parity.sh [--phase N] [--update] [--skip-build]
#
# --phase N   Check only phase N's captures. Without it, every phase's captures are checked.
# --update    Write the captures into the test targets instead of comparing them.
# --skip-build  Use the reference as it was last built, so that several phases can be checked side by side.
#
# Each capture is made twice by the plain build, and once by the build with the address and
# undefined-behaviour sanitizers. All three must be the same, byte for byte. The Swift tests compare the port
# with the captures; they need neither the reference nor id's source.
#
# QUAKE2_SOURCE names the folder that holds Quake-2, and SWIFTQUAKE2_DATA the one that holds baseq2. The
# defaults are the folder above the project and its Game2 folder.
set -euo pipefail
cd "${0:A:h}/.."

only_phase=''
update=false
build=true
while (( $# )); do
    case $1 in
        --phase) [[ ${2:-} == <-> ]] || { print -u2 "parity.sh: --phase needs a number"; exit 2 }
                 only_phase=$2; shift 2 ;;
        --update) update=true; shift ;;
        --skip-build) build=false; shift ;;
        *) print -u2 "parity.sh: unknown argument $1"; exit 2 ;;
    esac
done

root=$PWD
data=${SWIFTQUAKE2_DATA:-$root/../Game2}
[[ -d $data/baseq2 ]] || { print -u2 "parity.sh: no game data at $data; set SWIFTQUAKE2_DATA"; exit 1 }
if $build; then Reference/build.py; fi

# The reference sees id's archives and nothing else that is in the player's folder.
staged=$root/Reference/build/data
if $build; then
    mkdir -p $staged/{baseq2,xatrix,rogue}
    for archive in baseq2/pak0 baseq2/pak1 baseq2/pak2 xatrix/pak0 rogue/pak0; do
        ln -sfn ${data:A}/$archive.pak $staged/$archive.pak
    done
    for game in baseq2 xatrix rogue; do ln -sfn ${data:A}/$game/video $staged/$game/video; done
fi

# Game libraries are loaded beside the program, each with its own copy of id's shared code. That is how retail
# works too, so the sanitizer's check for a name defined twice is off.
export ASAN_OPTIONS=detect_odr_violation=0

captures=$root/Reference/build/captures
mkdir -p $captures
checked=0

# Captures don't depend on each other either: this many are made and checked at a time.
at_once=5
checking=()

# finish: waits for the oldest capture that is still being checked, and ends the script if it failed.
finish() {
    wait $checking[1] || { print -u2 'parity.sh: FAILED: see above'; exit 1 }
    shift checking
}

# capture PHASE FIXTURE PROGRAM ARGUMENTS...: starts the check of one capture beside the others.
capture() {
    [[ -z $only_phase || $only_phase == $1 ]] || return 0
    (( $#checking < at_once )) || finish
    check "$@" &
    checking+=($!)
    (( checked += 1 ))
}

# check PHASE FIXTURE PROGRAM ARGUMENTS...: makes one capture three times and checks it. The word LIBRARY
# in the arguments stands for the base game's library from the same build as the program, and SCRIPTED for the
# scripted game's.
check() {
    local phase=$1 fixture=$2 program=$3
    shift 3
    local name=$phase-${fixture:t:r} run variant
    local processes=()
    # The three runs don't depend on each other, so they go side by side.
    for run in first second sanitized; do
        variant=plain
        [[ $run == sanitized ]] && variant=sanitized
        local build=$root/Reference/build/$variant
        local library=("${@/#%LIBRARY/$build/game-base.dylib}")
        library=("${library[@]/#%SCRIPTED/$build/game-scripted.dylib}")
        $build/$program "${library[@]}" \
            > $captures/$name.$run.tsv 2> $captures/$name.$run.log &
        processes+=($!)
    done
    for run in first second sanitized; do
        if ! wait $processes[1]; then
            tail -20 $captures/$name.$run.log >&2
            print -u2 "parity.sh: $name: the $run run failed"
            return 1
        fi
        shift processes
        cmp $captures/$name.first.tsv $captures/$name.$run.tsv
    done
    if $update; then
        mkdir -p ${fixture:h}
        cp $captures/$name.first.tsv $fixture
        print "parity.sh: $name: written"
    else
        cmp $fixture $captures/$name.first.tsv
        print "parity.sh: $name: matches"
    fi
}

capture 0 Engine/Tests/Quake2TestSupportTests/Fixtures/reference-server-base1.tsv \
    refserver $staged LIBRARY base1 100

capture 0 Engine/Tests/Quake2TestSupportTests/Fixtures/reference-checksums.tsv refverbs checksums

foundation=Engine/Tests/Quake2FoundationTests/Fixtures
console=Engine/Tests/Quake2CommandsTests/Fixtures
capture 1 $foundation/reference-checksums.tsv refverbs checksums
capture 1 $foundation/reference-movement-checks.tsv refverbs movement-checks
capture 1 $foundation/reference-random.tsv refverbs random
capture 1 $foundation/reference-math.tsv refverbs math
capture 1 $foundation/reference-text.tsv refverbs text $root/$foundation/text.script
for script in commands variables exec; do
    capture 1 $console/reference-$script.tsv refverbs commands $root/$console/$script.script
done
capture 1 $console/reference-keys.tsv refkeys $root/$console/keys.script

files=Engine/Tests/Quake2FileSystemTests/Fixtures
for script in search patterns; do
    capture 2 $files/reference-$script.tsv refverbs files $root/$files/$script.script
done
capture 2 $files/reference-mount.tsv refverbs mount $staged

assets=Engine/Tests/Quake2AssetsTests/Fixtures
for kind in images models sounds maps cinematics; do
    capture 3 $assets/reference-$kind.tsv refassets $kind $staged
done

collision=Engine/Tests/Quake2CollisionTests/Fixtures
for kind in maps traces areas movement edges; do
    capture 4 $collision/reference-$kind.tsv refcollision $kind $staged
done

networking=Engine/Tests/Quake2NetworkingTests/Fixtures
for verb in primitives deltas channel; do
    capture 5 $networking/reference-$verb.tsv refnetwork $verb
done
capture 5 $networking/reference-demos.tsv refnetwork demos $staged

server=Engine/Tests/Quake2ServerTests/Fixtures
capture 6 $server/reference-world.tsv refworld $staged
for run in alone crowd lossy wild together; do
    capture 6 $server/reference-play-$run.tsv refplay $run $staged SCRIPTED
done

for verb in levels deeds items hits; do
    capture 7 $server/reference-$verb.tsv refgame $verb $staged LIBRARY
done
capture 7 $server/reference-rooms.tsv refgame rooms $staged LIBRARY $root/$server/rooms.txt

for run in base1 frags armoury partners chat wet guests; do
    capture 8 $server/reference-played-$run.tsv refplay $run $staged LIBRARY
done
for map in base1 fact1 jail1; do
    capture 7 $server/reference-frames-$map.tsv refgame frames $staged LIBRARY $map 1000
done

# Phase 9's captures are id's game with its monsters. SWIFTQUAKE2_ROUND picks the battle of a brawl.
for run in fact1 jail5 city2 lab strike tour; do
    capture 9 $server/reference-hunted-$run.tsv refplay $run $staged LIBRARY
done
capture 9 $server/reference-arena.tsv refplay arena $staged LIBRARY $root/$server/arena.txt
for round in troops heavy air mixed; do
    SWIFTQUAKE2_ROUND=$round capture 9 $server/reference-brawl-$round.tsv \
        refplay brawl $staged LIBRARY $root/$server/brawl.txt
done
for verb in levels deeds; do
    capture 9 $server/reference-monster-$verb.tsv refgame with-monsters $verb $staged LIBRARY
done
for map in base1 fact1 jail1; do
    capture 9 $server/reference-monster-frames-$map.tsv \
        refgame with-monsters frames $staged LIBRARY $map 1000
done

while (( $#checking )); do finish; done
(( checked )) || { print -u2 "parity.sh: phase $only_phase has no captures"; exit 1 }
print "parity.sh: $checked captures checked"
