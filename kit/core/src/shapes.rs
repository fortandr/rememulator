// Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
//! The plain shapes a prototype view is built from, worked out from the picture alone: one for each background
//! tile that is not empty and one for each sprite with something in it. Nothing here knows the game.
use crate::emu::Emu;
use std::collections::HashMap;

/// A rectangle of the 256x240 picture (x and y may be a little off its left and top, for part-scrolled tiles),
/// the average color of what is drawn in it, how much of it is filled (255 for all), and whether it stands out
/// from the far layer.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Shape { pub x: i16, pub y: i16, pub w: u8, pub h: u8, pub rgb: [u8; 3], pub cover: u8, pub raised: bool }

/// One shape for each 8x8 tile of `background` (256x240 RGBA, the picture without sprites) that has a pixel
/// not of the `backdrop` color. The grid is shifted by the scroll's remainder, `fine_x` and `fine_y` (0 to 7).
/// If plain tiles of a single color fill much of the screen, the commonest such color is taken to be a far
/// layer the game draws with tiles (a sky), and those are not `raised`.
///
/// A tile part-way off the picture gives a shape cut to the part that shows, so it slides off the edge.
/// `clip_left` is 8 for a game that hides the left 8 pixels of its background and 0 otherwise.
///
/// `other` says, for each of the 31 rows of tiles, whether that row is known to be drawn under a different scroll
/// from the one given (a score bar a game holds still while the level moves); rows past its end are taken as not.
/// For those rows the shift is read off the picture: color changes fall on tile edges far more than inside
/// tiles, so the shift most of the row's changes line up with is used.
pub fn tile_shapes(background: &[u8], backdrop: [u8; 3], fine_x: i32, fine_y: i32, other: &[bool], clip_left: i32) -> Vec<Shape> {
    let mut out = vec![];
    let mut plain: HashMap<[u8; 3], usize> = HashMap::new();
    let mut flat = vec![];
    for row in 0..31 {
        let top = row * 8 - fine_y;
        let mut edges = [0u32; 8];
        for y in top.max(0)..(top + 8).min(240) { for x in (clip_left + 1)..256i32 {
            let (i, j) = ((y * 256 + x) as usize * 4, (y * 256 + x - 1) as usize * 4);
            if background[i..i + 3] != background[j..j + 3] { edges[(8 - x % 8) as usize % 8] += 1; }
        } }
        let best = (0..8).max_by_key(|o| edges[*o]).unwrap_or(0);
        let fine_x = if other.get(row as usize) == Some(&true) && edges[best] > edges[fine_x as usize] { best as i32 } else { fine_x };
        for col in 0..33 {
        let left = col * 8 - fine_x;
        let (mut sum, mut n, mut total, mut first, mut one) = ([0u32; 3], 0u32, 0u32, None, true);
        let (x0, x1, y0, y1) = (left.max(clip_left), (left + 8).min(256), top.max(0), (top + 8).min(240));
        if x0 >= x1 || y0 >= y1 { continue; }
        for y in y0..y1 { for x in x0..x1 {
            let i = (y * 256 + x) as usize * 4;
            let c = [background[i], background[i + 1], background[i + 2]];
            total += 1;
            if c == backdrop { one = false; continue; }
            if *first.get_or_insert(c) != c { one = false; }
            n += 1; for k in 0..3 { sum[k] += u32::from(c[k]); }
        } }
        if n == 0 { continue; }
        let rgb = [(sum[0] / n) as u8, (sum[1] / n) as u8, (sum[2] / n) as u8];
        if one && total == 64 { *plain.entry(rgb).or_default() += 1; }
        flat.push(one);
        out.push(Shape { x: x0 as i16, y: y0 as i16, w: (x1 - x0) as u8, h: (y1 - y0) as u8, rgb, cover: (n * 255 / total) as u8, raised: true });
    } }
    // A far layer covers at least a quarter of the screen with one plain color.
    if let Some((far, _)) = plain.into_iter().filter(|(_, n)| *n >= 32 * 30 / 4).max_by_key(|(_, n)| *n) {
        for (s, one) in out.iter_mut().zip(flat) { if one && s.rgb == far { s.raised = false; } }
    }
    out
}

