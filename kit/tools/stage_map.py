# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""Gathers a level's background tiles from a capture (see mem.py) while the game scrolls through it.

  stage_map.py <capture> --scroll LO[,HI] [--scroll-y LO[,HI] [--screen 240]] [--from F] [--to F] [--lag N]
               --out map.npy [--png map.png]

LO and HI are the addresses of the low and high byte of how far the level has scrolled across, in pixels (hex).
Without --scroll-y the level is taken to scroll sideways only, and the map is one row of 30 tiles for each 8-pixel
column of the level, -1 where a column was never on screen.
With --scroll-y, the addresses of how far it has scrolled down, the map is (columns, rows) with every tile placed
by both scrolls, -1 where never seen. Its high byte is taken to count whole screens of 240 pixels, which is how
the video chip wraps; --screen 256 is for a game that counts in 256s. A level that scrolls only up and down still
needs --scroll: give an address that stays 0.
Also prints how many places were seen holding more than one thing, which is how tiles that change during play
show up. --lag is how many frames after the scroll value the tile map is read (0 or 1, by how the game updates).
--png needs the Pillow package.
"""
import sys, collections, numpy as np
import machine  # letters of any language can be printed, on Windows too
import mem

def build(c, lo, hi=None, start=0, end=None, lag=0, ylo=None, yhi=None, screen=240):
    """Without ylo: (columns, 30) as described above. With ylo, the low byte of how far the level has scrolled
    down (and yhi, which counts whole screens of `screen` pixels): (columns, rows), every tile placed by both."""
    ram, nt = c['ram'].astype(int), c['nt']; end = len(ram) - lag if end is None else min(end, len(ram) - lag)
    seen = collections.defaultdict(collections.Counter); rows = np.arange(30) * 32
    for f in range(start, end):
        cam = ram[f, lo] + (256 * ram[f, hi] if hi is not None else 0)
        cols = range((cam + 7) // 8 + 1, (cam + 248) // 8)  # only columns wholly on screen
        if ylo is None:
            for col in cols: seen[col][nt[f + lag, col // 32 % 2, rows + col % 32].tobytes()] += 1
            continue
        down = ram[f, ylo] + (screen * ram[f, yhi] if yhi is not None else 0)
        for row in range((down + 7) // 8 + 1, (down + 232) // 8):  # and rows wholly on screen
            line = nt[f + lag, :, row % 30 * 32:row % 30 * 32 + 32]
            for col in cols: seen[col, row][int(line[col // 32 % 2 + 2 * (row // 30 % 2), col % 32])] += 1
    if ylo is None:
        out = np.full((max(seen) + 1 if seen else 0, 30), -1, np.int16)
        for col, kinds in seen.items(): out[col] = np.frombuffer(kinds.most_common(1)[0][0], np.uint8)
    else:
        out = np.full((max(k[0] for k in seen) + 1, max(k[1] for k in seen) + 1) if seen else (0, 0), -1, np.int16)
        for (col, row), kinds in seen.items(): out[col, row] = kinds.most_common(1)[0][0]
    return out, sum(len(k) > 1 for k in seen.values())

def main(a):
    def opt(name, default=None):
        if name in a: i = a.index(name); v = a[i + 1]; del a[i:i + 2]; return v
        return default
    scroll, out, down, screen = opt('--scroll'), opt('--out'), opt('--scroll-y'), int(opt('--screen', 240))
    if len(a) < 1 or not scroll or not out: print(__doc__); return 1
    at = [int(x, 16) for x in scroll.split(',')]; start, end, lag, png = int(opt('--from', 0)), opt('--to'), int(opt('--lag', 0)), opt('--png')
    dy = [int(x, 16) for x in down.split(',')] if down else [None]
    m, changed = build(mem.load(a[0]), at[0], at[1] if len(at) > 1 else None, start, int(end) if end else None, lag, dy[0], dy[1] if len(dy) > 1 else None, screen)
    np.save(out, m); known = [k for k in range(len(m)) if m[k, 0] >= 0]
    known = [k for k in range(len(m)) if (m[k] >= 0).any()]
    print(f'columns {known[0] if known else 0}..{known[-1] if known else 0}, seen {len(known)}, {"rows " + str(m.shape[1]) + ", " if down else ""}changed {changed}')
    if png:
        from PIL import Image
        Image.fromarray(np.where(m.T >= 0, m.T, 0).astype(np.uint8)).resize((len(m) * 4, m.shape[1] * 4), Image.NEAREST).save(png)
    return 0

if __name__ == '__main__': sys.exit(main(sys.argv[1:]))
