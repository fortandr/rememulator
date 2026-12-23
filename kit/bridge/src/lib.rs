// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! Everything a game needs to show itself to Godot. A game's own extension declares one Godot class that owns
//! a `Session` and passes each call through. Nothing here can write to game memory outside the two calls
//! marked for scripted tests.
use godot::prelude::*;
use kit_core::{effects::EffectsOnly, emu::Emu, game::Game, value::Value};

/// A game's snapshot as Godot reads it: a map becomes a Dictionary, a list an Array.
pub fn to_variant(v: &Value) -> Variant {
    match v {
        Value::Bool(b) => b.to_variant(),
        Value::Int(i) => i.to_variant(),
        Value::Str(s) => GString::from(*s).to_variant(),
        Value::List(l) => l.iter().map(to_variant).collect::<VarArray>().to_variant(),
        Value::Map(m) => { let mut d = VarDictionary::new(); for (k, v) in m { d.set(*k, &to_variant(v)); } d.to_variant() }
    }
}

/// The running game and the hidden copy of it that yields sound effects without music.
pub struct Session { game: &'static dyn Game, emu: Option<Emu>, effects: Option<EffectsOnly>, diorama: kit_core::shapes::Diorama,
    /// Only a scripted test run may write to the game's memory.
    scripted: bool,
    /// The loaded ROM's SHA-1 without its header, and why the game stopped, if it did.
    sha1: String, stopped: String }

