// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! What one game tells the kit about itself. The only place a game's memory addresses are used is its own
//! implementation of this.
use crate::value::Value;

/// The game's memory as it reads it: the console's own 2 KB, and the cartridge's RAM if the game says it has any.
#[derive(Clone, Copy)]
pub struct Memory<'a> { pub ram: &'a [u8; 2048], pub cart: &'a [u8] }
impl Memory<'_> {
    /// The byte at a CPU address: $0000-$07FF is the console's RAM, $6000-$7FFF the cartridge's. Anything else is 0.
    pub fn get(&self, addr: u16) -> u8 {
        match addr { 0..=0x7FF => self.ram[addr as usize], 0x6000..=0x7FFF => self.cart.get(addr as usize - 0x6000).copied().unwrap_or(0), _ => 0 }
    }
}
/// The same memory, for the writes scripted tests make.
pub struct MemoryMut<'a> { pub ram: &'a mut [u8; 2048], pub cart: &'a mut [u8] }
impl MemoryMut<'_> {
    /// False, and nothing written, when the address is not memory the game can write.
    pub fn set(&mut self, addr: u16, to: u8) -> bool {
        match addr {
            0..=0x7FF => { self.ram[addr as usize] = to; true }
            0x6000..=0x7FFF => self.cart.get_mut(addr as usize - 0x6000).map(|b| *b = to).is_some(),
            _ => false,
        }
    }
}

/// Only the first three are required. The rest default to "this game has none".
pub trait Game: Sync {
    /// Completes "Expected … (SHA-1 … without its header)" when another file is refused.
    fn name(&self) -> &'static str;
    /// SHA-1 of each accepted ROM, without its 16-byte header, in lower-case hex.
    fn rom_sha1(&self) -> &'static [&'static str];
    /// What is happening this frame.
    fn snapshot(&self, m: &Memory) -> Value;
    /// True only for a stand-in that is not any one game (the prototype): every ROM is accepted.
    fn any_rom(&self) -> bool { false }
    /// Whether the game keeps anything in cartridge RAM ($6000-$7FFF). If so it is given in `Memory::cart` and
    /// counted in the state hash.
    fn uses_cart_ram(&self) -> bool { false }
    /// The song the game is asking for on this frame, if any.
    fn song_request(&self, _m: &Memory) -> Option<u8> { None }
    /// Songs that have a replacement, so the original is left out of what is heard with it.
    fn replaced_songs(&self) -> &'static [u8] { &[] }
    /// Pulse 1, pulse 2, triangle, noise: true where a sound effect has taken the channel from the music.
    fn channels_playing_effects(&self, _m: &Memory) -> [bool; 4] { [false; 4] }
    /// True while the sampled-sound channel plays one of the game's effects rather than the music's drums.
    fn sample_is_effect(&self, _m: &Memory) -> bool { false }
    /// Pulse 1, pulse 2, triangle, noise: true where one of the game's own effects named by the bits of `which`
    /// is asked for or sounding, so the channel can be left out of what is heard.
    fn silenced(&self, _m: &Memory, _which: u16) -> [bool; 4] { [false; 4] }
    /// One 8-pixel-wide column of background tiles in level coordinates. `read` gives a byte of video memory.
    /// The default is a level that scrolls sideways through the two tile maps in turn.
    fn background_column(&self, read: &dyn Fn(u16) -> u8, column: u16) -> [u8; 30] {
        std::array::from_fn(|row| read(0x2000 + (column / 32 % 2) * 0x400 + row as u16 * 32 + column % 32))
    }
    /// For scripted tests only: a named write to memory, such as handing the player an item exactly as the
    /// game's own code would. Returns false for a name it does not know.
    fn cheat(&self, _name: &str, _arg: i64, _m: &mut MemoryMut) -> bool { false }
}
