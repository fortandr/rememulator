// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! The depth each pixel of the background gets in the pixel-art view, worked out with no knowledge of the game.
use kit_core::shapes::{Diorama, Shape, FAR, MID, FULL, FLAT};

const SKY: [u8; 3] = [0, 0, 0];
/// With the guessing of layers switched on; it is off unless asked for.
fn layered() -> Diorama { let mut d = Diorama::default(); d.layers = true; d }
fn picture() -> Vec<u8> { vec![0u8; 256 * 240 * 4] }
fn paint(p: &mut [u8], x0: usize, y0: usize, w: usize, h: usize, c: [u8; 3]) {
    for y in y0..y0 + h { for x in x0..x0 + w { let i = (y * 256 + x) * 4; p[i..i + 3].copy_from_slice(&c); p[i + 3] = 255; } }
}
fn tile(x: i16, y: i16, w: u8, cover: u8, raised: bool) -> Shape { Shape { x, y, w, h: 8, rgb: [9, 9, 9], cover, raised } }
fn at(h: &[u8], x: usize, y: usize) -> u8 { h[y * 256 + x] }

#[test]
fn holes_inside_the_level_are_filled_and_open_sky_beside_it_is_not() {
    let mut p = picture();
    paint(&mut p, 16, 16, 8, 8, [200, 0, 0]); paint(&mut p, 18, 18, 2, 2, SKY);   // a hole shut in by the tile
    paint(&mut p, 32, 16, 5, 8, [0, 200, 0]);                                      // a pipe's edge: sky down its right side
    let h = layered().heights(&p, SKY, &[tile(16, 16, 8, 240, true), tile(32, 16, 8, 159, true)], &vec![false; 256 * 240], &[]);
    assert_eq!((at(&h, 16, 16), at(&h, 18, 18)), (FULL, FULL));
    assert_eq!((at(&h, 32, 16), at(&h, 38, 16)), (FULL, 0), "the sky beside a pipe is not part of the pipe");
    assert_eq!(at(&h, 100, 100), 0);
}

#[test]
fn a_far_tile_is_one_sheet_deep() {
    let mut p = picture(); paint(&mut p, 0, 0, 8, 8, [0, 0, 200]);
    assert_eq!(at(&layered().heights(&p, SKY, &[tile(0, 0, 8, 255, false)], &vec![false; 256 * 240], &[]), 3, 3), FAR);
}

#[test]
fn a_tile_that_sprites_pass_in_front_of_is_set_back_wherever_it_appears_and_stays_so() {
    let mut p = picture();
    for x in [40, 80] { paint(&mut p, x, 40, 8, 8, [0, 200, 0]); paint(&mut p, x + 2, 42, 2, 2, SKY); }   // two of one kind
    paint(&mut p, 120, 40, 8, 8, [200, 200, 0]);                                                          // another kind
    let tiles = [tile(40, 40, 8, 240, true), tile(80, 40, 8, 240, true), tile(120, 40, 8, 240, true)];
    let mut front = vec![false; 256 * 240];
    for y in 40..48 { for x in 40..48 { front[y * 256 + x] = true; } }
    let mut d = layered();
    for _ in 0..7 { assert_eq!(at(&d.heights(&p, SKY, &tiles, &front, &[]), 80, 40), FULL); }
    let h = d.heights(&p, SKY, &tiles, &front, &[]);
    assert_eq!((at(&h, 40, 40), at(&h, 80, 40), at(&h, 120, 40)), (MID, MID, FULL));
    assert_eq!(at(&h, 82, 42), 0, "a set-back tile is see-through where it is empty");
    let h = d.heights(&p, SKY, &tiles, &vec![false; 256 * 240], &[]);
    assert_eq!(at(&h, 40, 40), MID);
    // The same tile part-way off the left and right edges is known by the part that shows.
    let mut q = picture(); paint(&mut q, 0, 40, 3, 8, [0, 200, 0]); paint(&mut q, 251, 40, 5, 8, [0, 200, 0]); paint(&mut q, 253, 42, 2, 2, SKY);
    let h = d.heights(&q, SKY, &[tile(0, 40, 3, 255, true), tile(251, 40, 5, 230, true)], &vec![false; 256 * 240], &[]);
    assert_eq!((at(&h, 1, 40), at(&h, 252, 40)), (MID, MID));
}

