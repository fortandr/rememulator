// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! Wraps the emulator core: ROM check, input, frame stepping, read access.
use crate::game::{Game, Memory, MemoryMut};
use tetanes_core::apu::Channel;
use sha1::{Digest, Sha1};
use std::path::Path;
use tetanes_core::{control_deck::{Config, ControlDeck}, input::{JoypadBtnState, Player}, prelude::RamState, video::VideoFilter};

/// Controller one in the low byte, controller two in the high byte, each with the bits below.
pub type Buttons = u16;
pub const RIGHT: Buttons = 0x80;
pub const LEFT: Buttons = 0x40;
pub const DOWN: Buttons = 0x20;
pub const UP: Buttons = 0x10;
pub const START: Buttons = 0x08;
pub const SELECT: Buttons = 0x04;
pub const B: Buttons = 0x02;
pub const A: Buttons = 0x01;

#[derive(Debug)]
pub enum EmuError {
    Io(std::io::Error),
    WrongRom { expected: String, found: String },
    Core(String),
}
impl std::fmt::Display for EmuError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::Io(e) => write!(f, "could not read the ROM: {e}"),
            Self::WrongRom { expected, found } => write!(f, "this is not the supported ROM. Expected {expected}, found {found}"),
            Self::Core(e) => write!(f, "emulator error: {e}"),
        }
    }
}
impl std::error::Error for EmuError {}

pub struct Emu { pub(crate) deck: ControlDeck, game: &'static dyn Game,
    /// The game's own sound effects not heard because new ones replace them. This changes only what is heard, never
    /// the game. The bits are the game's own, see `Game::silenced`.
    pub quiet: u16,
    /// The cartridge's RAM as of the last step, if the game says it uses any.
    cart: Vec<u8> }

/// The SHA-1 of a ROM file without its 16-byte header, as `Game::rom_sha1` and a pack's `rom_sha1` give it.
pub fn rom_sha1(rom: &[u8]) -> String { Sha1::digest(rom.get(16..).unwrap_or(&[])).iter().map(|b| format!("{b:02x}")).collect() }

