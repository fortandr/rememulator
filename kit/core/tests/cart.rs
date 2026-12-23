// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! Cartridge RAM and the capture tool, on a ROM made here: a few instructions that store $5A at $6000 and stop.
use kit_core::{capture, emu::*, game::{Game, Memory, MemoryMut}, value::Value};
use sha1::{Digest, Sha1};

struct Tiny { sha: &'static [&'static str] }
impl Game for Tiny {
    fn name(&self) -> &'static str { "the test ROM" }
    fn rom_sha1(&self) -> &'static [&'static str] { self.sha }
    fn snapshot(&self, m: &Memory) -> Value { Value::Map(vec![("saved", m.get(0x6000).into())]) }
    fn uses_cart_ram(&self) -> bool { true }
    fn cheat(&self, name: &str, arg: i64, m: &mut MemoryMut) -> bool { name == "mark" && m.set(0x11, arg as u8) && m.set(0x6011, arg as u8) }
}
fn rom() -> Vec<u8> {
    let mut r = b"NES\x1a\x01\x01\x00\x00".to_vec(); r.resize(16, 0);
    let mut prg = vec![0xEAu8; 0x4000];
    prg[..11].copy_from_slice(&[0xA9, 0x5A, 0x8D, 0x00, 0x60, 0xEA, 0xEA, 0xEA, 0x4C, 0x08, 0xC0]); // LDA #$5A; STA $6000; JMP self
    prg[0x3FFA..].copy_from_slice(&[0x08, 0xC0, 0x00, 0xC0, 0x08, 0xC0]);
    r.extend(prg); r.extend(vec![0u8; 0x2000]); r
}
fn game() -> &'static Tiny {
    let sha: String = Sha1::digest(&rom()[16..]).iter().map(|b| format!("{b:02x}")).collect();
    Box::leak(Box::new(Tiny { sha: Box::leak(Box::new([&*Box::leak(sha.into_boxed_str())])) }))
}
fn started() -> Emu { let mut e = Emu::from_bytes(&rom(), game()).unwrap(); for _ in 0..3 { e.step(0).unwrap(); } e }

#[test]
fn cart_ram_is_read() {
    let e = started();
    assert_eq!((e.cart_ram().len(), e.memory().get(0x6000), e.memory().get(0x6001)), (8192, 0x5A, 0));
}

#[test]
fn a_test_write_to_cart_ram_stays_and_is_hashed() {
    let mut e = started(); let before = e.state_hash();
    assert!(e.test_set(0x6002, 7));
    assert_ne!(e.state_hash(), before);
    e.step(0).unwrap();
    assert_eq!(e.memory().get(0x6002), 7, "the write must have reached the cartridge, not only our copy");
    assert!(e.cheat("mark", 9)); e.step(0).unwrap();
    assert_eq!((e.memory().get(0x11), e.memory().get(0x6011)), (9, 9));
    assert!(!e.test_set(0x8000, 1) && !e.test_set(0x4020, 1));
}

#[test]
fn restore_refreshes_cart_ram() {
    let mut e = started(); let (saved, hash) = (e.save(), e.state_hash());
    e.test_set(0x6003, 9); e.step(0).unwrap();
    e.restore(&saved);
    assert_eq!((e.memory().get(0x6003), e.state_hash()), (0, hash));
}

#[test]
fn capture_writes_every_frame_and_sets_when_the_app_does() {
    let d = std::env::temp_dir().join(format!("kit-capture-test-{}", std::process::id()));
    std::fs::create_dir_all(&d).unwrap();
    std::fs::write(d.join("t.nes"), rom()).unwrap(); std::fs::write(d.join("t.txt"), "4 -\n1 A | B\n").unwrap();
    let a = |s: &str| s.to_string(); let p = |s: &str| d.join(s).to_string_lossy().to_string();
    let n = capture::run(game(), &[p("t.nes"), p("t.txt"), p("out"), a("--set"), a("10=07@2"), a("--cheat"), a("mark=5@3")]).unwrap();
    assert_eq!(n, 5);
    let read = |f: &str| std::fs::read(d.join("out").join(f)).unwrap();
    let (ram, cart) = (read("ram.bin"), read("cart.bin"));
    assert_eq!((ram.len(), cart.len(), read("oam.bin").len(), read("nt.bin").len()), (5 * 2048, 5 * 8192, 5 * 256, 5 * 4096));
    assert_eq!(read("inputs.bin"), [0, 0, 0, 0, 0, 0, 0, 0, 1, 2]);
    // "@2" means after two steps, as the app counts: the second frame's row (index 1) is the first to have it.
    assert_eq!((ram[0x10], ram[2048 + 0x10]), (0, 7));
    assert_eq!((ram[2048 + 0x11], ram[2 * 2048 + 0x11], cart[2 * 8192 + 0x11]), (0, 5, 5));
    assert!(capture::run(game(), &[p("t.nes"), p("t.txt"), p("out"), a("--set"), a("8000=01@1")]).is_err());
    std::fs::remove_dir_all(&d).ok();
}

/// A cartridge with a battery that counts up at $6001 and halts on an opcode no NES program can run when told to.
fn battery_rom() -> Vec<u8> {
    let mut r = rom(); r[6] |= 2; // battery
    r[16..16 + 14].copy_from_slice(&[0xEE, 0x01, 0x60, 0xAD, 0x02, 0x60, 0xF0, 0xF8, 0x02, 0xEA, 0xEA, 0xEA, 0xEA, 0xEA]); // INC $6001; LDA $6002; BEQ start; JAM
    r
}
fn battery_game(r: &[u8]) -> &'static Tiny { Box::leak(Box::new(Tiny { sha: Box::leak(Box::new([&*Box::leak(rom_sha1(r).into_boxed_str())])) })) }

#[test]
fn saves_come_back_in_a_new_session() {
    let r = battery_rom(); let g = battery_game(&r);
    let mut first = Emu::from_bytes(&r, g).unwrap(); first.test_set(0x6100, 77); for _ in 0..3 { first.step(0).unwrap(); }
    let kept = first.battery(); assert_eq!((kept.len(), kept[0x100]), (8192, 77));
    let mut again = Emu::from_bytes(&r, g).unwrap(); assert_eq!(again.battery()[0x100], 0);
    assert!(again.set_battery(&kept)); assert_eq!(again.memory().get(0x6100), 77); again.step(0).unwrap(); assert_eq!(again.battery()[0x100], 77);
    assert!(!again.set_battery(&kept[1..]) && !again.set_battery(&[]), "saves of another size are refused");
    let mut none = started(); assert!(none.battery().is_empty() && !none.set_battery(&kept), "no battery, no saves");
}

#[test]
fn a_game_that_cannot_go_on_says_so() {
    let r = battery_rom(); let mut e = Emu::from_bytes(&r, battery_game(&r)).unwrap();
    e.step(0).unwrap(); e.test_set(0x6002, 1);
    assert!((0..3).any(|_| e.step(0).is_err()));
}
