#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Draw the README's charts into Docs/Images: each one twice, for light and for dark pages.

    Scripts/readme-figures.py

Run it when a phase closes. The progress is counted from the checklist in Docs/DesignDoc.html; the sizes of id's
source and of the retail data are the measurements in that document's sections 3 and 4.
"""
import html
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
IMAGES = ROOT / 'Docs/Images'
WIDTH = 920
THEMES = {
    'light': {'page': '#ffffff', 'text': '#22262a', 'quiet': '#626a72', 'rail': '#e4e7ea', 'main': '#b4530a',
              'second': '#3f6b35'},
    'dark': {'page': '#0d1117', 'text': '#e8ebee', 'quiet': '#9aa3ac', 'rail': '#2a3138', 'main': '#f08a35',
             'second': '#86b86f'},
}

# Lines of C and headers in each folder of id's release, and in the two mission packs' game folders.
ENGINE_LINES = [('Client', 24_689), ('Software renderer', 16_441), ('OpenGL renderer', 10_468),
                ('Common code', 9_085), ('Server', 5_939)]
GAME_LINES = [('Ground Zero', 71_761), ('The Reckoning', 54_594), ('Quake II', 46_874), ('Capture the Flag', 30_462)]

# The files of the base game's three archives, by kind.
GAME_FILES = [('Textures', 2_188), ('Sounds', 546), ('PCX pictures', 383), ('Models', 119), ('TGA skies', 60),
              ('Maps', 47), ('Sprites', 8), ('Demos', 2)]

HISTORY = [('Mar 1997', 'Game code', 'leaves QuakeC'), ('Oct 1997', 'A public', 'test'),
           ('Dec 1997', 'Quake II', 'is released'), ('May 1998', 'The', 'Reckoning'), ('Sep 1998', 'Ground', 'Zero'),
           ('Jul 1999', 'The Mac', 'version'), ('Dec 2001', 'Source under', 'the GPL'), ('Jun 2019', 'Quake II', 'RTX'),
           ('Aug 2023', 'The', 're-release')]


class Drawing:
    """An SVG picture in one theme's colours."""

    def __init__(self, theme, height, title):
        self.colours = theme
        self.parts = [
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{height}" '
            f'viewBox="0 0 {WIDTH} {height}" role="img" font-family="-apple-system, Segoe UI, Helvetica, sans-serif">',
            f'<title>{html.escape(title)}</title>',
            f'<rect width="{WIDTH}" height="{height}" fill="{theme["page"]}"/>']

    def text(self, x, y, words, size=14, colour='text', anchor='start', weight=400):
        self.parts.append(f'<text x="{x:g}" y="{y:g}" font-size="{size}" fill="{self.colours[colour]}" '
                          f'text-anchor="{anchor}" font-weight="{weight}">{html.escape(words)}</text>')

    def box(self, x, y, width, height, colour):
        self.parts.append(f'<rect x="{x:g}" y="{y:g}" width="{max(width, 0):g}" height="{height:g}" rx="3" '
                          f'fill="{self.colours[colour]}"/>')

    def dot(self, x, y, radius, colour):
        self.parts.append(f'<circle cx="{x:g}" cy="{y:g}" r="{radius:g}" fill="{self.colours[colour]}"/>')

    def bars(self, rows, top, colour, label_width, most):
        """Draw one labelled bar for each (name, value), all to the same scale; return the next free y."""
        span = WIDTH - label_width - 90
        for name, value in rows:
            self.text(label_width - 12, top + 15, name, anchor='end')
            length = max(span * value / most, 2)
            self.box(label_width, top + 2, length, 18, colour)
            self.text(label_width + length + 8, top + 16, f'{value:,}', 13, 'quiet')
            top += 28
        return top

    def finish(self):
        return '\n'.join([*self.parts, '</svg>', ''])


def phases():
    """Return (name, rows ticked, rows) for each phase in the design document's checklist."""
    page = (ROOT / 'Docs/DesignDoc.html').read_text(encoding='utf-8')
    state = json.loads(re.search(r'id="state">(.*?)</script>', page, re.S).group(1))
    found = []
    for section in state['sections']:
        name = re.fullmatch(r'Phase (\d+) — (.*)', section['title'])
        if name:
            rows = [row for kind in ('chunks', 'tests', 'audit') for row in section[kind]]
            found.append((f'{name[1]} · {name[2]}', sum(row['done'] for row in rows), len(rows)))
    return found


def timeline(theme):
    picture = Drawing(theme, 170, 'The history of Quake II')
    left, right, middle = 60, WIDTH - 60, 70
    picture.box(left, middle - 2, right - left, 4, 'rail')
    for index, (date, first, second) in enumerate(HISTORY):
        x = left + (right - left) * index / (len(HISTORY) - 1)
        released = date == 'Dec 1997'
        picture.dot(x, middle, 9 if released else 6, 'main' if released else 'second')
        picture.text(x, middle - 24, date, 13, 'quiet', 'middle')
        picture.text(x, middle + 34, first, 14, 'text', 'middle', 600)
        picture.text(x, middle + 52, second, 14, 'text', 'middle', 600)
    return picture.finish()


def source(theme):
    picture = Drawing(theme, 352, "Lines of id's C to port")
    most = max(value for _, value in ENGINE_LINES + GAME_LINES)
    picture.text(20, 28, f'The engine: {sum(value for _, value in ENGINE_LINES):,} lines', 15, weight=600)
    top = picture.bars(ENGINE_LINES, 42, 'main', 190, most)
    picture.text(20, top + 30, f'The four games: {sum(value for _, value in GAME_LINES):,} lines, much of it shared',
                 15, weight=600)
    picture.bars(GAME_LINES, top + 44, 'second', 190, most)
    return picture.finish()


def data(theme):
    picture = Drawing(theme, 270, 'The files of the base game')
    picture.text(20, 28, 'Files in the three archives of the base game, by kind', 15, weight=600)
    picture.bars(GAME_FILES, 42, 'main', 190, max(value for _, value in GAME_FILES))
    return picture.finish()


def roadmap(theme):
    rows = phases()
    picture = Drawing(theme, 50 + 28 * len(rows), 'Progress of the twenty phases')
    done, total = sum(row[1] for row in rows), sum(row[2] for row in rows)
    picture.text(20, 28, f'{done} of {total} chunks, tests and audit checks done', 15, weight=600)
    left, span = 370, WIDTH - 370 - 90
    for index, (name, ticked, count) in enumerate(rows):
        top = 42 + 28 * index
        picture.text(left - 12, top + 15, name, anchor='end')
        picture.box(left, top + 2, span, 18, 'rail')
        if ticked:
            picture.box(left, top + 2, span * ticked / count, 18, 'second')
        picture.text(left + span + 8, top + 16, f'{ticked} of {count}', 13, 'quiet')
    return picture.finish()


def main():
    IMAGES.mkdir(parents=True, exist_ok=True)
    for name, draw in (('timeline', timeline), ('source', source), ('data', data), ('roadmap', roadmap)):
        for theme, colours in THEMES.items():
            (IMAGES / f'{name}-{theme}.svg').write_text(draw(colours), encoding='utf-8')
    print(f'readme-figures.py: {len(list(IMAGES.glob("*.svg")))} pictures; ' +
          ', '.join(f'{name.split(" ")[0]}: {ticked}/{count}' for name, ticked, count in phases() if ticked))


if __name__ == '__main__':
    main()
