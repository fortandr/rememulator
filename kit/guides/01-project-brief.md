# The project brief

The project brief is the one file every agent reads first, in every session: `AGENTS.md` at the top of the game's
pack folder (`packs/<name>/`). Read this guide when you set the pack up (it is in the pack from the start, as a template; `kit/START-HERE.md` has
you fill it from the answers noted until then), and again whenever you are about to tell the
owner something about the project that is not yet written in the brief. The template is
`kit/guides/templates/project-brief.md`.

## Why it exists

A long session loses its early context, and a second agent never had it. In the project this kit came from, the
long sessions ran out of context about thirteen times; each time, what carried over intact was whatever was in a
file, and nothing else. The brief is where the things that must not be lost are kept: what is being made and
why, what the owner cares about, how the pieces fit, the rules, the commands, and the traps.

It is not a log. What changed last, and who is working on what, belong in the hand-off log
(`11-hand-offs.md`). The brief changes slowly and is always true as it stands.

## Method

1. **Start from `AGENTS.md`** at the top of the pack folder: `kit/tools/new_pack.sh` has put the template there. If an agent's tooling reads a different
   file name first (for example `CLAUDE.md`), make that file two lines that say "read `AGENTS.md`" and "read
   `HANDOFF.md` before anything else". Never keep two copies of the brief.
2. **Fill each part** as described below, from the owner's answers in `kit/START-HERE.md` and from what you
   have measured. Leave a part as "not yet known" when it is; do not fill it with a guess that reads as fact.
3. **Mark your own guesses.** Anything you chose or inferred and the owner did not say gets a visible mark:
   `[my call]` after a choice, or a heading such as "What this means for the look (the agent's reading, not the
   owner's decision)". When the owner confirms one, remove the mark and add the date; when they overrule it,
   replace it. The reason: a later session cannot tell a guess from a decision unless the file says which is
   which, and will defend your guess to the owner as if it were theirs.
4. **Keep it short enough to read every time**: about 150 to 200 lines. Detail goes in its own file (the design,
   `docs/memory-map.md`, `docs/sound-inventory.md`) and the brief points to it.
5. **Show the owner the first filled-in brief** and ask them to correct "what and why" and "story and look".
   Those two parts are theirs; the rest is yours to keep accurate.

## What goes in each part

**What we are building and why.** Three to six sentences in the owner's terms: which game and release, what is
replaced, what stays, and what the owner wants it to feel like, in their own words where you have them. State
the principle that the original game decides everything that happens and the project only replaces what is seen
and heard, because every later argument about "can we change this?" is settled by it.

**The story and the look.** The game's setting as a few bullets, with the source of each fact (the manual, a
named web page), and where sources disagree, say so. Then the look the owner asked for, quoting them. Then,
separately and marked as yours, what you take that to mean for how things should look. In the project this kit
came from, the owner's feedback on looks usually came with a reason from the story ("that debris should fall,
because only the player's machine can turn gravity over"); an agent that has the story in front of it can
anticipate such reasons. Reference images live in the look book (`lookbook/` in the pack folder), not here; the brief
names the look book and says to read it before making anything.

**How it works.** A small diagram of the path from ROM to screen: the player's emulator, the pack's facts script
(`facts.gd`), the runner, and the pack's own view, which starts as the prototype's plain blocks (anything not yet
replaced stays a block there, and F1 shows the original picture). Under it, the few facts a newcomer needs:
the game is the only source of truth; where the memory map is (`docs/memory-map.md`); how the original and the new
view are mixed; where sound comes from; what the tests rest on (recorded inputs and hashes, see
`04-proving-nothing-changed.md`).

**Stack.** A table of each tool with its exact version, as reported by `kit/tools/check_machine.sh`, and the
accepted ROM: release, mapper and sizes as reported by `rom report`. The ROM's SHA-1 belongs in `pack.json`,
which the player checks it against, and at the top of the memory map; it need not be repeated here.

**Hard rules.** Rules that are never traded off. Start with the three the kit requires:
the ROM is never copied into the pack, bundled or committed; nothing writes to the played game's memory
(test writes only in scripted runs); no scan of a box or manual is committed. Then add the owner's own standing
rules about the result as they are given, each with its date and "owner's rule". Rules about how to work with
the owner (comps first, commit only when asked) go in `RULES.md` (see `10-working-with-the-owner.md`).

**Layout.** A table: path, what it is. Say which folders are large and rebuildable, which are never edited by
hand, and where working files go (`work-path.local`). State once that nothing about this game is ever added
under `kit/` or `player/`, and that paths are given from the pack folder while commands are run from the engine
folder.

**Build, run, check.** The exact commands, copyable, each with a comment saying when to run it: build, play
(with the keys), the tests, the replay check, the full check. After the commands, one or two sentences on what
a passing run prints. Every command here must have been run by you on this machine; leave out
any that cannot exist yet and add it when it does.

**Things that bite.** One line each: a specific trap you hit, and the way round it. Add the line the moment the
trap costs you time, not at the end of the session. Examples of the kind (from the project this kit came from):
"a script parse error makes a scripted run hang forever; run the engine's headless check first"; "this machine
has no `timeout` command". Remove a line when its cause is fixed.

## When to update it

- **At once**, in the same turn: a new hard rule from the owner; a trap that cost time; a command that changed;
  a folder that moved; a decision by the owner that confirms or overrules one of your marked guesses.
- **During set-up:** after each answer in `kit/START-HERE.md` (in `set-up-notes.md` in the working folder until
  the pack exists), so that a session that ends part-way can be resumed from the first unanswered part.
- **At the end of each session:** read it top to bottom and correct anything no longer true.
- **Not for progress.** "Stage 2 scenery done" goes in the hand-off log or the end-of-session summary.

When the owner gives direction about the look in chat that will matter again ("no planet surface in the
background"), write it into the look book's `README.md`, and into the brief only if it is a rule for everything.

## Done when

- A fresh agent given only the brief and the files it points to can build, run and check the game without
  asking, and can say in two sentences what the owner wants. Test this literally when you can: start a fresh
  session, give it the brief, and ask.
- Every command in it has been run as written. Every path in the layout table exists.
- Every statement that is your guess is marked as yours. No part is blank; unknown parts say "not yet known".
- The owner has read "what and why" and "story and look" and corrected them.

Report to the owner what you checked and what you did not, as two separate lists.

## Traps

- **A guess written as a fact.** In the project this kit came from, the agent twice told the owner something
  about the game that was wrong (which item appears first; what a numbered sound was). State only what a file
  records with its evidence; otherwise say "not checked".
- **Two files that both claim to be the brief.** They drift, and each agent reads a different one. One brief;
  every other entry file points to it.
- **The brief as a diary.** Dated accounts of what was done make it too long to read every prompt, and then it
  is not read. Move them to the log.
- **Commands copied from memory.** A command that was right last week fails after a folder moves. Run it, then
  paste it.
- **Rules that live only in chat.** A rule the owner gave two hours ago will not survive the session losing
  context. Write it down in the same turn it is given.
- **Stale "things that bite".** A trap whose cause was fixed still sends agents round it. Delete it.
- **The ROM path or the owner's private folders in the brief.** The path goes in `rom-path.local`, which is
  not committed; the brief names that file only.
