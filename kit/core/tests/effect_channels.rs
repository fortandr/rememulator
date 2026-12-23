// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! The two ways pack.json can say that an effect has taken a channel from the music. The addresses are made up.
fn game(channels: &str) -> &'static dyn kit_core::game::Game {
    kit_core::pack::DataGame::from_json(&format!(r#"{{"name":"t","rom_sha1":["00"],"sound":{{"song_request":"0xF0","replaced_songs":["0x20"],"effect_channels":{channels}}}}}"#)).unwrap()
}
fn with(writes: &[(usize, u8)]) -> [u8; 2048] { let mut r = [0; 2048]; for (a, v) in writes { r[*a] = *v; } r }
#[test]
fn by_number() {
    let g = game(r#"[{"address":"0xA1","music":[]},{"address":"0xA2","music":["0x20"]},{"address":"0xA3","music":["0x20"]},{"address":"0xA4","music":[4,9]},{"address":"0x1A5","music":[1,2]}]"#);
    let ask = |w: &[(usize, u8)]| { let r = with(w); let m = kit_core::game::Memory { ram: &r, cart: &[] }; (g.channels_playing_effects(&m), g.sample_is_effect(&m)) };
    assert_eq!(ask(&[]), ([false; 4], false), "nothing playing");
    assert_eq!(ask(&[(0xA2, 0x20), (0xA3, 0x20), (0xA4, 9), (0x1A5, 2)]), ([false; 4], false), "the song and its drums");
    assert_eq!(ask(&[(0xA1, 0x21), (0xA2, 0x21), (0xA4, 0x11), (0x1A5, 7)]), ([true, true, false, true], true), "effects");
}
#[test]
fn by_flag() {
    let g = game(r#"{"address":"0x300","step":16,"mask":"0x80"}"#);
    let r = with(&[(0x310, 0x81), (0x320, 0x01)]); let m = kit_core::game::Memory { ram: &r, cart: &[] };
    assert_eq!((g.channels_playing_effects(&m), g.sample_is_effect(&m)), ([false, true, false, false], false));
}
#[test]
fn a_short_list_is_refused() {
    assert!(kit_core::pack::DataGame::from_json(r#"{"name":"t","rom_sha1":["00"],"sound":{"effect_channels":[{"address":1,"music":[]}]}}"#).is_err());
}