/// One shape for each sprite in the table `oam` that has a solid pixel in `layer` (256x240 RGBA, the sprites
/// alone on a clear background). `height` is 8 or 16.
pub fn sprite_shapes(oam: &[u8], height: u8, layer: &[u8]) -> Vec<Shape> {
    let mut out = vec![];
    for s in oam.chunks_exact(4) {
        if s[0] >= 0xEF { continue; }
        let (left, top) = (i32::from(s[3]), i32::from(s[0]) + 1);
        let (mut sum, mut n) = ([0u32; 3], 0u32);
        for y in top..(top + i32::from(height)).min(240) { for x in left..(left + 8).min(256) {
            let i = (y * 256 + x) as usize * 4;
            if layer[i + 3] == 0 { continue; }
            n += 1; for k in 0..3 { sum[k] += u32::from(layer[i + k]); }
        } }
        if n == 0 { continue; }
        out.push(Shape { x: left as i16, y: top as i16, w: 8, h: height, rgb: [(sum[0] / n) as u8, (sum[1] / n) as u8, (sum[2] / n) as u8],
            cover: (n * 255 / (8 * u32::from(height))) as u8, raised: true });
    }
    out
}

/// Depths for the pixel-art view, out of 255: a far layer one sheet deep, things set back, and the level itself.
pub const FAR: u8 = 21;
pub const MID: u8 = 85;
pub const FULL: u8 = 255;
/// Not a depth: drawn on the front sheet alone, so it has no sides. For a status bar.
pub const FLAT: u8 = 254;
const PASSED: u64 = 8;    // times a kind of tile must be seen with a sprite in front of it
const OFTEN: u64 = 250;   // and at least one time in this many that the kind is on screen at all
const IN_FRONT: usize = 32; // of a tile's 64 pixels, how many a sprite must cover to count as in front

/// Gives each pixel of the background a depth. Left alone, everything drawn stands out the same.
///
/// With `layers` on it also sorts the background into layers from the picture alone, learning as the game is
/// played. This is a guess and goes wrong somewhere in most games, so it is off unless asked for. It rests on one
/// thing true of side-scrollers in general: characters walk in front of scenery and not through the ground. A
/// kind of tile (told by its pixels) that sprites are often seen right in front of is scenery and is set back,
/// wherever it appears; every other tile is the level and stands out fully. "Often" is for its share of the
/// screen: the ground is everywhere, and a beaten enemy dropping through it now and then does not count.
/// Nothing here knows the game.
#[derive(Default)]
pub struct Diorama {
    /// Whether to guess which tiles are scenery and set them back. Off unless asked for: with it off, everything
    /// drawn stands out the same, which is never wrong.
    pub layers: bool,
    seen: HashMap<u64, (u64, u64)>, strips: HashMap<u64, u64>, held: Vec<u32> }

fn kind(p: &[u8], x0: i32, y0: i32, w: i32, h: i32) -> u64 {
    let mut k = 0xcbf29ce484222325u64 ^ (w as u64) << 8;
    for y in y0..y0 + h { for x in x0..x0 + w { for b in &p[(y * 256 + x) as usize * 4..][..3] { k = (k ^ u64::from(*b)).wrapping_mul(0x100000001b3); } } }
    k
}