impl Emu {
    pub fn load(path: &Path, game: &'static dyn Game) -> Result<Self, EmuError> {
        Self::from_bytes(&std::fs::read(path).map_err(EmuError::Io)?, game)
    }
    pub fn from_bytes(rom: &[u8], game: &'static dyn Game) -> Result<Self, EmuError> {
        let found = rom_sha1(rom);
        if !game.any_rom() && !game.rom_sha1().contains(&found.as_str()) { return Err(EmuError::WrongRom { expected: format!("{} (SHA-1 {} without its header)", game.name(), game.rom_sha1().join(" or ")), found }); }
        Self::unchecked(rom, game)
    }
    /// Starts a ROM without asking whether it is the game's. For tools that look at a ROM before a game exists
    /// (`rom.rs`); a game is always started with `load` or `from_bytes`.
    pub fn unchecked(rom: &[u8], game: &'static dyn Game) -> Result<Self, EmuError> {
        let cfg = Config::default().with_sram_dir(None).with_ram_state(RamState::AllZeros).with_run_ahead(0).with_filter(VideoFilter::Pixellate);
        let mut deck = ControlDeck::with_config(cfg);
        deck.load_rom(game.name(), &mut &rom[..]).map_err(|e| EmuError::Core(e.to_string()))?;
        let mut e = Self { deck, game, quiet: 0, cart: vec![] }; e.read_cart(); Ok(e)
    }
    pub fn step(&mut self, input: Buttons) -> Result<(), EmuError> {
        self.set_input(input);
        // Only when asked: the effects-only copy of the game sets its own channels and must not have them undone here.
        if self.quiet != 0 {
            let q = self.game.silenced(&self.memory(), self.quiet);
            let apu = &mut self.deck.bus_mut().apu;
            for (i, c) in [Channel::Pulse1, Channel::Pulse2, Channel::Triangle, Channel::Noise].into_iter().enumerate() { apu.set_channel_enabled(c, !q[i]); }
        }
        self.deck.clock_frame().map(|_| ()).map_err(|e| EmuError::Core(e.to_string()))?;
        self.read_cart();
        // The emulator does not report this itself: it sits on the halting instruction for ever, as the console would.
        let bus = self.deck.bus(); let next = bus.peek(bus.cpu.pc);
        if matches!(next, 0x02 | 0x12 | 0x22 | 0x32 | 0x42 | 0x52 | 0x62 | 0x72 | 0x92 | 0xB2 | 0xD2 | 0xF2) {
            return Err(EmuError::Core(format!("the game ran into an instruction that halts the console (${next:02X} at ${:04X})", bus.cpu.pc)));
        }
        Ok(())
    }
    fn read_cart(&mut self) {
        if self.game.uses_cart_ram() { let bus = self.deck.bus(); self.cart = (0x6000..=0x7FFFu16).map(|a| bus.peek(a)).collect(); }
    }
    /// The game's memory as its `Game` reads it.
    pub fn memory(&self) -> Memory<'_> { Memory { ram: self.deck.wram(), cart: &self.cart } }
    /// Empty unless the game says it uses cartridge RAM; then the 8 KB at $6000-$7FFF.
    pub fn cart_ram(&self) -> &[u8] { &self.cart }
    /// What the cartridge's battery keeps: the game's own saves. Empty for a cartridge without one.
    pub fn battery(&mut self) -> Vec<u8> { self.deck.sram().to_vec() }
    /// Puts back what `battery` gave, before the first step. False, and nothing changed, if it is not this cartridge's size.
    pub fn set_battery(&mut self, kept: &[u8]) -> bool {
        if kept.is_empty() || kept.len() != self.deck.sram().len() { return false; }
        self.deck.set_sram(kept); self.read_cart(); true
    }
    /// Which of the game's own sound effects are left out of what is heard (bits as `Game::silenced` takes), because new
    /// sounds play in their place. Taking one away gives its channels back at once.
    pub fn set_quiet(&mut self, which: u16) {
        if self.quiet & !which != 0 {
            let apu = &mut self.deck.bus_mut().apu;
            for c in [Channel::Pulse1, Channel::Pulse2, Channel::Triangle, Channel::Noise] { apu.set_channel_enabled(c, true); }
        }
        self.quiet = which;
    }
    pub fn set_input(&mut self, input: Buttons) {
        for (player, held) in [(Player::One, input & 0xFF), (Player::Two, input >> 8)] {
            let pad = self.deck.joypad_mut(player);
            for (bit, btn) in [(A, JoypadBtnState::A), (B, JoypadBtnState::B), (SELECT, JoypadBtnState::SELECT), (START, JoypadBtnState::START),
                (UP, JoypadBtnState::UP), (DOWN, JoypadBtnState::DOWN), (LEFT, JoypadBtnState::LEFT), (RIGHT, JoypadBtnState::RIGHT)] {
                pad.set_button(btn, held & bit != 0);
            }
        }
    }
    pub fn game(&self) -> &'static dyn Game { self.game }
    /// For scripted tests only: one of the game's own named writes to memory. False if the game has none by
    /// that name. Nothing in normal play calls this.
    pub fn cheat(&mut self, name: &str, arg: i64) -> bool {
        let g = self.game; let mut cart = std::mem::take(&mut self.cart); let before = cart.clone();
        let done = g.cheat(name, arg, &mut MemoryMut { ram: self.deck.wram_mut(), cart: &mut cart });
        self.write_cart(&before, cart); done
    }
    /// For scripted tests only: sets one byte at a CPU address, so a run can reach a late point without playing
    /// up to it. False, and nothing written, if the address is not the console's RAM or cartridge RAM the game
    /// says it uses. Nothing in normal play calls this.
    pub fn test_set(&mut self, addr: u16, to: u8) -> bool {
        let mut cart = std::mem::take(&mut self.cart); let before = cart.clone();
        let done = MemoryMut { ram: self.deck.wram_mut(), cart: &mut cart }.set(addr, to);
        self.write_cart(&before, cart) && done
    }
    /// Puts into the cartridge whatever a test write changed in our copy of its RAM. False if the cartridge did
    /// not take one of them (its RAM is switched off or missing); our copy then shows what is really there.
    fn write_cart(&mut self, before: &[u8], after: Vec<u8>) -> bool {
        let mut all = true;
        for (i, (a, b)) in before.iter().zip(&after).enumerate() { if a != b { all &= self.deck.bus_mut().poke(0x6000 + i as u16, *b); } }
        self.cart = after;
        if !all { self.read_cart(); }
        all
    }
    pub fn wram(&self) -> &[u8; 2048] { self.deck.wram() }
    pub fn oam(&self) -> &[u8] { &self.deck.bus().ppu.oamdata[0..256] }
    pub fn frame_rgba(&mut self) -> &[u8] { self.deck.frame_buffer() }
    /// One number for the game's whole state: the console's RAM, the cartridge RAM the game says it uses, and
    /// the sprite table. Two runs of the same inputs must give the same one. The algorithm is fixed (FNV-1a), so
    /// recorded hashes stay good across Rust releases and machines.
    pub fn state_hash(&self) -> u64 { fnv1a64(&[self.wram(), self.cart_ram(), self.oam()]) }
}

