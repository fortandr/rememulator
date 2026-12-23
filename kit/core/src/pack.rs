// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! A game described by data instead of code: what a pack's `pack.json` says about the ROM it is for and about
//! the game's sound. What is happening on screen is not here: the pack works that out in script from the
//! console's RAM, so `snapshot` is empty.
use crate::{game::{Game, Memory, MemoryMut}, value::Value};
use serde_json::Value as J;

/// While `request.0` holds `request.1`, or the pointer at `pointer` is in `from..to`, `channel` is left out.
/// A value to write, or the address to copy it from.
enum Put { Value(u8), Copy(u16) }
/// One way a named test-only write goes: for this argument (or any, if none is given), these writes in order.
struct Cheat { name: String, arg: Option<i64>, writes: Vec<(u16, Put)> }
/// How to tell that an effect has a channel: a flag in evenly spaced bytes, or for each channel the byte holding
/// the number of the sound playing on it and the numbers that are music (a fifth entry is the sampled channel).
enum Owner { Flag(u16, u16, u8), Numbers(Vec<(u16, Vec<u8>)>) }
struct Rule { bit: u16, request: (u16, u8), channel: usize, pointer: u16, from: u16, to: u16 }
pub struct DataGame { name: &'static str, sha1: &'static [&'static str], uses_cart: bool, song_request: Option<u16>,
    replaced: &'static [u8], owner: Option<Owner>, rules: Vec<Rule>, cheats: Vec<Cheat> }

/// A whole number, or a string holding one in hex ("0x0F0") or decimal.
fn num(v: &J) -> Result<u32, String> {
    match v {
        J::Number(n) => n.as_u64().and_then(|n| u32::try_from(n).ok()).ok_or(format!("not a whole number: {n}")),
        J::String(s) => match s.strip_prefix("0x") { Some(h) => u32::from_str_radix(h, 16), None => s.parse() }.map_err(|_| format!("not a number: {s}")),
        other => Err(format!("not a number: {other}")),
    }
}
fn at(v: &J) -> Result<u16, String> { u16::try_from(num(v)?).map_err(|_| "an address above $FFFF".to_string()) }
fn byte(v: &J) -> Result<u8, String> { u8::try_from(num(v)?).map_err(|_| "a value above 255".to_string()) }
fn list<'a>(v: &'a J, what: &str) -> Result<&'a Vec<J>, String> { v.as_array().ok_or(format!("{what} must be a list")) }

impl DataGame {
    /// Kept for the life of the program, as a game's facts are.
    pub fn from_json(text: &str) -> Result<&'static DataGame, String> {
        let j: J = serde_json::from_str(text).map_err(|e| format!("pack.json: {e}"))?;
        let name: &'static str = Box::leak(j["name"].as_str().ok_or("pack.json needs a name")?.to_string().into_boxed_str());
        let sha1: Vec<&'static str> = list(&j["rom_sha1"], "rom_sha1")?.iter().filter_map(|s| s.as_str()).map(|s| &*Box::leak(s.to_lowercase().into_boxed_str())).collect();
        if sha1.is_empty() { return Err("pack.json needs the SHA-1 of at least one ROM".into()); }
        let s = &j["sound"];
        let replaced: Vec<u8> = match &s["replaced_songs"] { J::Null => vec![], v => list(v, "replaced_songs")?.iter().map(byte).collect::<Result<_, _>>()? };
        let owner = match &s["effect_channels"] { J::Null => None,
            J::Array(all) => {
                if all.len() != 4 && all.len() != 5 { return Err("effect_channels as a list needs 4 or 5 entries".into()); }
                Some(Owner::Numbers(all.iter().map(|c| Ok((at(&c["address"])?, list(&c["music"], "music")?.iter().map(byte).collect::<Result<_, _>>()?))).collect::<Result<_, String>>()?))
            }
            o => Some(Owner::Flag(at(&o["address"])?, at(&o["step"])?, byte(&o["mask"])?)) };
        let mut rules = vec![];
        if let J::Array(all) = &s["silence"] { for r in all {
            let request = list(&r["request"], "request")?;
            if request.len() != 2 { return Err("request must be [address, value]".into()); }
            for c in list(&r["channels"], "channels")? {
                let c = list(c, "a channel")?;
                if c.len() != 4 || num(&c[0])? > 3 { return Err("a channel must be [0 to 3, pointer address, from, to]".into()); }
                rules.push(Rule { bit: at(&r["bit"])?, request: (at(&request[0])?, byte(&request[1])?), channel: num(&c[0])? as usize, pointer: at(&c[1])?, from: at(&c[2])?, to: at(&c[3])? });
            }
        } }
        let mut cheats = vec![];
        if let J::Object(all) = &j["cheats"] { for (name, ways) in all { for way in list(ways, "a cheat")? {
            let mut writes = vec![];
            for w in list(&way["writes"], "writes")? {
                let w = list(w, "a write")?;
                if w.len() != 2 { return Err("a write must be [address, value]".into()); }
                writes.push((at(&w[0])?, match &w[1]["copy"] { J::Null => Put::Value(byte(&w[1])?), from => Put::Copy(at(from)?) }));
            }
            cheats.push(Cheat { name: name.clone(), arg: way["arg"].as_i64(), writes });
        } } }
        Ok(Box::leak(Box::new(DataGame { name, sha1: Box::leak(sha1.into_boxed_slice()), uses_cart: j["uses_cart_ram"].as_bool().unwrap_or(false),
            song_request: match &s["song_request"] { J::Null => None, v => Some(at(v)?) }, replaced: Box::leak(replaced.into_boxed_slice()), owner, rules, cheats })))
    }
}