impl Diorama {
    /// A depth for each pixel of `background` (256x240 RGBA, no sprites): 0 where nothing is drawn. `tiles` are
    /// its shapes from `tile_shapes`; `front` is true where a sprite drawn in front of the background has a pixel.
    /// `held` says, for each of the picture's 240 rows (fewer are taken as false), whether the game drew it under a
    /// different scroll from the level's: a status bar. Rows seen so for half a second are remembered, since nothing marks them out
    /// while the level's scroll happens to match, and what is in them is drawn flat.
    pub fn heights(&mut self, background: &[u8], backdrop: [u8; 3], tiles: &[Shape], front: &[bool], held: &[bool]) -> Vec<u8> {
        // Half a second of it, so that one odd frame does not flatten part of the level for good.
        self.held.resize(240, 0);
        for (n, now) in self.held.iter_mut().zip(held) { *n += u32::from(*now); }
        let still = |y: i32| self.held[y as usize] >= 30;
        let mut out = vec![0u8; 256 * 240];
        // Empty pixels in a patch of 64 or more are open (sky, a gap between platforms); a smaller patch shut in
        // by drawn pixels is a hole in whatever surrounds it.
        let empty = |i: usize| background[i * 4..i * 4 + 3] == backdrop;
        let (mut open, mut seen, mut patch) = (vec![false; 256 * 240], vec![false; 256 * 240], vec![]);
        for start in 0..256 * 240 {
            if seen[start] || !empty(start) { continue; }
            patch.clear(); patch.push(start); seen[start] = true;
            let mut next = 0;
            while next < patch.len() {
                let (i, x) = (patch[next], patch[next] % 256); next += 1;
                for j in [(x > 0).then(|| i - 1), (x < 255).then(|| i + 1), i.checked_sub(256), (i + 256 < 256 * 240).then(|| i + 256)].into_iter().flatten() {
                    if !seen[j] && empty(j) { seen[j] = true; patch.push(j); }
                }
            }
            if patch.len() >= 64 { for i in &patch { open[*i] = true; } }
        }
        // What is known of each tile on its own: a depth that is settled (a status bar, a far layer), or else
        // whether its kind is set back (`None` for a tile of one plain color, which could belong to anything).
        enum Known { Depth(u8), Back(Option<bool>) }
        let mut known: Vec<Known> = Vec::with_capacity(tiles.len());
        let mut colors: Vec<Vec<([u8; 3], u32)>> = Vec::with_capacity(tiles.len());   // most used first
        let mut place: HashMap<(i32, i32), usize> = HashMap::new();
        // A tile is found by its right and bottom edges, which a tile cut by the left or top of the picture keeps.
        let corner = |s: &Shape| {
            let (x0, y0, w, h) = (i32::from(s.x), i32::from(s.y), i32::from(s.w), i32::from(s.h));
            (if w < 8 && x0 + w == 256 { x0 + 8 } else { x0 + w }, if h < 8 && y0 + h == 240 { y0 + 8 } else { y0 + h })
        };
        for (index, s) in tiles.iter().enumerate() {
            let (x0, y0, w, h) = (i32::from(s.x), i32::from(s.y), i32::from(s.w), i32::from(s.h));
            let whole = w == 8 && h == 8;
            place.insert(corner(s), index);
            let mut used: Vec<([u8; 3], u32)> = vec![];
            for y in y0..y0 + h { for x in x0..x0 + w {
                let i = (y * 256 + x) as usize;
                if empty(i) { continue; }
                let c = [background[i * 4], background[i * 4 + 1], background[i * 4 + 2]];
                match used.iter_mut().find(|u| u.0 == c) { Some(u) => u.1 += 1, None => used.push((c, 1)) }
            } }
            used.sort_by(|a, b| b.1.cmp(&a.1));
            let plain = used.len() == 1 && used[0].1 == (w * h) as u32;
            colors.push(used);
            // A tile part-way off the left or right edge is known by the strip that shows.
            let key = if whole { kind(background, x0, y0, 8, 8) }
                else { *self.strips.get(&(kind(background, x0, y0, w, h) ^ if x0 == 0 { 0x9e37 } else { 0x79b9 })).unwrap_or(&0) };
            let plain = plain && (whole || key == 0);   // a strip of a tile that is known is that tile, plain or not
            if whole && s.raised && !plain && !(y0..y0 + 8).all(still) {
                // In front means across the whole tile: a character pushed up against a wall overlaps only its edge.
                let on = |i: i32| front[((y0 + i / 8) * 256 + x0 + i % 8) as usize];
                let across = (0..8).all(|c| (0..8).any(|r| on(r * 8 + c))) && (0..8).all(|r| (0..8).any(|c| on(r * 8 + c)));
                let n = self.seen.entry(key).or_default(); n.0 += 1;
                if across && (0..64).filter(|i| on(*i)).count() >= IN_FRONT {
                    n.1 += 1;
                    if n.1 == PASSED { for cut in 1..8 { self.strips.insert(kind(background, x0, y0, cut, 8) ^ 0x79b9, key); self.strips.insert(kind(background, x0 + 8 - cut, y0, cut, 8) ^ 0x9e37, key); } }
                }
            }
            let back = self.layers && self.seen.get(&key).is_some_and(|(seen, passed)| *passed >= PASSED && passed * OFTEN >= *seen);
            known.push(if (y0..y0 + h).all(still) { Known::Depth(FLAT) } else if !s.raised { Known::Depth(FAR) }
                else { Known::Back(if plain || (!whole && key == 0) { None } else { Some(back) }) });
        }
        // Tiles that touch and share a color are one thing (a hill, a pipe, a wall), and one thing has one depth:
        // set back if a third of its patterned tiles are of kinds that are. A character crosses only the foot of
        // a hill, and a plain tile inside one says nothing by itself.
        let shares = |a: usize, b: usize| {
            let has = |list: &[([u8; 3], u32)], c: [u8; 3]| list.iter().any(|u| u.0 == c && u.1 >= 4);
            match (colors[a].first(), colors[b].first()) { (Some(x), Some(y)) => has(&colors[b], x.0) || has(&colors[a], y.0), _ => false }
        };
        let mut depths = vec![0u8; tiles.len()];
        let mut grouped = vec![false; tiles.len()];
        for start in 0..tiles.len() {
            match known[start] { Known::Depth(d) => { depths[start] = d; continue; } Known::Back(_) if grouped[start] => continue, _ => {} }
            let mut group = vec![start]; grouped[start] = true;
            let mut next = 0;
            while next < group.len() {
                let at = group[next]; next += 1;
                let (x, y) = corner(&tiles[at]);
                for near in [(x - 8, y), (x + 8, y), (x, y - 8), (x, y + 8)] {
                    let Some(&other) = place.get(&near) else { continue };
                    if !grouped[other] && matches!(known[other], Known::Back(_)) && shares(at, other) { grouped[other] = true; group.push(other); }
                }
            }
            let (mut back, mut patterned) = (0, 0);
            for i in &group { if let Known::Back(Some(b)) = known[*i] { patterned += 1; back += usize::from(b); } }
            let depth = if back > 0 && back * 3 >= patterned { MID } else { FULL };
            for i in group { depths[i] = depth; }
        }
        for (index, s) in tiles.iter().enumerate() {
            let depth = depths[index];
            let (x0, y0, w, h) = (i32::from(s.x), i32::from(s.y), i32::from(s.w), i32::from(s.h));
            // A tile of the level that is mostly filled is one slab: holes inside it are part of it.
            let slab = depth == FULL && s.cover >= 128;
            for y in y0..y0 + h { for x in x0..x0 + w {
                let i = (y * 256 + x) as usize;
                if !empty(i) || (slab && !open[i]) { out[i] = depth; }
            } }
        }
        out
    }
}

