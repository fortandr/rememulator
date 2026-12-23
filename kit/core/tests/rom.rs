// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! The `rom` program's three commands, on a ROM made here (the one in tests/cart.rs: it stores $5A at $6000).
use kit_core::rom;
use sha1::{Digest, Sha1};
use std::fs;

fn bytes() -> Vec<u8> {
    let mut r = b"NES\x1a\x01\x01\x00\x00".to_vec(); r.resize(16, 0);
    let mut prg = vec![0xEAu8; 0x4000];
    prg[..11].copy_from_slice(&[0xA9, 0x5A, 0x8D, 0x00, 0x60, 0xEA, 0xEA, 0xEA, 0x4C, 0x08, 0xC0]);
    prg[0x3FFA..].copy_from_slice(&[0x08, 0xC0, 0x00, 0xC0, 0x08, 0xC0]);
    r.extend(prg); r.extend(vec![0u8; 0x2000]); r
}
fn dir(name: &str) -> std::path::PathBuf {
    let d = std::env::temp_dir().join(format!("kit-rom-test-{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&d); fs::create_dir_all(&d).unwrap(); d
}
fn files(name: &str) -> (std::path::PathBuf, String, String) {
    let d = dir(name);
    fs::write(d.join("game.nes"), bytes()).unwrap(); fs::write(d.join("play.txt"), "10 -\n").unwrap();
    let s = |f: &str| d.join(f).to_str().unwrap().to_string();
    (d.clone(), s("game.nes"), s("play.txt"))
}
fn is_png(path: &std::path::Path, width: u32, height: u32) -> bool {
    let b = fs::read(path).unwrap();
    b[..8] == *b"\x89PNG\r\n\x1a\n" && b[16..20] == width.to_be_bytes() && b[20..24] == height.to_be_bytes()
}
fn run(a: &[&str]) -> Result<String, String> { rom::run(&a.iter().map(|s| s.to_string()).collect::<Vec<_>>()).map_err(|e| e.to_string()) }

#[test]
fn report_reads_the_header_and_boots() {
    let r = rom::report(&bytes(), 5).unwrap();
    let sha: String = Sha1::digest(&bytes()[16..]).iter().map(|b| format!("{b:02x}")).collect();
    assert_eq!((r.sha1.as_str(), r.mapper, r.prg, r.chr, r.battery), (sha.as_str(), 0, 0x4000, 0x2000, false));
    assert!(r.cart_ram_written, "the test ROM stores a byte at $6000");
    assert_eq!(r.region, "NTSC (60 Hz)");
}

#[test]
fn report_refuses_a_file_that_is_not_a_rom() {
    assert!(rom::report(b"not a rom at all", 5).is_err());
    let (d, _, _) = files("bad"); fs::write(d.join("x.nes"), b"hello").unwrap();
    assert!(run(&["report", d.join("x.nes").to_str().unwrap()]).is_err());
}

#[test]
fn report_command_prints_and_writes_a_still() {
    let (d, game, _) = files("report");
    let still = d.join("title.png");
    let out = run(&["report", &game, "--still", still.to_str().unwrap(), "--frames", "5"]).unwrap();
    assert!(out.contains("mapper 0") && out.contains("SHA-1 without header") && out.contains("NTSC"), "{out}");
    assert!(is_png(&still, 256, 240));
}

#[test]
fn stills_writes_three_pictures_for_each_frame() {
    let (d, game, script) = files("stills");
    let out = d.join("out");
    run(&["stills", &game, &script, out.to_str().unwrap(), "3", "10"]).unwrap();
    for f in ["000003", "000010"] { for kind in ["", "-background", "-sprites"] { assert!(is_png(&out.join(format!("{f}{kind}.png")), 256, 240), "{f}{kind}"); } }
    assert!(run(&["stills", &game, &script, out.to_str().unwrap(), "11"]).is_err(), "frame 11 is past the end of a 10-frame script");
    assert!(run(&["stills", &game, &script, out.to_str().unwrap()]).is_err(), "no frames asked for");
}

#[test]
fn palette_lists_thirty_two_colors() {
    let (d, game, script) = files("palette");
    let png = d.join("p.png");
    let out = run(&["palette", &game, &script, "10", "--png", png.to_str().unwrap()]).unwrap();
    let lines: Vec<&str> = out.lines().filter(|l| l.contains('#')).collect();
    assert_eq!(lines.len(), 32, "{out}");
    // The emulator's own NTSC colors decide the RGB; only its form is checked here.
    assert!(lines[0].starts_with("background 0 color 0: $00 #") && lines[0].len() == "background 0 color 0: $00 #rrggbb".len(), "{}", lines[0]);
    assert!(lines[16].starts_with("sprite 0 color 0"), "{}", lines[16]);
    assert!(is_png(&png, 16 * 16, 2 * 16));
}

#[test]
fn an_unknown_command_is_refused() { assert!(run(&["frobnicate"]).is_err() && run(&[]).is_err()); }

#[test]
fn capture_works_before_a_game_is_known() {
    let (d, game, script) = files("capture");
    let out = d.join("cap");
    run(&["capture", &game, &script, out.to_str().unwrap()]).unwrap();
    assert_eq!(fs::metadata(out.join("ram.bin")).unwrap().len(), 10 * 2048);
    assert_eq!(fs::metadata(out.join("cart.bin")).unwrap().len(), 10 * 8192);
}
