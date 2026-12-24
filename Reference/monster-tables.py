#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Make the Swift tables of the monsters' moves, and of their muzzles, from id's.

    Reference/monster-tables.py [--check]

It reads the m_*.c and m_*.h of the built reference (Reference/build/plain/source/game), in which the fixes that the
owner decided on are in place, and writes two files for each monster into Engine/Sources/Quake2Game/Monsters/Moves,
and the muzzles into Engine/Sources/Quake2Networking/Protocol. With --check it writes nothing, and fails if a file
differs from what it would write.
"""
import pathlib
import re
import sys
import textwrap

REFERENCE = pathlib.Path(__file__).resolve().parent
SOURCE = REFERENCE / 'build/plain/source/game'
ENGINE = REFERENCE.parent / 'Engine/Sources'
MOVES = ENGINE / 'Quake2Game/Monsters/Moves'
LICENCE = '// SPDX-License-Identifier: GPL-2.0-or-later\n'

# Each monster: its Swift type, id's file, how id's names begin, and what the comments call it.
MONSTERS = [
    ('StageActor', 'm_actor', 'actor', 'an actor'),
    ('Berserk', 'm_berserk', 'berserk', 'a berserker'),
    ('Hornet', 'm_boss2', 'boss2', 'a hornet'),
    ('Brain', 'm_brain', 'brain', 'a brain'),
    ('IronMaiden', 'm_chick', 'chick', 'an iron maiden'),
    ('Shark', 'm_flipper', 'flipper', 'a barracuda shark'),
    ('Technician', 'm_float', 'floater', 'a technician'),
    ('Flyer', 'm_flyer', 'flyer', 'a flyer'),
    ('Gladiator', 'm_gladiator', 'gladiator|galdiator', 'a gladiator'),
    ('Gunner', 'm_gunner', 'gunner', 'a gunner'),
    ('Icarus', 'm_hover', 'hover', 'an icarus'),
    ('Infantry', 'm_infantry', 'infantry', 'an infantry'),
    ('Prisoner', 'm_insane', 'insane', 'a prisoner'),
    ('Jorg', 'm_boss31', 'jorg', 'Jorg'),
    ('Makron', 'm_boss32', 'makron', 'the Makron'),
    ('Medic', 'm_medic', 'medic', 'a medic'),
    ('Mutant', 'm_mutant', 'mutant', 'a mutant'),
    ('Parasite', 'm_parasite', 'parasite', 'a parasite'),
    ('Soldier', 'm_soldier', 'soldier', 'a guard'),
    ('Supertank', 'm_supertank', 'supertank', 'a supertank'),
    ('Tank', 'm_tank', 'tank', 'a tank'),
]

# Moves that id never uses, and whose pictures don't fit their tables.
UNUSED = {'boss2_move_fidget', 'floater_move_activate'}

# id's words that need another form in Swift.
WORDS = {
    'rollright': 'rollRight', 'rollleft': 'rollLeft', 'bankright': 'bankRight', 'bankleft': 'bankLeft',
    'runandshoot': 'runAndShoot', 'endfire': 'endFire', 'uptodown': 'lieDown', 'downtoup': 'getUp',
    'jumpdown': 'jumpDown', 'runcrawl': 'crawlFast', 'nextmove': 'nextMove', 'fireleft': 'fireLeft',
    'fireright': 'fireRight', 'idlesound': 'idleSound', 'opengun': 'openGun', 'checkdown': 'checkDown',
    'checkup': 'checkUp', 'onground': 'lie', 'firebullet': 'fireBullets', 'brainsplorch': 'splatter',
    'prerailgun': 'aimRailgun', 'saveloc': 'rememberTarget', 'preattack': 'growl', 'poststrike': 'recoverFromStrike',
    'refidget': 'fidgetAgain', 'dead': 'lieDead', 'continue': 'goOn', 'break': 'breakOff', 'takeoff': 'takeOff',
    'popup': 'popUp',
}

# id's words that need another form where they are the whole name.
WHOLE = {
    'bfg': 'fireBFG', 'rocket': 'fireRocket', 'grenade': 'throwGrenade', 'railgun': 'fireRailgun',
    'hyperblaster': 'fireHyperblaster', 'blaster': 'fireBlaster', 'gun': 'fireRailgun', 'melee': 'strike',
}

# Names whose Swift form the words don't give.
NAMES = {
    'ChickSlash': 'strike', 'Chick_PreAttack1': 'windUp', 'makron_hit': 'breathe', 'MakronToss': 'releaseMakron',
    'tank_windup': 'windUp', 'tank_doattack_rocket': 'beginRockets', 'tank_refire_rocket': 'fireRocketAgain',
    'chick_rerocket': 'fireRocketAgain', 'chick_reslash': 'slashAgain', 'infantry_fire': 'keepFiring',
    'BossExplode': 'explode', 'GunnerFire': 'fireBullets', 'gunner_fire_chain': 'beginFire',
    'gunner_refire_chain': 'fireAgain', 'gladiator_move_attack_melee': 'attackMelee',
    'InfantryMachineGun': 'fireMachineGun', 'supertankMachineGun': 'fireMachineGun',
    'TankMachineGun': 'fireMachineGun', 'Boss2MachineGun': 'fireMachineGuns', 'jorg_firebullet': 'fireMachineGuns',
    'actor_move_attack': 'attack', 'boss2_attack_mg': 'attackWithGuns', 'boss2_reattack_mg': 'attackWithGunsAgain',
    'boss2_move_attack_pre_mg': 'aimGuns', 'boss2_move_attack_mg': 'attackWithGuns',
    'boss2_move_attack_post_mg': 'lowerGuns', 'tank_reattack_blaster': 'fireBlasterAgain',
    'parasite_do_fidget': 'fidget', 'flyer_move_melee': 'melee', 'tank_move_attack_pre_rocket': 'aimRockets',
    'tank_move_attack_fire_rocket': 'attackWithRockets', 'tank_move_attack_post_rocket': 'lowerRockets',
}


def without_comments(text):
    """Return C text without its comments and the parts that #if 0 leaves out."""
    text = re.sub(r'#if 0.*?#endif', '', text, flags=re.S)
    return re.sub(r'/\*.*?\*/|//[^\n]*', '', text, flags=re.S)


