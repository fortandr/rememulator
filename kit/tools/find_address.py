# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""Finds where a game keeps something in memory, from a capture (see mem.py).

  find_address.py follows-sprite <capture> --palette P [--scroll LO[,HI]] [--from F] [--to F]
      addresses whose value stays a fixed distance from the top-left of the sprites drawn in palette P.
      In a level that scrolls sideways a game usually keeps the place in the level, not on the screen: give the
      addresses (hex) of how far the level has scrolled and the x matches are made against that
  find_address.py agrees <capture> --palette P [--x LO[,HI]] [--y A] [--scroll LO[,HI]] [--lag N] [--from F] [--to F]
      checks addresses already found against the sprites on every frame, and lists the stretches of frames that
      do not fit, each of which a memory map has to explain (lag is 0 unless given; follows-sprite prints it)
  find_address.py changes-at <capture> F [F ...] [--from F] [--to F]
      addresses whose value changes on exactly those frames and no others
  find_address.py equals <capture> F=V [F=V ...]
      addresses holding value V at frame F, for every pair given (V in decimal, or hex with 0x)
  find_address.py counts <capture> up|down [--from F] [--to F]
      addresses that only ever go that way, at least four times
"""
import sys, numpy as np
import machine  # letters of any language can be printed, on Windows too
import mem

def follows_sprite(c, palette, start=0, end=None, share=0.6, scroll=None):
    """(axis, address, offset, lag, share of frames matching) for each address that follows the sprites."""
    both, addrs = mem.memory(c); oam = c['oam']; end = len(oam) if end is None else end
    frames, xs, ys = [], [], []
    for f in range(max(start, 1), end):
        s = oam[f]; on = (s[:, 0] < 0xEF) & (s[:, 2] & 3 == palette)
        if on.any(): frames.append(f); xs.append(int(s[on, 3].min())); ys.append(int(s[on, 0].min()))
    if len(frames) < 10: return []
    frames = np.array(frames); out = []; xs = np.array(xs)
    def scrolled(at): return c['ram'][at, scroll[0]].astype(int) + (256 * c['ram'][at, scroll[1]].astype(int) if len(scroll) > 1 else 0)
    for axis, seen in (('x', xs), ('y', np.array(ys))):
        if len(set(seen.tolist())) < 8: continue  # it has to move for a match to mean anything
        for lag in (0, 1):
            # A value held a frame before the sprite shows it goes with the scroll of that same frame.
            where = seen + scrolled(frames - lag) if scroll and axis == 'x' else seen
            diff = (both[frames - lag].astype(int) - where[:, None]) % 256
            for col in range(diff.shape[1]):
                if len(np.unique(both[frames, col])) <= 8: continue
                values, counts = np.unique(diff[:, col], return_counts=True)
                if counts.max() >= share * len(frames): out.append((axis, addrs[col], int(values[counts.argmax()]), lag, counts.max() / len(frames)))
    return sorted(out, key=lambda r: -r[4])

def agrees(c, palette, axis, addr, lag=0, scroll=None, start=0, end=None):
    """(offset, frames that fit, frames checked, [(first, last) of each stretch that does not fit]) for the value at
    `addr` (low byte, then a high byte if it has one) against the edge of the sprites drawn in that palette."""
    ram = c['ram'].astype(int); oam = c['oam']; end = len(oam) if end is None else end
    def wide(at, a): return ram[at, a[0]] + (256 * ram[at, a[1]] if len(a) > 1 else 0)
    rows, diffs = [], []
    for f in range(max(start, 1, lag), end):
        s = oam[f]; on = (s[:, 0] < 0xEF) & (s[:, 2] & 3 == palette)
        if not on.any(): continue
        seen = int(s[on, 3 if axis == 'x' else 0].min()) + (int(wide(f - lag, scroll)) if scroll and axis == 'x' else 0)
        rows.append(f); diffs.append((int(wide(f - lag, addr)) - seen) % (65536 if len(addr) > 1 else 256))
    if not rows: return (0, 0, 0, [])
    values, counts = np.unique(diffs, return_counts=True); offset = int(values[counts.argmax()])
    bad = [f for f, d in zip(rows, diffs) if d != offset]; stretches = []
    for f in bad:
        if stretches and f == stretches[-1][1] + 1: stretches[-1] = (stretches[-1][0], f)
        else: stretches.append((f, f))
    return (offset, len(rows) - len(bad), len(rows), stretches)

def changes_at(c, frames, start=1, end=None):
    both, addrs = mem.memory(c); end = len(both) if end is None else end
    changed = both[max(start, 1):end] != both[max(start, 1) - 1:end - 1]
    want = np.zeros(changed.shape[0], bool); want[[f - max(start, 1) for f in frames]] = True
    return [addrs[i] for i in np.flatnonzero((changed == want[:, None]).all(axis=0))]

def equals(c, pairs):
    both, addrs = mem.memory(c); ok = np.ones(both.shape[1], bool)
    for f, v in pairs.items(): ok &= both[f] == v
    return [addrs[i] for i in np.flatnonzero(ok)]

def counts(c, way, start=0, end=None, least=4):
    both, addrs = mem.memory(c); step = np.diff(both[start:end].astype(int), axis=0)
    if way == 'down': step = -step
    step = np.where(step < -128, step + 256, step)  # a counter that wraps is still counting
    return [addrs[i] for i in np.flatnonzero((step >= 0).all(axis=0) & ((step > 0).sum(axis=0) >= least))]

def main(a):
    def opt(name, default=None):
        if name in a: i = a.index(name); v = a[i + 1]; del a[i:i + 2]; return v if name in ('--scroll', '--x', '--y') else int(v, 0)
        return default
    if len(a) < 2: print(__doc__); return 1
    start, end, scroll = opt('--from', 0), opt('--to'), opt('--scroll'); what, c = a[0], mem.load(a[1])
    scroll = [int(x, 16) for x in scroll.split(',')] if scroll else None
    if what == 'follows-sprite':
        for axis, addr, off, lag, part in follows_sprite(c, opt('--palette', 0), start, end, scroll=scroll):
            print(f'{axis} 0x{addr:04x} offset {off} lag {lag} match {part:.2f}')
    elif what == 'agrees':
        palette, lag = opt('--palette', 0), opt('--lag', 0)
        for axis in 'xy':
            at = opt('--' + axis)
            if not at: continue
            off, fit, n, stretches = agrees(c, palette, axis, [int(x, 16) for x in at.split(',')], lag, scroll, start, end)
            print(f'{axis} offset {off}: {fit} of {n} frames fit' + ('' if not stretches else '; not on ' + ' '.join(str(a) if a == b else f'{a}-{b}' for a, b in stretches)))
    elif what == 'changes-at': print(' '.join(f'0x{x:04x}' for x in changes_at(c, [int(f) for f in a[2:]], max(start, 1), end)))
    elif what == 'equals': print(' '.join(f'0x{x:04x}' for x in equals(c, {int(p.split('=')[0]): int(p.split('=')[1], 0) for p in a[2:]})))
    elif what == 'counts': print(' '.join(f'0x{x:04x}' for x in counts(c, a[2], start, end)))
    else: print(__doc__); return 1
    return 0

if __name__ == '__main__': sys.exit(main(sys.argv[1:]))
