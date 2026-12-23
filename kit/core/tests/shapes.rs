// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! The plain shapes the prototype view is built from, on pictures made here.
use kit_core::shapes::*;

fn picture(paint: impl Fn(usize, usize) -> [u8; 3]) -> Vec<u8> {
    let mut p = vec![255u8; 256 * 240 * 4];
    for y in 0..240 { for x in 0..256 { p[(y * 256 + x) * 4..(y * 256 + x) * 4 + 3].copy_from_slice(&paint(x, y)); } }
    p
}
const SKY: [u8; 3] = [10, 20, 200];
const BRICK: [u8; 3] = [200, 80, 40];

#[test]
fn a_tile_becomes_one_shape_with_its_color() {
    // One brick tile at column 3, row 5, on a sky that is the backdrop color.
    let p = picture(|x, y| if x / 8 == 3 && y / 8 == 5 { BRICK } else { SKY });
    let t = tile_shapes(&p, SKY, 0, 0, &[], 0);
    assert_eq!(t, vec![Shape { x: 24, y: 40, w: 8, h: 8, rgb: BRICK, cover: 255, raised: true }]);
}

#[test]
fn the_grid_follows_the_scroll() {
    // Scrolled 3 pixels right and 2 down, the same tile is drawn 3 left and 2 up, and is still one shape.
    let p = picture(|x, y| if (x + 3) / 8 == 3 && (y + 2) / 8 == 5 { BRICK } else { SKY });
    assert_eq!(tile_shapes(&p, SKY, 3, 2, &[], 0), vec![Shape { x: 21, y: 38, w: 8, h: 8, rgb: BRICK, cover: 255, raised: true }]);
}

#[test]
fn a_part_filled_tile_reports_how_much() {
    let p = picture(|x, y| if x / 8 == 0 && y / 8 == 0 && x < 4 { BRICK } else { SKY });
    let t = tile_shapes(&p, SKY, 0, 0, &[], 0);
    assert_eq!((t.len(), t[0].cover, t[0].rgb), (1, 127, BRICK));
}

#[test]
fn a_sky_drawn_with_tiles_stays_flat() {
    // The backdrop is black but the game fills the sky with plain blue tiles: the commonest plain tile is the
    // far layer, and only the brick stands out from it.
    let p = picture(|x, y| if x / 8 == 3 && y / 8 == 5 { BRICK } else { SKY });
    let t = tile_shapes(&p, [0, 0, 0], 0, 0, &[], 0);
    assert_eq!(t.len(), 32 * 30);
    assert_eq!(t.iter().filter(|s| s.raised).map(|s| (s.x, s.y, s.rgb)).collect::<Vec<_>>(), vec![(24, 40, BRICK)]);
}

#[test]
fn each_visible_sprite_becomes_one_shape() {
    let mut oam = vec![0xF0u8; 256]; // every sprite off the bottom
    oam[..4].copy_from_slice(&[49, 0, 0, 100]); // top 49 means drawn from line 50
    oam[4..8].copy_from_slice(&[99, 0, 0, 200]); // on screen, but nothing solid in it
    let mut layer = vec![0u8; 256 * 240 * 4];
    for y in 50..66 { for x in 100..104 { layer[(y * 256 + x) * 4..(y * 256 + x) * 4 + 4].copy_from_slice(&[9, 8, 7, 255]); } }
    assert_eq!(sprite_shapes(&oam, 16, &layer), vec![Shape { x: 100, y: 50, w: 8, h: 16, rgb: [9, 8, 7], cover: 127, raised: true }]);
}

#[test]
fn a_fixed_bar_keeps_its_own_grid() {
    // The top four rows are a score bar the game does not scroll: letters in alternate tiles. Below it the level
    // is scrolled 3 pixels. The scroll reported is the level's, and the bar's tiles must still come out whole.
    const INK: [u8; 3] = [250, 250, 250];
    let p = picture(|x, y| {
        if y < 32 { if (x / 8) % 2 == 0 && y / 8 == 2 { INK } else { SKY } }
        else if (x + 3) / 8 % 4 == 1 && y / 8 == 20 { BRICK } else { SKY }
    });
    let other: Vec<bool> = (0..31).map(|row| row < 4).collect(); // the rows known not to follow the level's scroll
    let t = tile_shapes(&p, SKY, 3, 0, &other, 0);
    assert_eq!(tile_shapes(&p, SKY, 3, 0, &[], 0).iter().filter(|s| s.y < 32).count(), 32, "without being told, every row follows the scroll given");
    let bar: Vec<&Shape> = t.iter().filter(|s| s.y < 32).collect();
    assert_eq!(bar.len(), 16, "one shape for each letter");
    assert!(bar.iter().all(|s| s.cover == 255 && s.x % 8 == 0), "{:?}", &bar[..2]);
    let level: Vec<&Shape> = t.iter().filter(|s| s.y >= 32).collect();
    assert!(level.iter().all(|s| s.cover == 255 && (s.x + 3) % 8 == 0), "{:?}", &level[..2]);
}

#[test]
fn a_tile_at_the_edge_is_cut_to_what_shows() {
    // Scrolled 3 pixels, the first column of tiles has only 5 pixels on screen: a full brick there is a
    // 5-wide shape, wholly filled, so it slides off the edge and does not jump or thin out.
    let p = picture(|x, y| if y / 8 == 5 && x < 5 { BRICK } else { SKY });
    assert_eq!(tile_shapes(&p, SKY, 3, 0, &[], 0), vec![Shape { x: 0, y: 40, w: 5, h: 8, rgb: BRICK, cover: 255, raised: true }]);
    // A game that hides the left 8 pixels: nothing left of x = 8 is looked at, and the next column starts there.
    let p = picture(|x, y| if y / 8 == 5 && (8..13).contains(&x) { BRICK } else if x < 8 { [1, 2, 3] } else { SKY });
    assert_eq!(tile_shapes(&p, SKY, 3, 0, &[], 8), vec![Shape { x: 8, y: 40, w: 5, h: 8, rgb: BRICK, cover: 255, raised: true }]);
}
