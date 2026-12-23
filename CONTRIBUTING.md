# Contributing

Fixes, tools, guides, support for more cartridges and platforms, and what you learned from remastering a game are welcome.

**What cannot come in**

- Any commercial game's ROM, or anything taken from one: graphics, music data, stage maps, captures, stills.
- Scans of boxes, manuals or magazines.
- Art or sound you do not have the right to give.
- A pack. It belongs in its maker's own repository.
- A particular game's memory addresses. Whether to accept those is not decided yet; open an issue first.

**Terms.** By sending a change you agree that it is yours to give, that it is licensed like the rest of the project
(`COPYRIGHT.md`, its pack permission included), and that your name may appear in the history. You keep the copyright in it.

**In the pull request,** say what changed, what you checked, and what you did not check. If an AI agent wrote it, say so,
and read it before you send it.

**Before sending**

```
cargo test --release --manifest-path kit/core/Cargo.toml
python3 kit/tools/test_tools.py
cargo build --manifest-path player/bridge/Cargo.toml
python3 kit/tools/test_kit.py
godot --headless --path player --import
for t in start menu play; do godot --headless --path player -s tests/${t}_test.gd; done
```
