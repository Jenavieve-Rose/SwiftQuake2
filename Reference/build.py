#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Build the reference: id's own C for arm64, with no window, sound or network.

    Reference/build.py [plain] [sanitized]

Each variant copies the id source folders it needs into Reference/build/<variant>/source, applies every diff
in Reference/patches to the copy, and builds the programs and the games' libraries there. The id folders are only
read, and must hold the exact files that Reference/sources.sha256 lists.

QUAKE2_SOURCE names the folder that holds Quake-2, quake2-xatrix and quake2-rogue; the default is the folder
above the project.
"""
import concurrent.futures
import hashlib
import os
import pathlib
import shutil
import subprocess
import sys

REFERENCE = pathlib.Path(__file__).resolve().parent
SOURCES = pathlib.Path(os.environ.get('QUAKE2_SOURCE', REFERENCE.parent.parent)).resolve()
IDENTITY = REFERENCE / 'sources.sha256'

# What the reference compiles from Quake-2/. The other two source folders join in Phase 19.
FOLDERS = ['Quake-2/qcommon', 'Quake-2/server', 'Quake-2/game', 'Quake-2/client', 'Quake-2/null']

# id's C is from 1997: tentative definitions shared between files, pointers of different types to the same
# memory, and integers that wrap. The first flags give it the rules it was written to. Fused multiply-add is
# off, so that floating-point results are those of the operations as written.
FLAGS = ['-arch', 'arm64', '-mmacosx-version-min=27.0', '-std=gnu89', '-fgnu89-inline', '-fcommon',
         '-fno-strict-aliasing', '-fwrapv', '-ffp-contract=off', '-DC_ONLY', '-g', '-w']
VARIANTS = {
    'plain': ['-O2'],
    # Any fault stops the program. The null and object-size checks are off because id's FOFS and
    # STRUCT_FROM_LINK find a field's offset from a null pointer without reading it. The address sanitizer still
    # stops a real read through a null pointer or outside an object.
    'sanitized': ['-O1', '-fno-omit-frame-pointer', '-fsanitize=address,undefined',
                  '-fno-sanitize=null,object-size', '-fno-sanitize-recover=undefined'],
}


def fail(message):
    sys.exit(f'build.py: {message}')


def run(command, **options):
    result = subprocess.run([str(part) for part in command], capture_output=True, text=True, **options)
    if result.returncode != 0:
        fail(f'{" ".join(str(part) for part in command)}\n{result.stdout}{result.stderr}')
    return result.stdout


def identity():
    """Return one `digest  path` line for each .c and .h file the reference is built from."""
    lines = []
    for folder in FOLDERS:
        directory = SOURCES / folder
        if not directory.is_dir():
            fail(f'{directory} is missing; set QUAKE2_SOURCE to the folder that holds it')
        for path in sorted(directory.iterdir()):
            if path.suffix in ('.c', '.h'):
                lines.append(f'{hashlib.sha256(path.read_bytes()).hexdigest()}  {folder}/{path.name}')
    return '\n'.join(lines) + '\n'


def compiler():
    """Return the path of Xcode's own clang, whatever other toolchain is first in PATH."""
    return run(['xcrun', '--toolchain', 'XcodeDefault', '--find', 'clang']).strip()


def compile_all(clang, jobs, flags):
    """Compile (source, object, extra flags) jobs, as many at once as the Mac has cores."""
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        list(pool.map(lambda job: run([clang, *flags, *job[2], '-c', job[0], '-o', job[1]]), jobs))


def build(variant):
    root = REFERENCE / 'build' / variant
    shutil.rmtree(root, ignore_errors=True)
    source, objects = root / 'source', root / 'objects'
    objects.mkdir(parents=True)
    for folder in FOLDERS:
        shutil.copytree(SOURCES / folder, source / folder.split('/', 1)[1],
                        ignore=lambda _, names: [name for name in names if not name.endswith(('.c', '.h'))])
    for patch in sorted((REFERENCE / 'patches').glob('*.patch')):
        run(['patch', '--strip=1', '--fuzz=0', '--batch', '--input', patch], cwd=source)
    shutil.copytree(REFERENCE / 'headless', source / 'headless')

    flags = FLAGS + VARIANTS[variant]
    jobs, program, game = [], [], []

    def add(path, group, stream):
        target = objects / (str(path.relative_to(source)).replace('/', '_') + '.o')
        jobs.append((path, target, [f'-Drand={stream}'] if stream else []))
        group.append(target)

    for path in sorted((source / 'server').glob('*.c')):
        if path.name != 'sv_null.c':  # a stub of the server, for programs that have none
            add(path, program, 'reference_server_rand')
    for path in sorted((source / 'qcommon').glob('*.c')):
        add(path, program, 'reference_client_rand')  # frand and crand, which only the client calls
    add(source / 'game/q_shared.c', program, 'reference_client_rand')
    add(source / 'null/cl_null.c', program, 'reference_client_rand')
    add(source / 'null/cd_null.c', program, None)
    add(source / 'headless/platform.c', program, None)
    tools = {}
    for name in ('refserver', 'refverbs'):
        tools[name] = objects / f'{name}.o'
        jobs.append((source / f'headless/{name}.c', tools[name], []))
    for path in sorted((source / 'game').glob('*.c')):
        if path.name != 'q_shared.c':
            add(path, game, 'reference_game_rand')
    add(source / 'headless/game_random.c', game, None)
    # The game has its own copy of q_shared.c, as in retail, built for its own random stream.
    shared = objects / 'game_library_q_shared.o'
    jobs.append((source / 'game/q_shared.c', shared, ['-Drand=reference_game_rand']))
    game.append(shared)

    clang = compiler()
    compile_all(clang, jobs, flags)
    run([clang, *flags, '-dynamiclib', *game, '-o', root / 'game-base.dylib'])
    for name, main_object in tools.items():
        run([clang, *flags, *program, main_object, '-o', root / name])
    print(f'build.py: {variant}: {", ".join(tools)} and game-base.dylib from {len(jobs)} files')


def main(arguments):
    current = identity()
    if arguments == ['--write-identity']:
        IDENTITY.write_text(current)
        return
    if not IDENTITY.exists() or IDENTITY.read_text() != current:
        fail('the id source is not the one that Reference/sources.sha256 lists')
    for variant in arguments or VARIANTS:
        if variant not in VARIANTS:
            fail(f'unknown variant {variant}')
        build(variant)


if __name__ == '__main__':
    main(sys.argv[1:])