impl Emu {
    /// For each of the 31 rows of tiles, whether `picture` (the background without sprites) is not what the scroll
    /// at the end of the frame would draw there: the row was drawn under another scroll.
    pub fn other_rows(&self, picture: &[u8]) -> Vec<bool> {
        let (redrawn, mask) = (self.redraw_background(), self.sprite_mask(&[]));
        let (_, fine_y) = self.fine_scroll();
        (0..31).map(|row: i32| {
            let top = row * 8 - fine_y;
            let (mut differ, mut seen) = (0, 0);
            for y in top.max(0)..(top + 8).min(240) { for x in 8..256usize {
                let i = y as usize * 256 + x;
                if mask[i] { continue; }
                seen += 1; if picture[i * 4..i * 4 + 3] != redrawn[i * 4..i * 4 + 3] { differ += 1; }
            } }
            differ * 8 > seen
        }).collect()
    }
    /// True where a sprite that is drawn in front of the background has a solid pixel.
    pub fn front_sprite_mask(&self) -> Vec<bool> {
        let mut oam = self.oam().to_vec();
        for s in oam.chunks_exact_mut(4) { if s[2] & 0x20 != 0 { s[0] = 0xFF; } }
        crate::emu::sprite_pixels(&oam, self.sprite_height(), &|a| self.nametable(a), self.sprite_table(), &[])
    }
    /// The depth of each pixel of the background for the pixel-art view; see `Diorama`.
    pub fn heights(&mut self, d: &mut Diorama) -> Vec<u8> {
        let (rgba, _) = self.palette();
        let (tiles, _) = self.shapes();
        let (picture, front) = (self.background_picture(), self.front_sprite_mask());
        let (_, fine_y) = self.fine_scroll();
        let other = self.other_rows(&picture);
        let held: Vec<bool> = (0..240).map(|y| other[((y + fine_y) / 8) as usize]).collect();
        d.heights(&picture, [rgba[0], rgba[1], rgba[2]], &tiles, &front, &held)
    }
    /// The current frame as plain shapes: background tiles, then sprites.
    pub fn shapes(&mut self) -> (Vec<Shape>, Vec<Shape>) {
        let (rgba, _) = self.palette();
        let (fine_x, fine_y) = self.fine_scroll();
        // Rows of tiles where the picture is not what the scroll at the end of the frame would draw were drawn
        // under another scroll. The hidden left edge and anything under a sprite are left out of the comparison.
        let picture = self.background_picture();
        let other = self.other_rows(&picture);
        let tiles = tile_shapes(&picture, [rgba[0], rgba[1], rgba[2]], fine_x, fine_y, &other, if self.left_edge_hidden() { 8 } else { 0 });
        let (oam, height) = (self.oam().to_vec(), self.sprite_height());
        (tiles, sprite_shapes(&oam, height, &self.sprite_layer(&[])))
    }
}
