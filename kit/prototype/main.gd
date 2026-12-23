# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
extends Prototype
## The prototype as it is before anything is known about the game. A game of your own starts as a copy of this
## folder: its main script extends Prototype too, and replaces the plain shapes one kind of thing at a time.
func _new_game() -> Object: return AnyGame.new()
