# Rights

What may be stored, committed and shared, and what may not. Read this when the pack is set up, before you put
anything into the look book, before the first commit, and again before anything is pushed, published, shared as
a pack file (`13-sharing-a-pack.md`) or sent to the kit as a pull request. "The repository" below is the
pack's own, `packs/<name>/`; the engine's repository ignores it.

**You are not a lawyer and do not decide rights questions.** Your job is to keep the project in a state where
nothing questionable has been shared by accident, to record where every item came from, and to put each doubt
to the owner in plain words with what you found. The owner decides. Never tell the owner that something "is
fine to publish"; say what its source states and what you could not confirm.

## Three places, three levels of care

| Place | What may be there |
|---|---|
| The owner's machine, outside Git (the ROM's own folder, the working folder, `lookbook/private/`) | Anything the owner has. Their decision. |
| The pack's repository, while private | Scripts, the brief, models and sounds made for the pack. Not the ROM. Material taken from the ROM or from other people stays out unless the owner says otherwise. |
| A public repository, a shared pack file, or a pull request to the kit | Only what the owner has the right to give, checked item by item (below). |

A private repository becomes public with one click, with its whole history. Treat every commit as if it
could be published, and you will have nothing to clean up later.

## The ROM

1. **The owner supplies it.** Ask where the file is. Never search for, download or link to a ROM, and do not
   offer to. If they do not have one, stop there and say the kit needs their own copy.
2. **Record only its path,** in `rom-path.local` in the pack folder, which is not committed:
   `kit/tools/new_pack.py` writes a `.gitignore` that covers it, Godot's `.godot/` and `*.pack.zip`. Before the
   first commit, `git -C packs/<name> check-ignore -v rom-path.local` must print a rule.
3. **Never copy it** into the pack, the working folder, a test fixture, a temporary folder you forget, or a
   build output. Tools read it from where it is.
4. **Check it by hash.** `rom report <rom>` prints the SHA-1 without the header. `pack.json` lists only the releases
   you have worked with, and the player refuses anything else with a clear message, because another release may keep
   its facts at other addresses. The hash identifies the file; it is not the file.
5. **Nothing writes to it.** No patching, no modified copy.

The only ROM that will ever appear in the kit is its example game (not yet added), a homebrew published under
its own license.

## Things taken out of the ROM

Captures, memory dumps, stills of the original picture, sprite layers, palettes read from the game, tile maps
and stage maps, and recordings of the original sound all come from the ROM.

- Write them to the working folder (`kit/tools/workdir.py` prints it), which is outside the pack.
  They are rebuildable from the ROM and a script, so nothing is lost by not committing them.
- Stills and palettes you add to the look book as reference go in `lookbook/private/` unless the owner has decided
  otherwise.
- If the game needs a derived file at run time (a stage map the scenery is built from), tell the owner it is
  derived from the ROM and ask whether it is committed or rebuilt on each machine from their own ROM. A
  shared pack file must work without a build step, so this is the owner's decision before sharing; say so early.
- A memory map as text (addresses and what they mean, worked out by you) is the owner's decision too. Flag it
  before the project goes public; do not assume either way.

## Scans and other people's work

- **No scan or photograph of box art, a manual, a magazine page or a strategy guide in a shared project.** If
  the owner supplies one as reference, it goes in `lookbook/private/`, with its entry in the look book's `README.md`
  saying where it came from. Describe in words what to take from it; a description is yours to commit.
- **`lookbook/private/` is ignored by Git from the start** (the look book carries its own ignore rule). Check it
  after the pack is made: `git -C packs/<name> check-ignore -v lookbook/private/anything` must print the rule.
  If it prints nothing, fix the ignore file before any reference material is added.
- **A model made "after" a published picture** contains no scan, but may still raise a question if shared.
  Record it as "private for now; revisit before any release", and flag it to the owner.
- **Story and setting from the web:** summarize in your own words and give the links. Do not paste passages.
- **Names.** The game's title and character names in a public project's name or page are a question for the
  owner, not for you. Flag it.

## Art and sound you generate or find

Before an item goes into the game, write down where it came from, in the look book's `README.md` or the asset's
own notes. Before it is shared, check that record against the source's terms.

- **Made by a script you wrote** (a model built in Blender from code, a sound synthesized from numbers): the
  cleanest case. Record the script's path.
- **Made by a generator** (music, sound, image or texture services): record the service, the date, the plan or
  account type if the owner tells you, and the prompt. Terms differ by service and by plan, and some limit
  commercial use or sharing. You cannot settle this; tell the owner "this came from <service>; its terms
  need checking before the file is shared" and leave the item out of anything public until they answer.
- **Found** (a sample library, a texture site, a font): record the address, the author, the license as stated
  on the page and the date you read it. If a license needs attribution, add the credit where the project lists
  them. If no license is stated, treat it as not shareable and say so.
- **Supplied by the owner:** ask where it came from once, and record the answer in their words.
- **Made by another agent or person on the project:** theirs to describe. Do not commit, move or publish
  their untracked files.

An item with no recorded source is treated as not shareable until one is found.

## Before anything is shared

Sharing is outward-facing: it happens only when the owner explicitly says go, after they have seen exactly
what will become public (see `10-working-with-the-owner.md`).

1. **List every file that would be public** (`git ls-files` on what is to be pushed) and read the list.
2. **Look for ROMs:** any `.nes` file, and any file whose first four bytes are `NES` followed by `0x1A`,
   whatever its name. The kit has no tool for this yet; write a small script.
3. **Look for derived material:** captures, dumps, stills of the original, tile and stage maps, recordings.
4. **Check every model, texture, sound and piece of music** against its recorded source. List separately
   those with a clear record, those needing the owner's decision, and those with none.
5. **Check the history, not only the current files.** A file deleted in a later commit is still in the
   history. If anything that must not be shared was ever committed, say so; the usual answer is to publish
   from a fresh history.
6. **Give the owner the lists** and your doubts, and wait.

## A pull request to the kit

- **May go in:** kit code and tools, guides, fixes to the example, support for more mappers and platforms, and
  what you learned from remastering a game, told in words.
- **May not go in:** any ROM other than the example; anything taken from a commercial ROM (graphics, music data,
  stage maps, captures); scans of box art or manuals; look-book material; art or sound the contributor does not have
  the right to give; your game's own pack (its facts, scripts and assets), which stays in your own repository.
- **Not settled:** whether a game's memory map as text may be contributed. Leave it out and ask.
- If the kit has a contributing guide, it overrides this list. Submitting means agreeing to the kit's license.
- Opening the pull request is outward-facing: the owner says go first. State in it what was checked and what
  was not.

## Done when

- `rom-path.local`, the working folder and `lookbook/private/` are all shown as ignored or outside the repository.
- No file in the repository or its history is a ROM or was taken from one, or each such file is there by the
  owner's recorded decision.
- Every model, texture, sound and track in the game has a recorded source.
- Before sharing: the owner has the full file list and the three lists from step 4, and has said go.

## Traps

- **A ROM copied "just for the test".** Fixtures get committed. Make tests read the path from the local
  setting, and skip them when it is absent.
- **Stills of the original in a public readme or a pull request.** They are taken from the ROM. Ask first.
- **Approval pages.** A page built by `kit/tools/approval_page.py` has its pictures and sounds inside it; if
  they include the original's, the page is derived material too. Keep it in the working folder.
- **An ignore rule added after the file was committed.** Git keeps tracking it. Check with `git ls-files`.
- **"It is generated, so it is free to share."** Not something you can know. Record and flag.
- **Deciding on the owner's behalf because the answer seems obvious.** State what you found; they decide.