/// FNV-1a, 64 bits, over the parts in order as if they were one run of bytes.
pub fn fnv1a64(parts: &[&[u8]]) -> u64 {
    let mut h = 0xcbf29ce484222325u64;
    for b in parts.iter().flat_map(|p| p.iter()) { h = (h ^ u64::from(*b)).wrapping_mul(0x100000001b3); }
    h
}

/// Save states exist only for the offline script solver; the app never uses them.
impl Emu {
    pub fn save(&self) -> Vec<u8> { let mut v = vec![]; self.deck.serialize_state(&mut v).expect("save state"); v }
    pub fn restore(&mut self, s: &[u8]) { self.deck.deserialize_state(s).expect("load state"); self.read_cart(); }
}

/// Developer access for the analysis tools.
impl Emu {
    pub fn deck(&mut self) -> &mut ControlDeck { &mut self.deck }
    /// Byte of background tile map memory as the NES video chip sees it ($2000-$2FFF).
    pub fn nametable(&self, addr: u16) -> u8 { self.deck.bus().memory.chr_peek(addr) }
}

impl Emu {
    /// Sound produced by the last frame, at 48,000 samples per second.
    pub fn audio(&self) -> &[f32] { self.deck.audio_samples() }

    /// 8 or 16: how tall the game's sprites are just now, from the video chip's control register.
    /// "NTSC (60 Hz)", "PAL (50 Hz)" or "Dendy (50 Hz)", as the emulator judged from the file.
    pub fn region(&self) -> &'static str {
        use tetanes_core::common::NesRegion::*;
        match self.deck.region() { Pal => "PAL (50 Hz)", Dendy => "Dendy (50 Hz)", _ => "NTSC (60 Hz)" }
    }
    /// How far the background is scrolled past a whole tile, across and down (0 to 7 each), at the end of the frame.
    pub fn fine_scroll(&self) -> (i32, i32) {
        let s = &self.deck.bus().ppu.scroll;
        (i32::from(s.fine_x), i32::from(s.t >> 12 & 7))
    }
    /// Whether the game hides the left 8 pixels of its background, as many do to cover tiles arriving at the edge.
    pub fn left_edge_hidden(&self) -> bool { !self.deck.bus().ppu.show_left_bg() }
    /// The 32 colors in use, as RGBA (four bytes each) and as the console's own color numbers: sixteen for the
    /// background, then sixteen for sprites.
    pub fn palette(&self) -> (Vec<u8>, Vec<u8>) {
        let (mut rgba, mut colors) = (vec![0u8; 32 * 4], vec![0u8; 32]);
        self.deck.bus().ppu.load_palettes(&mut rgba, &mut colors);
        (rgba, colors)
    }
    pub fn sprite_height(&self) -> u8 { self.deck.bus().ppu.ctrl_spr_height as u8 }
    /// Where 8-pixel-tall sprites take their graphics from.
    pub fn sprite_table(&self) -> u16 { self.deck.bus().ppu.ctrl_spr_select }
    /// True where one of the current sprites has a solid pixel; see `sprite_pixels`.
    pub fn sprite_mask(&self, skip: &[[i32; 4]]) -> Vec<bool> {
        let ppu = &self.deck.bus().ppu;
        sprite_pixels(self.oam(), self.sprite_height(), &|a| self.nametable(a), ppu.ctrl_spr_select, skip)
    }
    /// Sprites drawn from the current sprite table, colored from the current picture.
    pub fn sprite_layer(&mut self, skip: &[[i32; 4]]) -> Vec<u8> {
        let mask = self.sprite_mask(skip);
        let picture = self.frame_rgba();
        let mut out = vec![0u8; picture.len()];
        for (i, _) in mask.iter().enumerate().filter(|(_, on)| **on) { out[i * 4..i * 4 + 4].copy_from_slice(&picture[i * 4..i * 4 + 4]); }
        out
    }
}

