<p align="center"><img src="player/icon.png" width="160" alt="Rememulator logo"></p>

# Rememulator

**Created by Andrew Fort, [Lukantan Games](https://gaming.lukantan.com).**

Play an NES game the way you remember it. Rememulator runs your own, unmodified ROM in an emulator, reads what the game is
doing from its memory, and lets a *pack* replace what you see and hear: 3D models, lighting, effects, music. The original
game still decides everything that happens, so it plays exactly as it always did. One key switches back to the original
picture.

With no pack, any game it can run is shown with its own pixel art standing out in 3D.

**No game is included,** and none will be supplied. You need your own ROM file.

## Download

Ready-made apps for Mac and Windows are on the [Releases page](https://github.com/fortandr/rememulator/releases). Unzip one and
read its `READ ME.txt`: neither app is signed by Apple or Microsoft, so the first time you open it your computer will ask whether
to trust it.

## Report a problem

[Open an issue](https://github.com/fortandr/rememulator/issues/new/choose). If the game is running, press F9 first: it copies a fault
report to paste in, and saves a picture. Feedback and ideas are welcome there too. Please do not attach a ROM.

## What is here

| Folder | What it is |
|---|---|
| `player/` | The app. It plays a ROM, by itself or with the pack that matches it. |
| `kit/` | What packs are made with: the emulator wrapper, the prototype view, tools and written guides. |
| `packs/` | Yours. Each pack you make goes here as its own repository; this one ignores the folder. |

## Make a pack

You make the choices and judge the result; an AI coding agent does the technical work, with as much of your own hand in it as you
like. Open the agent in this folder and say:

> Read kit/START-HERE.md and help me remaster my game.

More about how it works is in [kit/README.md](kit/README.md), and the method is in [kit/guides](kit/guides/README.md).

## Run it from source

You need Rust, Godot 4.8 or newer, and Python with numpy, on a Mac or a Windows PC. [kit/README.md](kit/README.md), "Set up the computer",
has the lines to install them; `python3 kit/tools/setup.py` says what is missing, and on Windows makes the links the project needs.
It has been used on macOS. On Windows it is tested on GitHub's machines, with no window; nobody has yet tried it on a real PC. The first build takes several minutes and downloads Rust packages.

```
git clone https://github.com/fortandr/rememulator.git
cd rememulator
python3 kit/tools/setup.py
cargo build --manifest-path player/bridge/Cargo.toml
godot --headless --path player --import
godot --path player
```

On Windows write `python` for `python3`, and `godot_console` for `godot`.

Packs are not sandboxed: a pack is script that runs with your own rights. Load only packs from people you trust.

## License and credit

Copyright (C) 2026 Andrew Fort. Free software under the GNU GPL, version 3 or later: you may use, change and share it, but a
version you share must stay open under the same terms and keep the credit. Packs may use any terms their makers choose. The
name and the logo are reserved, so a modified version needs its own. The exact terms are in [COPYRIGHT.md](COPYRIGHT.md).

It stands on [TetaNES](https://github.com/lukexor/tetanes) (the emulator core), [Godot](https://godotengine.org) and
[godot-rust](https://godot-rust.github.io). Their licenses, and everyone else's, are in `THIRD-PARTY-NOTICES.txt`.

Not connected with or endorsed by Nintendo or any game's publisher.
