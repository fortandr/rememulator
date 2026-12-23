// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! The `rom` program: what can be learned from a ROM file before the kit knows anything about the game.
//!
//!   rom report <rom> [--still out.png] [--frames N]
//!       The file's SHA-1 without its header, its mapper and sizes, whether it has a battery, whether anything was
//!       written to cartridge RAM, and 60 or 50 Hz. Plays N frames (300 if not given) with nothing pressed and, with
//!       --still, writes the picture then.
//!   rom stills <rom> <script> <out-dir> <frame>...
//!       Plays an input script and, after each of the frames named (counted from 1), writes NNNNNN.png (the
//!       picture), NNNNNN-background.png (the picture without sprites) and NNNNNN-sprites.png (the sprites alone).
//!   rom palette <rom> <script> <frame> [--png out.png]
//!       The 32 colors in use after that frame: four background and four sprite palettes of four.
//!
//!   rom capture <rom> <script> <out-dir>
//!       What a game's own `capture` command writes (see capture.rs), for use before the game has one. Cartridge
//!       RAM is always included.
//!
//! None of this needs a `Game`. The ROM is read where it is and nothing is copied from it but the pictures asked for.
use crate::{emu::{Emu, EmuError}, game::{Game, Memory}, script, value::Value};
use sha1::{Digest, Sha1};
use std::{error::Error, fs, io::BufWriter, path::Path};

/// Stands in for a game the kit has not been told about: any ROM is accepted and nothing is known of its memory.
pub struct Unknown;
impl Game for Unknown {
    fn name(&self) -> &'static str { "an unknown game" }
    fn rom_sha1(&self) -> &'static [&'static str] { &[] }
    fn snapshot(&self, _m: &Memory) -> Value { Value::Map(vec![]) }
    fn uses_cart_ram(&self) -> bool { true }
    fn any_rom(&self) -> bool { true }
}
pub static UNKNOWN: Unknown = Unknown;

pub struct Report { pub sha1: String, pub mapper: u16, pub board: String, pub prg: usize, pub chr: usize, pub battery: bool,
    pub cart_ram_written: bool, pub region: &'static str, pub picture: Vec<u8> }

/// Reads the header, then plays `frames` frames with nothing pressed. An error means the file is not an NES ROM,
/// or its mapper is not supported, or the game stopped the emulator.
pub fn report(rom: &[u8], frames: usize) -> Result<Report, EmuError> {
    if rom.len() < 16 || &rom[..4] != b"NES\x1a" { return Err(EmuError::Core("this file does not start with an NES header".into())); }
    let mapper = u16::from(rom[6] >> 4) | u16::from(rom[7] & 0xF0);
    let mut emu = Emu::unchecked(rom, &UNKNOWN)?;
    let mut written = false;
    for _ in 0..frames { emu.step(0)?; written |= emu.cart_ram().iter().any(|b| *b != emu.cart_ram()[0]) || emu.cart_ram()[0] != 0; }
    Ok(Report {
        sha1: Sha1::digest(&rom[16..]).iter().map(|b| format!("{b:02x}")).collect(),
        mapper, board: tetanes_core::cart::NesHeader::mapper_board(mapper).to_string(),
        prg: usize::from(rom[4]) * 0x4000, chr: usize::from(rom[5]) * 0x2000, battery: rom[6] & 2 != 0,
        cart_ram_written: written, region: emu.region(), picture: emu.frame_rgba().to_vec(),
    })
}

pub fn write_png(path: &Path, rgba: &[u8], width: u32) -> Result<(), Box<dyn Error>> {
    if let Some(d) = path.parent() { if !d.as_os_str().is_empty() { fs::create_dir_all(d)?; } }
    let mut e = png::Encoder::new(BufWriter::new(fs::File::create(path)?), width, (rgba.len() / 4) as u32 / width);
    e.set_color(png::ColorType::Rgba); e.set_depth(png::BitDepth::Eight);
    e.write_header()?.write_image_data(rgba)?; Ok(())
}

const USAGE: &str = "usage:\n  rom report <rom> [--still out.png] [--frames N]\n  rom stills <rom> <script> <out-dir> <frame>...\n  rom palette <rom> <script> <frame> [--png out.png]\n  rom capture <rom> <script> <out-dir>";

fn option<'a>(a: &'a [String], name: &str) -> Option<&'a String> { a.iter().position(|x| x == name).and_then(|i| a.get(i + 1)) }
fn played(rom: &str, script_path: &str) -> Result<(Emu, Vec<crate::emu::Buttons>), Box<dyn Error>> {
    let inputs = script::parse(&fs::read_to_string(script_path)?).map_err(|e| format!("{script_path} line {}: {}", e.line, e.message))?;
    Ok((Emu::unchecked(&fs::read(rom)?, &UNKNOWN)?, inputs))
}
fn frame(text: &str, last: usize) -> Result<usize, Box<dyn Error>> {
    match text.parse::<usize>() { Ok(f) if (1..=last).contains(&f) => Ok(f), _ => Err(format!("frame {text} is not between 1 and {last}, the length of the script").into()) }
}

