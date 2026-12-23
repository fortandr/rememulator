// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! Input scripts: each line is `<frames> <buttons joined by +, or ->`. `#` starts a comment.
//! A second controller's buttons follow a `|`: `10 RIGHT+A | B`.
use crate::emu::*;
#[derive(Debug, PartialEq)]
pub struct ScriptError { pub line: usize, pub message: String }
pub fn parse(text: &str) -> Result<Vec<Buttons>, ScriptError> {
    let mut out = vec![];
    for (i, raw) in text.lines().enumerate() {
        let err = |m: String| ScriptError { line: i + 1, message: m };
        let line = raw.split('#').next().unwrap().trim();
        if line.is_empty() { continue; }
        let (n, b) = line.split_once(char::is_whitespace).ok_or_else(|| err("expected frames and buttons".into()))?;
        let n: usize = n.parse().map_err(|_| err(format!("bad frame count {n}")))?;
        let mut v = 0;
        let pads: Vec<&str> = b.split('|').map(str::trim).collect();
        if pads.len() > 2 { return Err(err("at most two controllers".into())); }
        for (pad, held) in pads.iter().enumerate() {
            if *held == "-" { continue; }
            for name in held.split('+') {
                v |= match name { "A" => A, "B" => B, "SELECT" => SELECT, "START" => START, "UP" => UP, "DOWN" => DOWN, "LEFT" => LEFT, "RIGHT" => RIGHT,
                    _ => return Err(err(format!("unknown button {name}"))) } << (8 * pad);
            }
        }
        out.extend(std::iter::repeat_n(v, n));
    }
    Ok(out)
}
