// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! Sound effects without the music.
//!
//! Music and effects share the NES sound channels, so they cannot be separated afterwards. Instead
//! a second, hidden copy of the game gets the same inputs, and any channel that is playing music
//! in a given frame is muted in that copy. Muting changes only what is heard, so the copy runs
//! with exactly the same timing as the real game. Neither game's memory is ever changed.
use crate::emu::{Buttons, Emu, EmuError};
use crate::game::Game;
use tetanes_core::apu::Channel;

pub struct EffectsOnly { copy: Emu, song: u8 }

impl EffectsOnly {
    pub fn from_bytes(rom: &[u8], game: &'static dyn Game) -> Result<Self, EmuError> { Ok(Self { copy: Emu::from_bytes(rom, game)?, song: 0 }) }
    /// Call after stepping the real game, with the same input.
    pub fn step(&mut self, input: Buttons, real: &Emu) -> Result<(), EmuError> {
        let game = real.game();
        let effects = game.channels_playing_effects(&real.memory());
        let sampled = game.sample_is_effect(&real.memory());
        let muting = game.replaced_songs().contains(&self.song);
        let replaced = game.silenced(&real.memory(), real.quiet);
        let apu = &mut self.copy.deck().bus_mut().apu;
        for (i, c) in [Channel::Pulse1, Channel::Pulse2, Channel::Triangle, Channel::Noise].into_iter().enumerate() {
            apu.set_channel_enabled(c, (!muting || effects[i]) && !replaced[i]);
        }
        apu.set_channel_enabled(Channel::Dmc, !muting || sampled);
        if let Some(s) = game.song_request(&real.memory()) { self.song = s; }
        self.copy.step(input)
    }
    /// Tests only: the same named write as `Emu::cheat`, so that the copy stays in step with a scripted run.
    pub fn cheat(&mut self, name: &str, arg: i64) -> bool { self.copy.cheat(name, arg) }
    /// Tests only: the same write as `Emu::test_set`.
    pub fn test_set(&mut self, addr: u16, to: u8) -> bool { self.copy.test_set(addr, to) }
    /// The same saves as the real game was given (`Emu::set_battery`), or the two would not play alike.
    pub fn set_battery(&mut self, kept: &[u8]) -> bool { self.copy.set_battery(kept) }
    /// The song the game last asked for.
    pub fn song(&self) -> u8 { self.song }
    pub fn audio(&self) -> &[f32] { self.copy.audio() }
    pub fn in_step_with(&self, real: &Emu) -> bool { self.copy.state_hash() == real.state_hash() }
}
