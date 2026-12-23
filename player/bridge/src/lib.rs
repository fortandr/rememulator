// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! The shared player's Godot class. It is no one game: a pack's `pack.json` tells it which game it is running
//! (`configure`), and with no pack it takes any ROM and shows it as plain blocks.
kit_bridge::game_class!(Console, &kit_core::rom::UNKNOWN);