def read(name):
    """Return the text of one of id's files."""
    return (SOURCE / name).read_text(errors='replace')


def numbers_of_pictures(text):
    """Return the FRAME_ numbers of the headers that a file includes."""
    numbers = {}
    for header in re.findall(r'#include "(m_\w+\.h)"', text):
        for name, value in re.findall(r'#define\s+(FRAME_\w+)\s+(-?\d+)', without_comments(read(header))):
            numbers[name] = int(value)
    return numbers


def swift_name(name, prefix):
    """Return the Swift name for one of id's names of a move or a function."""
    if name in NAMES:
        return NAMES[name]
    rest = re.sub(f'^({prefix})_?', '', name, flags=re.IGNORECASE)
    rest = re.sub('^move_', '', rest)
    rest = WHOLE.get(rest.lower(), rest)
    words = []
    for part in filter(None, rest.split('_')):
        part = WORDS.get(part.lower(), part)
        words += re.findall(r'[A-Z]+(?![a-z])|[A-Z][a-z0-9]*|[a-z0-9]+', part)
    return words[0].lower() + ''.join(w if w.isupper() else w[0].upper() + w[1:].lower() for w in words[1:])


class Table:
    """The moves of one of id's monsters."""

    def __init__(self, file, prefix):
        text = without_comments(read(f'{file}.c'))
        self.prefix = prefix
        self.pictures = numbers_of_pictures(text)
        constants = dict(re.findall(r'#define\s+(\w+)\s+([-\d.]+)\s', text))
        steps = {}
        for name, body in re.findall(r'mframe_t\s+(\w+)\s*\[\s*\w*\s*\]\s*=\s*\{(.*?)\};', text, flags=re.S):
            cells = [cell.strip() for cell in body.replace('{', '').replace('}', '').split(',')]
            cells = [constants.get(cell, cell) for cell in cells]
            if not cells[-1]:
                cells.pop()
            if len(cells) % 3:
                sys.exit(f'{file}: {name} has cells left over')
            steps[name] = [tuple(cells[i:i + 3]) for i in range(0, len(cells), 3)]
        self.scale = next(value for header in re.findall(r'#include "(m_\w+\.h)"', text)
                          for value in re.findall(r'#define\s+MODEL_SCALE\s+([\d.]+)', read(header)))
        self.moves = []
        for name, body in re.findall(r'mmove_t\s+(\w+)\s*=\s*\{([^}]*)\};', text):
            if name in UNUSED:
                continue
            first, last, table, ending = [cell.strip() for cell in body.split(',')[:4]]
            first, last = (self.pictures.get(edge) if edge in self.pictures else int(edge) for edge in (first, last))
            if len(steps[table]) < last - first + 1:
                sys.exit(f'{file}: {name} has fewer steps than pictures')
            self.moves.append((name, first, last, steps[table][:last - first + 1], self.function(ending)))
        self.acts = []
        for _, _, _, rows, ending in self.moves:
            for act in [self.function(row[2]) for row in rows] + [ending]:
                if act and act not in self.acts:
                    self.acts.append(act)
        body = re.sub(r'mmove_t\s+\w+\s*=\s*\{[^}]*\};', '', text)
        used = set(re.findall(r'FRAME_\w+', body))
        self.used = sorted((n for n in self.pictures if n in used), key=self.pictures.get)
        for names in ([move[0] for move in self.moves], self.acts):
            swift = [swift_name(name, prefix) for name in names]
            if len(set(swift)) != len(swift):
                sys.exit(f'{file}: two names become the same: {sorted(swift)}')

    @staticmethod
    def function(cell):
        """Return the name of a function in a table, or None for none."""
        return None if cell in ('NULL', '0') else cell


