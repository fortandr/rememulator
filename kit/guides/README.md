# Guides

The written method: how to remaster a game with the Rememulator kit ("the kit"). Written to the agent
doing the work. Read `../START-HERE.md` first; it makes the game's pack and sends you here. Commands are run
from the engine folder (the one holding `kit/`, `player/` and `packs/`); a path that does not start with one of
those is inside the pack folder, `packs/<name>/`.

| Guide | Read it |
|---|---|
| [01 Project brief](01-project-brief.md) | when setting the pack up, and whenever a fact every agent needs changes |
| [02 First three steps](02-first-three-steps.md) | before any work on the game: prove the data, blockout, first asset |
| [03 Finding the game's facts](03-finding-the-games-facts.md) | whenever you need to know where the game keeps something |
| [04 Proving nothing changed](04-proving-nothing-changed.md) | before the first change, and before calling any change done |
| [05 Making a model](05-making-a-model.md) | before replacing a sprite with a model |
| [06 Animating from game state](06-animating-from-game-state.md) | before a model moves |
| [07 Effects](07-effects.md) | before shots, explosions, trails, pickups, hits |
| [08 Scenery](08-scenery.md) | before replacing the background |
| [09 Music and sound](09-music-and-sound.md) | before replacing any song or sound effect, or making new ones (the Suno MCP is recommended there) |
| [10 Working with the owner](10-working-with-the-owner.md) | at the start, and again when a long session resumes |
| [11 Hand-offs](11-hand-offs.md) | at the start of every session and every prompt, and at the end of every session |
| [12 Rights](12-rights.md) | when the pack is set up, before the first commit, and before anything is shared |
| [13 Sharing a pack](13-sharing-a-pack.md) | before the pack is given to anyone as a file |

Fill-in files are in `templates/`: the project brief (it becomes `AGENTS.md`), the memory map
(`docs/memory-map.md`), the hand-off log (`HANDOFF.md`) and the standing rules (`RULES.md`), all in the pack.

These guides are drafts. They were written from one project and have not yet been followed from scratch on a second
game; one game has been through a pack, and packs have been made on macOS only; where one is wrong or leaves you stuck, fix
the guide as part of the work.
