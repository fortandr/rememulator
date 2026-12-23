// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! The capture tool that the kit's search tools read (`kit/tools/mem.py`). A game gets it with a three-line
//! program: `fn main() { kit_core::capture::main(&MY_GAME) }`.
//!
//! `capture <rom> <script> <out-dir> [--set ADDR=VALUE@FRAME]... [--cheat NAME=ARG@FRAME]...` plays the script and writes, for every frame,
//! the state after that frame's input: `ram.bin` (2048 bytes a frame), `cart.bin` (8192, only if the game uses
//! cartridge RAM), `oam.bin` (256), `nt.bin` (video memory $2000-$2FFF, 4096) and `inputs.bin` (2, low byte first).
//! `--set` puts a byte in memory once that many frames have been played (address and value in hex), and `--cheat`
//! makes one of the game's own named test writes then, both exactly when a scripted run of the app does.
use crate::{emu::Emu, game::Game, script};
use std::{fs, io::{BufWriter, Write}, path::Path};

pub fn main(game: &'static dyn Game) {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if let Err(e) = run(game, &args) { eprintln!("{e}"); std::process::exit(1); }
}

pub fn run(game: &'static dyn Game, a: &[String]) -> Result<usize, Box<dyn std::error::Error>> {
    if a.len() < 3 { return Err("usage: capture <rom> <script> <out-dir> [--set ADDR=VALUE@FRAME]... [--cheat NAME=ARG@FRAME]...".into()); }
    let (mut sets, mut cheats) = (vec![], vec![]);
    for pair in a[3..].chunks(2) {
        let bad = || format!("expected --set ADDR=VALUE@FRAME or --cheat NAME=ARG@FRAME, found {}", pair.join(" "));
        if pair.len() < 2 { return Err(bad().into()); }
        let (what, frame) = pair[1].split_once('@').ok_or_else(bad)?;
        let (name, value) = what.split_once('=').ok_or_else(bad)?;
        let frame = frame.parse::<usize>().map_err(|_| bad())?;
        match pair[0].as_str() {
            "--set" => sets.push((u16::from_str_radix(name, 16).map_err(|_| bad())?, u8::from_str_radix(value, 16).map_err(|_| bad())?, frame)),
            "--cheat" => cheats.push((name.to_string(), value.parse::<i64>().map_err(|_| bad())?, frame)),
            _ => return Err(bad().into()),
        }
    }
    let inputs = script::parse(&fs::read_to_string(&a[1])?).map_err(|e| format!("{} line {}: {}", a[1], e.line, e.message))?;
    let mut emu = Emu::load(Path::new(&a[0]), game)?;
    let out = Path::new(&a[2]);
    fs::create_dir_all(out)?;
    let file = |name: &str| fs::File::create(out.join(name)).map(BufWriter::new);
    let (mut ram, mut oam, mut nt, mut held) = (file("ram.bin")?, file("oam.bin")?, file("nt.bin")?, file("inputs.bin")?);
    let mut cart = if game.uses_cart_ram() { Some(file("cart.bin")?) } else { None };
    for (i, b) in inputs.iter().enumerate() {
        emu.step(*b)?;
        // The app counts a frame as played before it makes these writes, so "@N" is after N steps.
        for (name, arg, frame) in &cheats { if *frame == i + 1 && !emu.cheat(name, *arg) { return Err(format!("the game has no cheat called {name}").into()); } }
        for (at, to, frame) in &sets { if *frame == i + 1 && !emu.test_set(*at, *to) { return Err(format!("{at:04x} is not memory that can be set").into()); } }
        ram.write_all(emu.wram())?; oam.write_all(emu.oam())?; held.write_all(&b.to_le_bytes())?;
        nt.write_all(&(0x2000..0x3000u16).map(|a| emu.nametable(a)).collect::<Vec<u8>>())?;
        if let Some(c) = &mut cart { c.write_all(emu.cart_ram())?; }
    }
    println!("frames {} hash {:016x}", inputs.len(), emu.state_hash());
    Ok(inputs.len())
}