#[test]
fn a_sprite_brushing_a_tile_does_not_set_it_back() {
    let mut p = picture(); paint(&mut p, 40, 40, 8, 8, [0, 200, 0]);
    let mut front = vec![false; 256 * 240];
    for x in 40..48 { front[40 * 256 + x] = true; front[41 * 256 + x] = true; }   // two rows of feet
    let mut d = layered(); let mut h = vec![];
    for _ in 0..60 { h = d.heights(&p, SKY, &[tile(40, 40, 8, 255, true)], &front, &[]); }
    assert_eq!(at(&h, 40, 44), FULL);
}

#[test]
fn a_character_standing_against_a_wall_does_not_set_the_wall_back() {
    // A character's picture is wider than its body, so it overlaps the edge of a pipe it is pushed up against.
    let mut p = picture(); paint(&mut p, 40, 40, 8, 8, [0, 200, 0]);
    let mut front = vec![false; 256 * 240];
    for y in 40..48 { for x in 40..45 { front[y * 256 + x] = true; } }   // five of its eight columns, top to bottom
    let mut d = layered(); let mut h = vec![];
    for _ in 0..60 { h = d.heights(&p, SKY, &[tile(40, 40, 8, 255, true)], &front, &[]); }
    assert_eq!(at(&h, 46, 44), FULL);
}

#[test]
fn the_ground_is_not_set_back_because_something_once_fell_through_it() {
    // A beaten enemy drops off the screen in front of the ground. The ground is everywhere and that is rare.
    let mut p = picture(); let mut tiles = vec![];
    for c in 0..32 { paint(&mut p, c * 8, 200, 8, 8, [150, 80, 0]); tiles.push(tile(c as i16 * 8, 200, 8, 255, true)); }
    let mut front = vec![false; 256 * 240];
    for y in 200..208 { for x in 80..88 { front[y * 256 + x] = true; } }
    let mut d = layered(); let mut h = vec![];
    for f in 0..1200 { h = d.heights(&p, SKY, &tiles, if f % 300 < 6 { &front } else { &[false; 256 * 240] }, &[]); }
    assert_eq!((at(&h, 84, 204), at(&h, 4, 204)), (FULL, FULL));
}

#[test]
fn a_status_bar_stays_flat_once_it_has_been_seen_held_still() {
    // Rows the game holds still while the level scrolls (a score, a timer) are for reading, not for depth.
    let mut p = picture(); paint(&mut p, 24, 16, 8, 8, [255, 255, 255]); paint(&mut p, 26, 18, 2, 2, SKY); paint(&mut p, 24, 100, 8, 8, [150, 80, 0]);
    let tiles = [tile(24, 16, 8, 240, true), tile(24, 100, 8, 255, true)];
    let mut held = vec![false; 240]; for y in 8..32 { held[y] = true; }
    let mut d = layered();
    assert_eq!(at(&d.heights(&p, SKY, &tiles, &vec![false; 256 * 240], &held), 24, 16), FULL, "one odd frame is not a status bar");
    let mut h = vec![]; for _ in 0..30 { h = d.heights(&p, SKY, &tiles, &vec![false; 256 * 240], &held); }
    assert_eq!((at(&h, 24, 16), at(&h, 26, 18), at(&h, 24, 100)), (FLAT, 0, FULL));
    // Standing still, the bar's scroll and the level's are the same and nothing marks it out; it stays flat.
    let h = d.heights(&p, SKY, &tiles, &vec![false; 256 * 240], &[]);
    assert_eq!((at(&h, 24, 16), at(&h, 24, 100)), (FLAT, FULL));
}

