// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! Runs an unmodified NES game and gives read access to it. What a particular game's memory means is supplied
//! from outside, through `game::Game`.
pub mod emu;
pub mod script;
pub mod effects;
pub mod game;
pub mod pack;
pub mod value;
pub mod capture;
pub mod rom;
pub mod shapes;