/// Something is playing there (0 is nothing) and it is not one of the music's own sounds.
fn is_effect((address, music): &(u16, Vec<u8>), m: &Memory) -> bool { let v = m.get(*address); v != 0 && !music.contains(&v) }

impl Game for DataGame {
    fn name(&self) -> &'static str { self.name }
    fn rom_sha1(&self) -> &'static [&'static str] { self.sha1 }
    fn snapshot(&self, _m: &Memory) -> Value { Value::Map(vec![]) }
    fn uses_cart_ram(&self) -> bool { self.uses_cart }
    fn song_request(&self, m: &Memory) -> Option<u8> { self.song_request.map(|a| m.get(a)).filter(|v| *v != 0 && *v != 0xFF) }
    fn replaced_songs(&self) -> &'static [u8] { self.replaced }
    fn channels_playing_effects(&self, m: &Memory) -> [bool; 4] {
        match &self.owner {
            Some(Owner::Flag(a, step, mask)) => std::array::from_fn(|i| m.get(a + i as u16 * step) & mask != 0),
            Some(Owner::Numbers(all)) => std::array::from_fn(|i| is_effect(&all[i], m)),
            None => [false; 4],
        }
    }
    fn sample_is_effect(&self, m: &Memory) -> bool {
        matches!(&self.owner, Some(Owner::Numbers(all)) if all.get(4).is_some_and(|c| is_effect(c, m)))
    }
    fn cheat(&self, name: &str, arg: i64, m: &mut MemoryMut) -> bool {
        let Some(c) = self.cheats.iter().find(|c| c.name == name && c.arg.is_none_or(|a| a == arg)) else { return false };
        for (to, put) in &c.writes {
            let v = match put { Put::Value(v) => *v, Put::Copy(from) => Memory { ram: m.ram, cart: m.cart }.get(*from) };
            m.set(*to, v);
        }
        true
    }
    fn silenced(&self, m: &Memory, which: u16) -> [bool; 4] {
        let mut q = [false; 4];
        for r in self.rules.iter().filter(|r| which & r.bit != 0) {
            let pointer = u16::from(m.get(r.pointer)) + 256 * u16::from(m.get(r.pointer.wrapping_add(1)));
            q[r.channel] |= m.get(r.request.0) == r.request.1 || (r.from..r.to).contains(&pointer);
        }
        q
    }
}