#[test]
fn a_plain_tile_takes_its_depth_from_the_tiles_beside_it() {
    // The plain green inside a bush and the plain green inside a pipe are the same pixels. What is on either side
    // says which it is.
    let mut p = picture(); let mut tiles = vec![];
    let draw = |p: &mut Vec<u8>, x: usize, c: [u8; 3], dot: bool| { paint(p, x, 40, 8, 8, c); if dot { paint(p, x + 3, 43, 1, 1, [1, 1, 1]); } };
    for (x, c, dot) in [(40, [0, 200, 0], true), (48, [0, 200, 0], false), (56, [0, 200, 0], true),       // bush: edge, plain, edge
                        (120, [0, 90, 0], true), (128, [0, 200, 0], false), (136, [0, 90, 0], true)] {    // pipe: edge, plain, edge
        draw(&mut p, x, c, dot); tiles.push(tile(x as i16, 40, 8, 255, true));
    }
    let mut front = vec![false; 256 * 240];
    for y in 40..48 { for x in 40..64 { front[y * 256 + x] = true; } }   // something walks in front of the whole bush
    let mut d = layered(); let mut h = vec![];
    for _ in 0..8 { h = d.heights(&p, SKY, &tiles, &front, &[]); }
    assert_eq!((at(&h, 40, 40), at(&h, 50, 44), at(&h, 56, 40)), (MID, MID, MID), "the bush, plain middle and all");
    assert_eq!((at(&h, 120, 40), at(&h, 130, 44), at(&h, 136, 40)), (FULL, FULL, FULL), "the pipe, plain middle and all");
}

#[test]
fn a_hill_is_judged_as_one_thing() {
    // A character only ever crosses the foot of a hill. Its top is the same hill: touching tiles of one color.
    let (green, brown) = ([0, 120, 0], [150, 80, 0]);
    let mut p = picture(); let mut tiles = vec![];
    let mut add = |p: &mut Vec<u8>, x: usize, y: usize, c: [u8; 3], mark: Option<(usize, usize)>| {
        paint(p, x, y, 8, 8, c); if let Some((dx, dy)) = mark { paint(p, x + dx, y + dy, 2, 1, [1, 1, 1]); }
        tiles.push(tile(x as i16, y as i16, 8, 255, true));
    };
    add(&mut p, 48, 32, green, Some((1, 1)));                                                           // its top
    add(&mut p, 40, 40, green, Some((2, 2))); add(&mut p, 48, 40, green, None); add(&mut p, 56, 40, green, Some((3, 3)));   // its foot
    for c in 0..32 { add(&mut p, c * 8, 48, brown, Some((4, 4))); }                                    // the ground under it
    let mut front = vec![false; 256 * 240];
    for y in 40..48 { for x in 40..64 { front[y * 256 + x] = true; } }
    let mut d = layered(); let mut h = vec![];
    for _ in 0..8 { h = d.heights(&p, SKY, &tiles, &front, &[]); }
    assert_eq!((at(&h, 40, 40), at(&h, 50, 44), at(&h, 56, 40), at(&h, 50, 34)), (MID, MID, MID, MID), "foot, middle and top");
    assert_eq!((at(&h, 50, 50), at(&h, 4, 50)), (FULL, FULL), "the ground it stands on is not part of it");
}

#[test]
fn nothing_is_set_back_unless_layers_are_asked_for() {
    // Guessing what is scenery goes wrong somewhere in most games. Left alone, everything drawn stands out the same.
    let mut p = picture(); paint(&mut p, 40, 40, 8, 8, [0, 200, 0]); paint(&mut p, 43, 43, 1, 1, [1, 1, 1]);
    let mut front = vec![false; 256 * 240];
    for y in 40..48 { for x in 40..48 { front[y * 256 + x] = true; } }
    let mut d = Diorama::default(); let mut h = vec![];
    for _ in 0..60 { h = d.heights(&p, SKY, &[tile(40, 40, 8, 255, true)], &front, &[]); }
    assert_eq!(at(&h, 40, 40), FULL);
}
