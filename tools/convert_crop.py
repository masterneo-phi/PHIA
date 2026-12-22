#!/usr/bin/env python3
"""Crop a real world (phi.dd/phi.fd/phi.od) into the 3D client sample
JSON shape (mapset + chip id per cell + objects + player actor).

Terrain reading follows the server: dd rows are 2 chars per cell,
1st char = terrain (set_dd), 2nd char '~' = roof flag; surface
appearance comes from ':T x y <pair>' lines after the grid.
The visual category is the surface pair's 1st char when a surface is
registered (and is not two spaces), else the terrain char.
Chip ids are per style (town/dungeon/field); see data/chip_parts.json
mapsets RealTown / RealDungeon / RealField (+Snow/Sand ground variants).
"""
import argparse, json, re, sys

# terrain char -> chip id, shared layout across styles
CHARS = [' ', 'o', '#', 'H', '|', '=', '[', '{', 'Z', '$', 'I', '!',
         '.', 'T', '@', '_', '^', ':', '+', 'x', '%', 's', '/', '*',
         'a', '?']
ID = {c: i for i, c in enumerate(CHARS)}
# Stair gate >< is sent as '>' in 2D (chip 17, distinct): map it to
# the stairs category instead of falling back to unknown.
ID['>'] = 27
ID['<'] = 27


def load_dd(path):
    lines = open(path, 'rb').read().split(b'\n')
    rows = []
    width = None
    for ln in lines:
        if ln.startswith(b':T ') or ln.startswith(b':E '):
            break
        if len(ln) >= 64 and len(ln) % 2 == 0:
            if width is None:
                width = len(ln) // 2
            if len(ln) == width * 2:
                rows.append(ln)
    grid = [[chr(rows[y][x * 2]) for x in range(width)]
            for y in range(len(rows))]
    surf = {}
    for ln in lines:
        m = re.match(rb':T (\d+) (\d+) (.{2})', ln)
        if m:
            pair = m.group(3).decode('ascii', errors='replace')
            if pair != '  ':
                surf[(int(m.group(1)), int(m.group(2)))] = pair
    return width, len(rows), grid, surf


def load_od(path, x0, y0, x1, y1):
    objs = []
    try:
        text = open(path, 'rb').read().decode('cp932', errors='replace')
    except FileNotFoundError:
        return objs
    for ln in text.splitlines():
        m = re.match(r':O (\d+) (\d+) (\S+)\s+(\S\S) "(.*)"', ln)
        if not m:
            continue
        x, y = int(m.group(1)), int(m.group(2))
        if x0 <= x <= x1 and y0 <= y <= y1:
            objs.append({'x': x - x0, 'y': y - y0,
                         'graphic': m.group(3), 'dir': m.group(4),
                         'name': m.group(5)})
    return objs


# terrain char -> chip index in the sheet (wphi/NeoPHI table)
CHIP_INDEX = {' ': 0, ':': 1, '+': 2, 'T': 3, '_': 4, '^': 4, 'o': 5,
              '@': 6, '#': 7, 'H': 8, 'I': 9, '=': 10, '[': 11,
              '{': 12, '|': 13, 'x': 14, '%': 15, '/': 16, '?': 31,
              's': 0, 'Z': 11, '$': 12, '!': 7, '.': 0, 'a': 8, '*': 16}


def sample_palette(sheet_path):
    """Representative base/dark/light colours per chip id, sampled
    from the mapset chip BMP (1024x96: left half art, right half
    mask, 16x2 chips of 32x48). Only colours are extracted; the BMP
    itself is never bundled or pasted onto the 3D parts."""
    from PIL import Image
    im = Image.open(sheet_path).convert('RGB')
    pal = {}
    for ch, cid in ID.items():
        idx = CHIP_INDEX.get(ch, 0)
        cx, cy = (idx % 16) * 32, (idx // 16) * 48
        px = []
        for yy in range(cy, cy + 48):
            for xx in range(cx, cx + 32):
                if im.getpixel((xx + 512, yy))[0] > 127:  # mask: opaque
                    px.append(im.getpixel((xx, yy)))
        if not px:
            continue
        px.sort(key=lambda c: 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2])
        def pick(frac):
            seg = px[int(len(px) * max(0.0, frac - 0.15)):
                     int(len(px) * min(1.0, frac + 0.15)) + 1] or px
            return [round(sum(c[i] for c in seg) / len(seg) / 255.0, 3)
                    for i in range(3)]
        pal[str(cid)] = {'base': pick(0.5), 'dark': pick(0.15),
                         'light': pick(0.85)}
    # ground tone under overlay chips (tree/rock/fence): ':' chip
    if str(ID[':']) in pal:
        pal['ground'] = pal[str(ID[':'])]
    return pal


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('world', help='world dir containing phi.dd/phi.od')
    ap.add_argument('--crop', required=True, help='x0,y0,x1,y1 inclusive')
    ap.add_argument('--style', choices=['town', 'dungeon', 'field'],
                    default='town')
    ap.add_argument('--ground', choices=['', 'snow', 'sand'], default='')
    ap.add_argument('--player', default='', help='world coords x,y')
    ap.add_argument('--label', default='')
    ap.add_argument('--chip-sheet', default='',
                    help='mapset chip BMP to sample representative colours from')
    ap.add_argument('-o', '--out', required=True)
    a = ap.parse_args()
    x0, y0, x1, y1 = (int(v) for v in a.crop.split(','))
    W, H, grid, surf = load_dd(a.world + '/phi.dd')
    cells = []
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            cat = grid[y][x]
            pair = surf.get((x, y))
            if pair:
                cat = pair[0]
            cells.append(ID.get(cat, ID['?']))
    mapset = {'town': 'RealTown', 'dungeon': 'RealDungeon',
              'field': 'RealField'}[a.style]
    if a.ground:
        mapset += a.ground.capitalize()
    actors = []
    if a.player:
        px, py = (int(v) for v in a.player.split(','))
        actors.append({'name': 'Neo', 'x': px - x0, 'y': py - y0,
                       'color': '#d64541', 'dir': 'S',
                       'graphic': 't_Man', 'debu': False})
    data = {
        'comment': 'Real-data crop %s %s style=%s' % (a.world, a.crop, a.style),
        'label': a.label,
        'mapset': mapset,
        'width': x1 - x0 + 1,
        'height': y1 - y0 + 1,
        'cells': cells,
        'actors': actors,
        'objects': load_od(a.world + '/phi.od', x0, y0, x1, y1),
        'player': 'Neo',
        'style': a.style,
    }
    if a.chip_sheet:
        data['palette'] = sample_palette(a.chip_sheet)
        data['chip_sheet'] = a.chip_sheet.split('/')[-1]
    with open(a.out, 'w') as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
    print(a.out, data['width'], 'x', data['height'],
          'objects', len(data['objects']), 'mapset', mapset)


if __name__ == '__main__':
    main()