def enumeration(kind, summary, detail, example, cases):
    """Return the lines of an enum with its cases, each with a comment."""
    lines = [f'    /// {summary}', '    ///']
    lines += [f'    /// {line}' for line in textwrap.wrap(detail, 108)]
    lines += ['    ///', '    /// ```swift', f'    /// {example}', '    /// ```',
              f'    enum {kind}: String, CaseIterable, Sendable {{']
    for index, (swift, name, comment) in enumerate(cases):
        raw = '' if swift == name else f' = "{name}"'
        lines += ([''] if index else []) + [f'        /// {comment}', f'        case {swift}{raw}']
    return lines + ['    }']


def names_file(swift, file, called, table):
    """Return the Swift file with the names of a monster's moves, acts and pictures."""
    name = lambda other: swift_name(other, table.prefix)
    moves = [(name(m[0]), m[0], f'id\'s `{m[0]}`, the pictures {m[1]} to {m[2]}.') for m in table.moves]
    acts = [(name(act), act, f'id\'s function `{act}`.') for act in table.acts]
    lines = [LICENCE + f'// Made by Reference/monster-tables.py from the tables of id\'s game/{file}.c. Don\'t change it by hand.',
             '', f'extension {swift} {{', '    /// How much larger the steps are than the tables say (`MODEL_SCALE`).',
             f'    static let scale: Float = {number_text(table.scale)}', '']
    lines += enumeration('Move', f'A move of {called}.', 'The raw value is id\'s name for the table, which saved games hold.',
                         f'begin(.{moves[0][0]}, by: number, world: &world)', moves)
    lines += ['']
    lines += enumeration('Act', f'What {called} does in some pictures of its moves.',
                         'The raw value is id\'s name for the function. ``perform(_:by:world:engine:)`` carries it out.',
                         f'try perform(.{acts[0][0]}, by: number, world: &world, engine: &engine)', acts)
    if table.used:
        lines += ['', f'    /// The pictures of {called} that its functions ask for by name.', '    ///', '    /// ```swift',
                  f'    /// if engine[number].state.frame == Picture.{picture(table.used[0])} {{ … }}', '    /// ```',
                  '    enum Picture {']
        for index, used in enumerate(table.used):
            lines += ([''] if index else []) + [
                f'        /// id\'s `{used}`.', f'        static let {picture(used)}: UInt16 = {table.pictures[used]}']
        lines += ['    }']
    return '\n'.join(lines + ['}', ''])


def number_text(cell):
    """Return one of id's numbers without the zeros at its end."""
    return re.sub(r'\.(\d+?)0+$', r'.\1', cell).removesuffix('.0')


def picture(name):
    """Return the Swift name of a FRAME_ number."""
    words = name.removeprefix('FRAME_').split('_')
    return words[0] + ''.join(word[0].upper() + word[1:] for word in words[1:])


def step(row, count, table):
    """Return the Swift expression for some equal steps of a table."""
    function, distance, act = row
    gait = 'pause' if function in ('NULL', '0') else function.removeprefix('ai_')
    arguments = []
    if gait != 'pause' and float(distance) != 0:
        arguments.append(re.sub(r'^(-?)\.', r'\g<1>0.', distance).removesuffix('.0'))
    if table.function(act):
        arguments.append(f'then: .{swift_name(act, table.prefix)}')
    if count > 1:
        arguments.append(f'times: {count}')
    return f'.{gait}({", ".join(arguments)})'