/// A 256x240 grid, true where a sprite in the table `oam` has a solid pixel. `height` is 8 or 16. `chr` reads a
/// byte of graphics memory; `table_8x8` is where 8-pixel-tall sprites take their graphics from ($0000 or $1000;
/// 16-pixel-tall ones say so themselves). Sprites whose top-left corner is inside one of the `skip` rectangles
/// (x, y, width, height) are left out.
pub fn sprite_pixels(oam: &[u8], height: u8, chr: &dyn Fn(u16) -> u8, table_8x8: u16, skip: &[[i32; 4]]) -> Vec<bool> {
    let mut out = vec![false; 256 * 240];
    let height = i32::from(height);
    for s in oam.chunks_exact(4) {
        let (top, left) = (i32::from(s[0]), i32::from(s[3]));
        if top >= 0xEF || skip.iter().any(|r| left >= r[0] && left < r[0] + r[2] && top >= r[1] && top < r[1] + r[3]) { continue; }
        for row in 0..height {
            let r = (if s[2] & 0x80 != 0 { height - 1 - row } else { row }) as u16;
            let tile = if height == 16 { u16::from(s[1] & 1) * 0x1000 + u16::from(s[1] & 0xFE) * 16 + (r / 8) * 16 + r % 8 }
                else { table_8x8 + u16::from(s[1]) * 16 + r };
            let (lo, hi) = (chr(tile), chr(tile + 8));
            for col in 0..8 {
                let bit = if s[2] & 0x40 != 0 { col } else { 7 - col };
                let (x, y) = (left + col, top + 1 + row);
                if (lo >> bit | hi >> bit) & 1 == 0 || x > 255 || y > 239 { continue; }
                out[(y * 256 + x) as usize] = true;
            }
        }
    }
    out
}

impl Emu {
    /// The current picture with the sprites taken out: every pixel under a solid sprite pixel is drawn again from
    /// video memory (see `redraw_background`), and the rest is the picture as the game drew it.
    pub fn background_picture(&mut self) -> Vec<u8> {
        let mask = self.sprite_mask(&[]);
        let mut out = self.frame_rgba().to_vec();
        if mask.iter().any(|m| *m) {
            let bg = self.redraw_background();
            for (i, _) in mask.iter().enumerate().filter(|(_, on)| **on) { out[i * 4..i * 4 + 4].copy_from_slice(&bg[i * 4..i * 4 + 4]); }
        }
        out
    }
    /// The whole background drawn from video memory as it stands at the end of the frame: tile maps, their
    /// colors, the palette and the scroll position. Where a game changes the scroll, the graphics or the palette
    /// part-way down the screen (a status bar, say), the part drawn under the earlier setting comes out wrong.
    pub fn redraw_background(&self) -> Vec<u8> {
        let ppu = &self.deck.bus().ppu;
        let (mut swatches, mut colors) = (vec![0u8; 32 * 4], vec![0u8; 32]);
        ppu.load_palettes(&mut swatches, &mut colors);
        let t = ppu.scroll.t;
        let left = i32::from(t & 31) * 8 + i32::from(ppu.scroll.fine_x) + i32::from(t >> 10 & 1) * 256;
        let top = i32::from(t >> 5 & 31) * 8 + i32::from(t >> 12 & 7) + i32::from(t >> 11 & 1) * 240;
        let mut out = vec![0u8; 256 * 240 * 4];
        for y in 0..240i32 {
            for x in 0..256i32 {
                let (wx, wy) = ((left + x) % 512, (top + y) % 480);
                let table = 0x2000 + (wx / 256) as u16 * 0x400 + (wy / 240) as u16 * 0x800;
                let (col, row) = ((wx % 256 / 8) as u16, (wy % 240 / 8) as u16);
                let tile = u16::from(self.nametable(table + row * 32 + col));
                let line = ppu.ctrl_bg_select + tile * 16 + (wy % 240 % 8) as u16;
                let bit = 7 - (wx % 8) as u8;
                let pixel = (self.nametable(line) >> bit & 1) | (self.nametable(line + 8) >> bit & 1) << 1;
                let attr = self.nametable(table + 0x3C0 + row / 4 * 8 + col / 4) >> ((row & 2) << 1 | (col & 2)) & 3;
                let shown = ppu.show_bg() && (x >= 8 || ppu.show_left_bg());
                let color = usize::from(colors[if pixel == 0 || !shown { 0 } else { usize::from(attr * 4 + pixel) }] & 0x3F);
                let i = ((y * 256 + x) * 4) as usize;
                out[i..i + 3].copy_from_slice(&tetanes_core::ppu::Ppu::NTSC_PALETTE[color * 3..color * 3 + 3]);
                out[i + 3] = 255;
            }
        }
        out
    }
}
