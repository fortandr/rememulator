// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
use kit_core::{emu::*, game::{Game, Memory, MemoryMut}, script, value::Value};

/// A game with no ROM that could match, for the checks that need none.
struct Nothing;
impl Game for Nothing {
    fn name(&self) -> &'static str { "the test game" }
    fn rom_sha1(&self) -> &'static [&'static str] { &["0000000000000000000000000000000000000000"] }
    fn snapshot(&self, _: &Memory) -> Value { Value::Map(vec![]) }
}

#[test]
fn refuses_an_unlisted_rom() {
    let Err(e) = Emu::from_bytes(&[0u8; 64], &Nothing) else { panic!("a ROM that is not listed was accepted") };
    assert!(matches!(e, EmuError::WrongRom { .. }));
    let message = e.to_string();
    assert!(message.contains("Expected the test game (SHA-1 0000000000000000000000000000000000000000 without its header), found "), "{message}");
}

#[test]
fn parses_a_script() {
    assert_eq!(script::parse("2 RIGHT+A\n1 -"), Ok(vec![RIGHT | A, RIGHT | A, 0]));
}

#[test]
fn memory_get_maps_ram_and_cart() {
    let mut ram = [0u8; 2048]; ram[5] = 7;
    let mut cart = vec![0u8; 8192]; cart[1] = 9;
    let m = Memory { ram: &ram, cart: &cart };
    assert_eq!((m.get(5), m.get(0x6001), m.get(0x805), m.get(0x8000)), (7, 9, 0, 0));
    assert_eq!(Memory { ram: &ram, cart: &[] }.get(0x6001), 0);
}

#[test]
fn memory_set_refuses_what_is_not_memory() {
    let mut ram = [0u8; 2048]; let mut cart = vec![0u8; 8192];
    let mut m = MemoryMut { ram: &mut ram, cart: &mut cart };
    assert!(!m.set(0x8000, 1)); assert!(m.set(0x10, 3)); assert!(m.set(0x7FFF, 4));
    assert_eq!((ram[0x10], cart[0x1FFF]), (3, 4));
    assert!(!MemoryMut { ram: &mut ram, cart: &mut [] }.set(0x6000, 1));
}

#[test]
fn game_defaults() {
    let ram = [0u8; 2048]; let m = Memory { ram: &ram, cart: &[] };
    assert_eq!(Nothing.song_request(&m), None);
    assert_eq!(Nothing.silenced(&m, 0xFFFF), [false; 4]);
    let mut r = [0u8; 2048];
    assert!(!Nothing.cheat("anything", 0, &mut MemoryMut { ram: &mut r, cart: &mut [] }));
    // The default level layout: two screens side by side, column 33 is column 1 of the second.
    assert_eq!(Nothing.background_column(&|a| (a & 0xFF) as u8, 33)[2], ((0x2400u16 + 2 * 32 + 1) & 0xFF) as u8);
}

fn one_sprite(y: u8, tile: u8, attr: u8, x: u8) -> Vec<u8> { let mut o = vec![0xFFu8; 256]; o[..4].copy_from_slice(&[y, tile, attr, x]); o }

#[test]
fn sprite_pixels_8x8() {
    let m = sprite_pixels(&one_sprite(20, 1, 0, 10), 8, &|a| if a == 0x1010 { 0xFF } else { 0 }, 0x1000, &[]);
    assert!((10..18).all(|x| m[21 * 256 + x]), "first row of the tile, one line below the y it names");
    assert!(!m[21 * 256 + 9] && !m[21 * 256 + 18] && !m[22 * 256 + 10] && !m[29 * 256 + 10]);
    assert_eq!(m.iter().filter(|p| **p).count(), 8);
}

#[test]
fn sprite_pixels_8x16_flipped() {
    let m = sprite_pixels(&one_sprite(20, 2, 0x80, 10), 16, &|a| if a == 0x20 { 0xFF } else { 0 }, 0x1000, &[]);
    assert!(m[36 * 256 + 10] && !m[21 * 256 + 10]);
    let skipped = sprite_pixels(&one_sprite(20, 2, 0x80, 10), 16, &|a| if a == 0x20 { 0xFF } else { 0 }, 0, &[[0, 0, 64, 64]]);
    assert!(skipped.iter().all(|p| !*p));
}

#[test]
fn script_second_controller() {
    assert_eq!(script::parse("2 A | B+LEFT"), Ok(vec![0x4201, 0x4201]));
    assert_eq!(script::parse("1 - | START\n1 A"), Ok(vec![0x0800, 1]));
    assert!(script::parse("1 A | B | A").is_err());
}

#[test]
fn fnv1a64_known_values() {
    assert_eq!(fnv1a64(&[b""]), 0xcbf29ce484222325);
    assert_eq!(fnv1a64(&[b"a"]), 0xaf63dc4c8601ec8c);
    assert_eq!(fnv1a64(&[b"foo", b"bar"]), 0x85944171f73967e8);
    assert_eq!(fnv1a64(&[b"foobar"]), 0x85944171f73967e8);
}
