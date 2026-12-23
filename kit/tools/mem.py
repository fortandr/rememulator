# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
"""Loads what a game's `capture` tool wrote: one row for each frame, the state after that frame's input.

  ram     (frames, 2048)   the console's own memory, CPU addresses $0000-$07FF
  cart    (frames, 8192)   cartridge RAM, CPU addresses $6000-$7FFF; no columns if the game has none
  oam     (frames, 64, 4)  the sprite table: y, tile, attributes, x
  nt      (frames, 4, 1024) the four background tile maps at $2000, $2400, $2800, $2C00 as the video chip sees them
  inputs  (frames,)        controller one in the low byte, controller two in the high byte
"""
import numpy as np, os

def load(folder):
    def read(name, kind=np.uint8):
        p = os.path.join(folder, name)
        return np.fromfile(p, kind) if os.path.exists(p) else np.zeros(0, kind)
    ram = read('ram.bin').reshape(-1, 2048); n = len(ram)
    return {'ram': ram, 'cart': read('cart.bin').reshape(n, -1), 'oam': read('oam.bin').reshape(n, 64, 4),
            'nt': read('nt.bin').reshape(n, 4, 1024), 'inputs': read('inputs.bin', np.uint16)}

def memory(c):
    """All writable memory side by side, and the CPU address of each column."""
    both = np.concatenate([c['ram'], c['cart']], axis=1)
    return both, [a for a in range(2048)] + [0x6000 + a for a in range(c['cart'].shape[1])]