def pictures_file(swift, file, called, table):
    """Return the Swift file with the tables of a monster's moves."""
    lines = [LICENCE + f'// Made by Reference/monster-tables.py from the tables of id\'s game/{file}.c. Don\'t change it by hand.',
             '', f'extension {swift} {{',
             '    /// Returns the pictures of a move, from id\'s tables.', '    ///', '    /// - Parameter move: The move.',
             '    /// - Returns: The pictures and what the monster does in them.',
             '    static func pictures(of move: Move) -> MonsterMove<Act> {', '        switch move {']
    names = [swift_name(move[0], table.prefix) for move in table.moves]
    lines += [f'        case .{name}: {name}Pictures' for name in names]
    lines += ['        }', '    }']
    for name, (original, first, last, rows, ending) in zip(names, table.moves):
        groups = []
        for row in rows:
            if groups and groups[-1][0] == row:
                groups[-1][1] += 1
            else:
                groups.append([row, 1])
        steps = [step(row, count, table) for row, count in groups]
        end = f', ending: .{swift_name(ending, table.prefix)}' if ending else ''
        lines += ['', f'    /// The pictures of id\'s `{original}`.',
                  f'    private static let {name}Pictures = MonsterMove<Act>(']
        whole = f'        {first}...{last}, [{", ".join(steps)}]{end})'
        if len(whole) <= 120:
            lines += [whole]
        else:
            lines += [f'        {first}...{last},', '        [']
            lines += wrapped(steps, 12)
            lines += [f'        ]{end})']
    return '\n'.join(lines + ['}', ''])


def wrapped(cells, indent):
    """Return the lines that hold some expressions, each followed by a comma, in at most 120 columns."""
    lines, row = [], ' ' * (indent - 1)
    for cell in cells:
        if len(row) + 2 + len(cell) > 120:
            lines.append(row)
            row = ' ' * (indent - 1)
        row += f' {cell},'
    return lines + [row]


def muzzle(row):
    """Return the Swift expression for the place of a muzzle, whose numbers can be products with one size."""
    products = [re.fullmatch(r'(\S+)\s*\*\s*(\S+)', cell) for cell in row]
    if not any(products):
        return f'SIMD3({", ".join(number_text(cell) for cell in row)})'
    if not all(products) or len({product[2] for product in products}) != 1:
        sys.exit(f'a place of a muzzle in another form: {row}')
    return f'times({products[0][2]}, {", ".join(product[1] for product in products)})'


def muzzles_file():
    """Return the Swift file with the places of the muzzles."""
    body = re.search(r'monster_flash_offset\s*\[\]\s*=\s*\{(.*?)\};', read('m_flash.c'), flags=re.S)[1]
    cells = [cell.strip() for cell in without_comments(body).split(',')]
    # The last three end the table.
    rows = [cells[i:i + 3] for i in range(0, len(cells) - 3, 3)]
    if len(rows) != 211:
        sys.exit(f'm_flash.c has {len(rows)} places, and not 211')
    lines = [LICENCE + '// Made by Reference/monster-tables.py from monster_flash_offset of id\'s game/m_flash.c. Don\'t change it by hand.',
             '', 'extension MonsterFlash {',
             '    /// Where the muzzle is on the monster (`monster_flash_offset`): ahead, to the right and up, in units.',
             '    ///', '    /// ```swift', '    /// let muzzle = MonsterWeapon.tankBlaster.flashes[0].offset  // 20.7, -18.5, 28.7',
             '    /// ```', '    public var offset: SIMD3<Float> {', '        Self.offsets[Int(rawValue)]', '    }', '',
             '    /// Returns a place whose distances id gave as products, which C computes in double and then rounds.',
             '    ///', '    /// - Parameters:', '    ///   - size: How much larger the model is than its tables say.',
             '    ///   - front: How far in front, before the size.', '    ///   - right: How far to the right, before the size.',
             '    ///   - height: How far above, before the size.', '    /// - Returns: The place.',
             '    private static func times(_ size: Double, _ front: Double, _ right: Double, _ height: Double) -> SIMD3<Float> {',
             '        SIMD3<Float>(SIMD3(front * size, right * size, height * size))', '    }', '',
             '    /// The places of all muzzles, in the order of their numbers.',
             '    private static let offsets: [SIMD3<Float>] = [']
    lines += wrapped([muzzle(row) for row in rows], 8)
    return '\n'.join(lines + ['    ]', '}', ''])


def main():
    """Write the files, or compare them with --check."""
    files = {ENGINE / 'Quake2Networking/Protocol/MonsterFlash+Offsets.swift': muzzles_file()}
    for swift, file, prefix, called in MONSTERS:
        table = Table(file, prefix)
        files[MOVES / f'{swift}+Moves.swift'] = names_file(swift, file, called, table)
        files[MOVES / f'{swift}+Pictures.swift'] = pictures_file(swift, file, called, table)
    if '--check' in sys.argv[1:]:
        stale = [path.name for path, text in files.items() if not path.exists() or path.read_text() != text]
        sys.exit(f'not up to date: {", ".join(stale)}' if stale else 0)
    for path, text in files.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
    print(f'{len(files)} files')


main()