/// Runs one command and returns what it prints.
pub fn run(a: &[String]) -> Result<String, Box<dyn Error>> {
    match a.first().map(String::as_str) {
        Some("report") if a.len() >= 2 => {
            let frames = match option(a, "--frames") { Some(n) => n.parse::<usize>().map_err(|_| "--frames takes a number")?, None => 300 };
            let r = report(&fs::read(&a[1])?, frames)?;
            let mut out = format!("SHA-1 without header: {}\nmapper {} ({})\nprogram {} KB, graphics {}\nbattery: {}\ncartridge RAM written in the first {frames} frames: {}\nregion: {}\n",
                r.sha1, r.mapper, r.board, r.prg / 1024, if r.chr == 0 { "in RAM".to_string() } else { format!("{} KB", r.chr / 1024) },
                if r.battery { "yes" } else { "no" }, if r.cart_ram_written { "yes" } else { "no" }, r.region);
            if let Some(p) = option(a, "--still") { write_png(Path::new(p), &r.picture, 256)?; out += &format!("still after {frames} frames: {p}\n"); }
            Ok(out)
        }
        Some("stills") if a.len() >= 5 => {
            let (mut emu, inputs) = played(&a[1], &a[2])?;
            let mut want = a[4..].iter().map(|f| frame(f, inputs.len())).collect::<Result<Vec<_>, _>>()?;
            want.sort_unstable(); want.dedup();
            let out = Path::new(&a[3]);
            for (i, b) in inputs.iter().enumerate() {
                emu.step(*b)?;
                if !want.contains(&(i + 1)) { continue; }
                write_png(&out.join(format!("{:06}.png", i + 1)), &emu.frame_rgba().to_vec(), 256)?;
                write_png(&out.join(format!("{:06}-background.png", i + 1)), &emu.background_picture(), 256)?;
                write_png(&out.join(format!("{:06}-sprites.png", i + 1)), &emu.sprite_layer(&[]), 256)?;
            }
            Ok(format!("{} frames written to {}\n", want.len(), a[3]))
        }
        Some("palette") if a.len() >= 4 => {
            let (mut emu, inputs) = played(&a[1], &a[2])?;
            let at = frame(&a[3], inputs.len())?;
            for b in &inputs[..at] { emu.step(*b)?; }
            let (rgba, colors) = emu.palette();
            let mut out = String::new();
            for (i, c) in colors.iter().enumerate() {
                out += &format!("{} {} color {}: ${c:02X} #{:02x}{:02x}{:02x}\n", if i < 16 { "background" } else { "sprite" }, i % 16 / 4, i % 4, rgba[i * 4], rgba[i * 4 + 1], rgba[i * 4 + 2]);
            }
            if let Some(p) = option(a, "--png") {
                let mut px = vec![255u8; 256 * 32 * 4];
                for y in 0..32 { for x in 0..256 { let i = y / 16 * 16 + x / 16; px[(y * 256 + x) * 4..(y * 256 + x) * 4 + 3].copy_from_slice(&rgba[i * 4..i * 4 + 3]); } }
                write_png(Path::new(p), &px, 256)?; out += &format!("swatches: {p}\n");
            }
            Ok(out)
        }
        Some("capture") if a.len() >= 4 => {
            let frames = crate::capture::run(&UNKNOWN, &a[1..])?;
            Ok(format!("{frames} frames captured to {}\n", a[3]))
        }
        _ => Err(USAGE.into()),
    }
}
