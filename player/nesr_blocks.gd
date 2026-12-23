# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends Prototype
## What the player shows for a ROM that has no pack: its pixel art stood out in 3D, with F3 for plain blocks and F1 for the original.
func _new_game() -> Object: return Console.new()
