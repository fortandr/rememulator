#!/bin/zsh
# Rememulator. Copyright (C) 2026 Andrew Fort. GPL-3.0-or-later, with added terms: see COPYRIGHT.md.
# new_pack.sh <rom> <Name>: starts a pack for a game, in packs/<name>/ beside kit/ and player/.
# <Name> is the game's name as one word starting with a capital, letters and digits only (SuperMario).
#
# A pack is a Godot project while it is being made: open it in Godot, or run it with
#   godot --path packs/<name> -- --rom <rom>
# It starts as the prototype (pixel art in 3D; F3 plain blocks; F1 the original). It holds pack.json (which ROM
# it is for), facts.gd (what the game's memory means: nothing yet), and a main script. The kit and the player's
# console are linked in, not copied, so every pack runs on the same ones. The ROM is read where it is and never
# copied; its path goes in rom-path.local in the pack, which Git ignores.
kit="${0:A:h:h}"; top="${kit:h}"
[[ -r "$1" && "$2" =~ '^[A-Z][A-Za-z0-9]*$' ]] || { print -u2 "usage: new_pack.sh <rom.nes> <Name>   (Name: one word, capital first, letters and digits)"; exit 1; }
[[ -d "$top/player" ]] || { print -u2 "player/ must be beside kit/; looked in $top."; exit 1; }
for d in "$HOME/.cargo/bin" /opt/homebrew/opt/rustup/bin /usr/local/opt/rustup/bin; do [[ -x "$d/cargo" ]] && path+=("$d"); done
rom="${1:A}"; name="$2"; slug="${(L)$(print -r -- "$name" | sed -E 's/([a-z0-9])([A-Z])/\1-\2/g')}"; pack="$top/packs/$slug"
[[ -e "$pack" ]] && { print -u2 "$pack is already there; nothing was changed."; exit 1; }
print "Building the tools (a few minutes the first time)..."
(cd "$kit/core" && cargo build --release --quiet --bin rom) && (cd "$top/player/bridge" && cargo build --quiet) || { print -u2 "The build failed; the messages above say why."; exit 1; }
report=$("$kit/core/target/release/rom" report "$rom" --frames 1) || { print -u2 "$report"; exit 1; }
sha=${${(M)${(f)report}:#SHA-1*}##*: }
uses_cart=false; [[ "$report" == *"battery: yes"* ]] && uses_cart=true

mkdir -p "$pack" && cd "$pack" || exit 1
print -r -- "$rom" > rom-path.local
print -l ".godot/" "rom-path.local" "*.pack.zip" > .gitignore
ln -s ../../kit/godot kit; ln -s ../../player/bridge/target console
cat > pack.json <<END
{
 "name": "$name",
 "rom_sha1": ["$sha"],
 "uses_cart_ram": $uses_cart,
 "player": 1,
 "facts": "facts.gd"
}
END
cat > facts.gd <<'END'
extends RefCounted
## What this game's memory means. `w` is the console's 2 KB of RAM ($0000-$07FF) after a frame; return what is
## happening as named values. Nothing is known yet. Every address read here must have a row in docs/memory-map.md
## saying how it was found. For example, once confirmed:
##   return {"complete": true, "player": {"x": w[0x00A3] + 256 * w[0x00A4], "y": w[0x00A6]}, "enemies": []}
func snapshot(w: PackedByteArray) -> Dictionary:
	return {"complete": true}
END
cat > main.gd <<END
extends Prototype
## $name. It starts as the prototype: the game's pixel art stood out in 3D (F3 for plain blocks, F1 for
## the original). Take things over a kind at a time: draw them in _draw(state, steps) after super._draw(state,
## steps), under the \`level\` node, and return their rectangles from _own_shapes() so they get no block.
## The player supplies the game; \`state\` is what facts.gd returns.
END
cp "$kit/prototype/main.tscn" main.tscn
sed "s/^config\/name=.*/config\/name=\"$name pack\"/; s#^run/main_scene=.*#run/main_scene=\"res://main.tscn\"#" "$top/player/project.godot" > project.godot
sed 's#res://bridge/target/#res://console/#' "$top/player/console.gdextension" > console.gdextension
mkdir -p docs scripts tools tests models audio art; touch art/.gdignore # art: what models are made from, which Godot must not import
 cp "$kit/guides/templates/check_replays.sh" tools/ && chmod +x tools/check_replays.sh
[ -f scripts/expected.txt ] || echo "# name | extra options | frames | hash | changed tiles" > scripts/expected.txt
cp -R "$kit/lookbook-template" lookbook  # reference material for the look; lookbook/private is ignored by Git
# The project's papers, from the guides' templates, with the names already in them. The agent fills in the rest.
t="$kit/guides/templates"
sed "s#packs/<name>#packs/$slug#g; s/<Name of the project>/$name/" $t/project-brief.md > AGENTS.md
sed "s/<game name>/$name/; s/<from rom report>/$sha/" $t/memory-map.md > docs/memory-map.md
cp $t/rules.md RULES.md; sed "s#packs/<name>#packs/$slug#g" $t/handoff.md > HANDOFF.md
print -l "# For agents" "" "Read \`HANDOFF.md\` before anything else, at the start of every prompt. Then read \`AGENTS.md\`." > CLAUDE.md
godot --headless --path . --import >/dev/null 2>&1 # the first time, it complains of classes it has not met yet
wrong=$(godot --headless --path . --quit-after 2 2>&1 | grep ERROR) && { print -u2 "The pack was made, but does not load:"; print -u2 -r -- "$wrong"; exit 1; }
[[ -d "$top/player/.godot" ]] || godot --headless --path "$top/player" --import >/dev/null 2>&1 # so that it can play the pack file
print "Made $pack"
print "Run it:        godot --path packs/$slug -- --rom \"\$(cat packs/$slug/rom-path.local)\" --work \"\$(kit/tools/workdir.sh)\""
print "Share it:      python3 kit/tools/make_pack.py packs/$slug packs/$slug/$slug.pack.zip   (then: godot --path player -- --pack <that file> --rom <rom>)"
