// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! rom report | stills | palette: see kit/core/src/rom.rs.
fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match kit_core::rom::run(&args) { Ok(text) => print!("{text}"), Err(e) => { eprintln!("{e}"); std::process::exit(1); } }
}