impl Session {
    pub fn new(game: &'static dyn Game) -> Self { Self { game, emu: None, effects: None, diorama: Default::default(), scripted: false, sha1: String::new(), stopped: String::new() } }
    /// For the shared player: takes what a pack's `pack.json` says about its game (which ROMs, and the sound
    /// facts) in place of the game this class was built with. Call it before loading a ROM. Returns an empty
    /// string, or what is wrong with the text.
    pub fn configure(&mut self, pack_json: GString) -> GString {
        match kit_core::pack::DataGame::from_json(&pack_json.to_string()) {
            Ok(g) => { self.game = g; self.emu = None; self.effects = None; GString::new() }
            Err(e) => GString::from(e.as_str()),
        }
    }
    fn start(&mut self, rom: &[u8]) -> GString {
        match (Emu::from_bytes(rom, self.game), EffectsOnly::from_bytes(rom, self.game)) {
            (Ok(e), Ok(f)) => { self.sha1 = kit_core::emu::rom_sha1(rom); self.stopped.clear(); self.emu = Some(e); self.effects = Some(f); let layers = self.diorama.layers; self.diorama = Default::default(); self.diorama.layers = layers; GString::new() }
            (Err(e), _) | (_, Err(e)) => GString::from(e.to_string().as_str()),
        }
    }
    /// Returns an empty string on success, otherwise a message for the player.
    pub fn load_rom(&mut self, path: GString) -> GString {
        match std::fs::read(path.to_string()) {
            Ok(b) => self.start(&b),
            Err(e) => GString::from(format!("could not read the ROM: {e}").as_str()),
        }
    }
    pub fn load_rom_bytes(&mut self, rom: PackedByteArray) -> GString { self.start(rom.as_slice()) }
    /// The last frame's sound effects without the music.
    pub fn effects_audio(&self) -> PackedVector2Array {
        self.effects.as_ref().map(|e| e.audio().iter().map(|s| Vector2::new(*s, *s)).collect()).unwrap_or_default()
    }
    /// Which of the game's own sound effects are silenced because new ones play in their place. The bits are
    /// the game's own.
    pub fn quiet(&mut self, which: i64) { if let Some(e) = &mut self.emu { e.set_quiet(which as u16); } }
    pub fn effects_in_step(&self) -> bool { matches!((&self.emu, &self.effects), (Some(r), Some(f)) if f.in_step_with(r)) }
    /// `buttons`: controller one in the low byte, controller two in the next.
    pub fn step(&mut self, buttons: i64) -> bool {
        let (Some(e), Some(f)) = (&mut self.emu, &mut self.effects) else { return false };
        match e.step(buttons as u16).and_then(|()| f.step(buttons as u16, e)) {
            Ok(()) => true,
            Err(why) => { self.stopped = why.to_string(); false }
        }
    }
    /// Why `step` last returned false. Empty if it never has.
    pub fn stopped(&self) -> GString { GString::from(self.stopped.as_str()) }
    /// The loaded ROM's SHA-1 without its header.
    pub fn rom_sha1(&self) -> GString { GString::from(self.sha1.as_str()) }
    /// What the cartridge's battery keeps, for the player to store: the game's own saves. Empty without a battery.
    pub fn battery(&mut self) -> PackedByteArray { self.emu.as_mut().map(|e| PackedByteArray::from(e.battery().as_slice())).unwrap_or_default() }
    /// Puts stored saves back, into the game and its hidden copy. Only before the first step. False if they do not fit.
    pub fn set_battery(&mut self, kept: PackedByteArray) -> bool {
        let (Some(e), Some(f)) = (&mut self.emu, &mut self.effects) else { return false };
        e.set_battery(kept.as_slice()) && f.set_battery(kept.as_slice())
    }
    pub fn picture(&mut self) -> PackedByteArray { self.emu.as_mut().map(|e| PackedByteArray::from(e.frame_rgba())).unwrap_or_default() }
    /// The picture with the sprites taken out, 256x240 RGBA. Exact unless the game changes scroll, graphics or
    /// palette part-way down the screen; then pixels under sprites in the earlier part are wrong.
    pub fn background_picture(&mut self) -> PackedByteArray { self.emu.as_mut().map(|e| PackedByteArray::from(e.background_picture().as_slice())).unwrap_or_default() }
    /// How far each pixel of the background stands out in the pixel-art view, 256x240, one byte each: 0 where
    /// nothing is drawn, up to 255 for the level itself. Learned from the picture as the game is played; call it
    /// once a frame. See `kit_core::shapes::Diorama`.
    pub fn heights(&mut self) -> PackedByteArray { let d = &mut self.diorama; self.emu.as_mut().map(|e| PackedByteArray::from(e.heights(d).as_slice())).unwrap_or_default() }
    /// Whether `heights` also guesses which tiles are scenery and sets them back. Off unless asked for.
    pub fn set_layers(&mut self, on: bool) { self.diorama.layers = on; }
    pub fn audio(&mut self) -> PackedVector2Array {
        self.emu.as_ref().map(|e| e.audio().iter().map(|s| Vector2::new(*s, *s)).collect()).unwrap_or_default()
    }
    /// One column of background tiles, as the game lays its level out.
    pub fn background(&self, column: i64) -> PackedByteArray {
        self.emu.as_ref().map(|e| PackedByteArray::from(&self.game.background_column(&|a| e.nametable(a), column as u16)[..])).unwrap_or_default()
    }
    /// The current frame as plain shapes, ten numbers each: 0 for a background tile, 1 for a sprite or 2 for the
    /// color behind everything (always first), then x, y,
    /// width, height (picture pixels), red, green, blue, how much of it is filled (0 to 255), and 1 if it stands
    /// out from a far layer. See `kit_core::shapes`.
    pub fn shapes(&mut self) -> PackedInt32Array {
        let Some(e) = &mut self.emu else { return PackedInt32Array::new() };
        let (tiles, sprites) = e.shapes();
        let (rgba, _) = e.palette();
        let mut out = Vec::with_capacity((tiles.len() + sprites.len() + 1) * 10);
        out.extend([2, 0, 0, 256, 240, i32::from(rgba[0]), i32::from(rgba[1]), i32::from(rgba[2]), 255, 0]);
        for (kind, list) in [(0, tiles), (1, sprites)] { for s in list {
            out.extend([kind, i32::from(s.x), i32::from(s.y), i32::from(s.w), i32::from(s.h), i32::from(s.rgb[0]), i32::from(s.rgb[1]), i32::from(s.rgb[2]), i32::from(s.cover), i32::from(s.raised)]);
        } }
        PackedInt32Array::from(out.as_slice())
    }
    /// One byte of the game's memory, by CPU address: the console's own RAM, or cartridge RAM if the game uses it.
    /// Reading changes nothing, so this is allowed in live play.
    pub fn peek(&self, addr: i64) -> i64 { self.emu.as_ref().map(|e| i64::from(e.memory().get(addr as u16))).unwrap_or(0) }
    /// The console's own 2 KB of RAM, $0000-$07FF, as it stands after the last frame. A copy: changing it changes
    /// nothing in the game. This is what a pack's script reads the game's facts from.
    pub fn ram(&self) -> PackedByteArray { self.emu.as_ref().map(|e| PackedByteArray::from(&e.wram()[..])).unwrap_or_default() }
    pub fn sprites(&self) -> PackedByteArray { self.emu.as_ref().map(|e| PackedByteArray::from(e.oam())).unwrap_or_default() }
    /// The original sprites on an otherwise transparent 256x240 image, leaving out any whose
    /// top-left corner is inside one of the `skip` rectangles (x, y, width, height).
    pub fn sprite_layer(&mut self, skip: PackedInt32Array) -> PackedByteArray {
        let Some(e) = &mut self.emu else { return PackedByteArray::new() };
        let skip: Vec<[i32; 4]> = skip.as_slice().chunks_exact(4).map(|c| [c[0], c[1], c[2], c[3]]).collect();
        PackedByteArray::from(e.sprite_layer(&skip).as_slice())
    }
    /// Says whether this is a scripted test run. Until it is called with true, `test_set` and `cheat` do nothing.
    pub fn scripted(&mut self, on: bool) { self.scripted = on; }
    /// For scripted tests only: sets one byte at a CPU address in the game and in its hidden copy. False, and
    /// nothing written, outside a scripted run or when the address is not memory the game can write.
    pub fn test_set(&mut self, at: i64, to: i64) -> bool {
        let (true, Some(e), Some(f)) = (self.scripted, &mut self.emu, &mut self.effects) else { return false };
        let Ok(at) = u16::try_from(at) else { return false };
        f.test_set(at, to as u8); e.test_set(at, to as u8)
    }
    /// For scripted tests only: one of the game's own named writes, made to the game and to its hidden copy.
    /// False outside a scripted run, with no game, or for a name the game does not know.
    pub fn cheat(&mut self, name: GString, arg: i64) -> bool {
        let (true, Some(e), Some(f)) = (self.scripted, &mut self.emu, &mut self.effects) else { return false };
        let name = name.to_string();
        f.cheat(&name, arg); e.cheat(&name, arg)
    }
    pub fn state_hash(&self) -> GString { GString::from(self.emu.as_ref().map(|e| format!("{:016x}", e.state_hash())).unwrap_or_default().as_str()) }
    pub fn snapshot(&self) -> VarDictionary {
        let Some(e) = &self.emu else { return VarDictionary::new() };
        match &self.game.snapshot(&e.memory()) {
            Value::Map(m) => { let mut d = VarDictionary::new(); for (k, v) in m { d.set(*k, &to_variant(v)); } d }
            _ => VarDictionary::new(),
        }
    }
}

/// Declares a game's whole Godot extension: `kit_bridge::game_class!(MyGame, &my_core::GAME);` makes the
/// extension's entry point and a Godot class `MyGame` with every `Session` call. The game's crate needs the
/// `godot` crate among its own dependencies, at the version this crate uses.
#[macro_export]
macro_rules! game_class {
    ($name:ident, $game:expr) => {
        mod kit_game_class {
            use godot::prelude::*;
            struct Extension;
            #[gdextension]
            unsafe impl ExtensionLibrary for Extension {}

            #[derive(GodotClass)]
            #[class(base = RefCounted)]
            struct $name { s: $crate::Session }

            #[godot_api]
            impl IRefCounted for $name {
                fn init(_base: Base<RefCounted>) -> Self { Self { s: $crate::Session::new($game) } }
            }

            #[godot_api]
            impl $name {
                #[func] fn configure(&mut self, pack_json: GString) -> GString { self.s.configure(pack_json) }
                #[func] fn load_rom(&mut self, path: GString) -> GString { self.s.load_rom(path) }
                #[func] fn load_rom_bytes(&mut self, rom: PackedByteArray) -> GString { self.s.load_rom_bytes(rom) }
                #[func] fn step(&mut self, buttons: i64) -> bool { self.s.step(buttons) }
                #[func] fn stopped(&self) -> GString { self.s.stopped() }
                #[func] fn rom_sha1(&self) -> GString { self.s.rom_sha1() }
                #[func] fn battery(&mut self) -> PackedByteArray { self.s.battery() }
                #[func] fn set_battery(&mut self, kept: PackedByteArray) -> bool { self.s.set_battery(kept) }
                #[func] fn snapshot(&self) -> VarDictionary { self.s.snapshot() }
                #[func] fn picture(&mut self) -> PackedByteArray { self.s.picture() }
                #[func] fn background_picture(&mut self) -> PackedByteArray { self.s.background_picture() }
                #[func] fn heights(&mut self) -> PackedByteArray { self.s.heights() }
                #[func] fn set_layers(&mut self, on: bool) { self.s.set_layers(on) }
                #[func] fn audio(&mut self) -> PackedVector2Array { self.s.audio() }
                #[func] fn effects_audio(&self) -> PackedVector2Array { self.s.effects_audio() }
                #[func] fn effects_in_step(&self) -> bool { self.s.effects_in_step() }
                #[func] fn quiet(&mut self, which: i64) { self.s.quiet(which) }
                #[func] fn background(&self, column: i64) -> PackedByteArray { self.s.background(column) }
                #[func] fn sprites(&self) -> PackedByteArray { self.s.sprites() }
                #[func] fn peek(&self, addr: i64) -> i64 { self.s.peek(addr) }
                #[func] fn ram(&self) -> PackedByteArray { self.s.ram() }
                #[func] fn shapes(&mut self) -> PackedInt32Array { self.s.shapes() }
                #[func] fn sprite_layer(&mut self, skip: PackedInt32Array) -> PackedByteArray { self.s.sprite_layer(skip) }
                #[func] fn state_hash(&self) -> GString { self.s.state_hash() }
                #[func] fn scripted(&mut self, on: bool) { self.s.scripted(on) }
                #[func] fn test_set(&mut self, at: i64, to: i64) -> bool { self.s.test_set(at, to) }
                #[func] fn cheat(&mut self, name: GString, arg: i64) -> bool { self.s.cheat(name, arg) }
            }
        }
    };
}
