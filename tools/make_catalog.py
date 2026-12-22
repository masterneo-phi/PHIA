#!/usr/bin/env python3
"""Build terrain catalog boards (all terrain chars) for the 3D client.

Each terrain gets a block: 3x3 patch (continuous face), one single
cell, a boundary strip against the base ground, and a label.
Boards per style/mapset so colour tone differences are visible.
Palette is sampled from the real chip sheet (colours only).
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from convert_crop import sample_palette, CHARS, ID

TERRAINS = [
    # (id, label romaji for Label3D, group)
    (0, "' ' michi", 'ground'), (1, "o plate", 'ground'),
    (17, ": kusa", 'ground'), (18, "+ hana", 'ground'),
    (15, "_ mizu", 'water'), (16, "^ fukai mizu", 'water'),
    (26, "lava*", 'water'), (22, "/ kiri", 'special'),
    (19, "x circle", 'special'), (20, "% circle lock", 'special'),
    (21, "s souko", 'special'), (27, "kaidan*", 'ground'),
    (28, "hashi*", 'ground'), (29, "ita yuka*", 'ground'),
    (2, "# renga kabe", 'wall'), (3, "H kinzoku kabe", 'wall'),
    (14, "@ iwa kabe", 'wall'), (4, "| mado", 'wall'),
    (5, "= garasu", 'wall'), (10, "I tekugoushi", 'wall'),
    (13, "T ki", 'wall'),
    (6, "[ door", 'door'), (7, "{ door lock", 'door'),
    (8, "Z secret kinzoku", 'door'), (9, "$ secret renga", 'door'),
    (12, ". barrier monster", 'special'),
    (11, "! barrier chiteki", 'special'),
    (24, "a barrier astral", 'special'),
    (23, "** antimagic", 'special'), (25, "? fukashi", 'special'),
    (30, "[ door open*", 'door'),
]
BOARDS = [
    ('catalog_town', 'RealTown', 'town', 'Basic.bmp'),
    ('catalog_dungeon', 'RealDungeon', 'dungeon', 'Dun.bmp'),
    ('catalog_field', 'RealField', 'field', 'Field.bmp'),
    ('catalog_snow', 'RealFieldSnow', 'field', 'Snow_field.bmp'),
    ('catalog_sand', 'RealFieldSand', 'field', 'Desert.bmp'),
]
CHIP_DIR = '/home/hatch/workspace/phi-option-data/chip_tofup'
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                   '..', 'data', 'catalog')
BW, BH, COLS = 7, 7, 5


def build(name, mapset, style, sheet):
    rows = (len(TERRAINS) + COLS - 1) // COLS
    W, H = COLS * BW + 1, rows * BH + 1
    cells = [0] * (W * H)
    labels, actors, circle_items = [], [], []

    def put(x, y, cid):
        if 0 <= x < W and 0 <= y < H:
            cells[y * W + x] = cid

    for i, (cid, label, group) in enumerate(TERRAINS):
        bx, by = (i % COLS) * BW + 1, (i // COLS) * BH + 1
        gap = 18 if cid == 0 else 0
        for dy in range(-1, BH - 1):
            for dx in range(-1, BW - 1):
                put(bx + dx, by + dy, gap)
        for dy in range(3):
            for dx in range(3):
                put(bx + dx, by + dy, cid)
        put(bx + 4, by + 1, cid)               # single cell
        for dx in range(6):                    # boundary strip
            put(bx + dx, by + 4, cid if dx % 2 == 0 else gap)
        labels.append({'x': bx + 1, 'y': by + 1, 'text': label, 'h': 2.6})
        if cid == 19:
            # Open circle contents: the centre chest holds a sword
            # (top of the pile), the single cell a potion; the rest
            # of the block stays empty, as in game.
            circle_items.append({'x': bx + 1, 'y': by + 1, 'items': [
                {'name': 'Iron Sword', 'kind': 'sword'},
                {'name': 'Potion', 'kind': 'potion'}]})
            circle_items.append({'x': bx + 4, 'y': by + 1, 'items': [
                {'name': 'Potion', 'kind': 'potion'}]})
        if cid in (22, 19, 15, 5, 6, 12):
            actors.append({'name': label.split()[-1], 'x': bx + 1,
                           'y': by + 2, 'color': '#d64541', 'dir': 'S',
                           'graphic': 't_Man', 'debu': False})
    data = {'comment': 'Terrain catalog %s (%s)' % (name, sheet),
            'label': name, 'mapset': mapset, 'width': W, 'height': H,
            'cells': cells, 'actors': actors, 'objects': [],
            'player': 'Neo', 'style': style,
            'labels': labels, 'circle_items': circle_items,
            'chip_sheet': sheet,
            'palette': sample_palette(os.path.join(CHIP_DIR, sheet))}
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + '.json')
    json.dump(data, open(path, 'w'), ensure_ascii=False, indent=1)
    print(path, W, 'x', H)


if __name__ == '__main__':
    for b in BOARDS:
        build(*b)
