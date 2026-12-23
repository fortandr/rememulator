# Hand-offs

How work passes between two agents on the same project, and between one session and the next. Read this when
the project is set up, at the start of any session, and before you end one. The log is always made, for one
agent or two: `kit/tools/new_pack.sh` puts an empty one, `HANDOFF.md`, at the top of the
pack folder (`packs/<name>/`). The files below are all in that folder, which is the owner's own Git repository.

## What survives

Only what is in a file. In the project this kit came from, the long sessions lost their context about thirteen
times, and two different agents worked in the same folder without ever seeing each other's conversation. Each
time, what carried over intact was exactly four things: the project brief, the hand-off log, the memory map and
the saved standing rules. Anything agreed only in chat was gone.

So: if the next session or the other agent will need it, it goes in one of these before you stop.

| File | Holds | Changes |
|---|---|---|
| `AGENTS.md` (the brief, `01-project-brief.md`) | what, why, how, rules, commands, traps | slowly |
| `HANDOFF.md` (this guide) | who is on what, what changed, what was and was not checked | every task |
| `docs/memory-map.md` (`03-finding-the-games-facts.md`) | every address with its evidence, and what is not known | when a fact is found |
| `RULES.md` (`10-working-with-the-owner.md`) | the owner's standing rules | when the owner gives one |
| `lookbook/README.md` | the look, the owner's direction about it | when the owner gives direction |

Use the log even with one agent. The next session is, in effect, a different agent.

## The log

`HANDOFF.md` has five parts, in this order.

1. **Who is working on what:** a table with one row per agent: what it is doing now, and which files it has
   claimed.
2. **Where things stand:** the end-of-session summary (below), replaced each time, not appended to.
3. **Notes from agent A to agent B,** newest first.
4. **Notes from agent B to agent A,** newest first. (With one agent, one notes section.)
5. **Tried and turned down:** one line for each thing the owner refused, so nobody offers it again.

Each agent writes only in its own notes section and its own row of the table. To answer the other agent, write
a note in your own section; never edit theirs. This keeps two agents from editing the same lines at once. The
two shared parts are the exception: whoever ends a session rewrites "Where things stand", and either agent adds
a line to "Tried and turned down".

## Method

1. **At the start of every prompt, before anything else, read `HANDOFF.md`:** the table, the summary, and every
   note from the other agent that is newer than the last one you acted on. Every prompt, not every session: the
   other agent may have written while you were working. Put this instruction in the file your tooling reads
   first, so it is obeyed even after a loss of context.
2. **Claim before you edit.** Add the files you are about to change to your row. If a file you need is in the
   other agent's row, do not touch it: write a note asking, and work on something else or tell the owner.
3. **Clear the claim when the task is done.** A claim left behind blocks the other agent for nothing. Long-held
   claims are fine for an area you own (all the scenery files, say); say so in "working on".
4. **After each set of changes the owner asked for, write an entry** at the top of your notes section, before
   you report to the owner. An entry holds five things:
   - **What changed**, in terms of what is seen or heard, and at whose request ("owner's call").
   - **Which files**, by path, including generated ones that were rebuilt.
   - **What was checked**, specifically: which replays matched, which tests ran, which stills were looked at.
   - **What was not checked**: "not seen in motion", "not heard by me", "full check not rerun".
   - **What the other must know:** names and interfaces that changed, names they must keep if they regenerate
     something, a rebuild they must do before running, whether it is committed.
5. **Head each entry with the date and a title that says the change**, so it can be found by scanning.
6. **Keep entries short.** Five to ten lines. Decisions and their reasons, not the story of how you got there.
7. **Record what was tried and turned down** by the owner, in one line in the log's last part.

An entry, for a made-up game:

```
### 2026-03-04 Crab enemy turns round instead of mirroring (owner's call)

- The crab now takes 12 game steps to come about; it was mirrored in one frame. Position is still the game's.
- Files: `crab.gd`, `view.gd` (one line where crabs are made).
- Checked: replays stage-1 and crab-wall match their recorded hashes; stills at steps 0, 6 and 12 of a turn.
- Not checked: not seen in motion; the turn while falling was not captured.
- To know: `View.crab_turned(slot)` is new. If the model is regenerated, keep the part names `Body` and
  `ClawL`/`ClawR`. Not committed.
```

## The end-of-session summary

When the owner ends a session, or when you can tell context is running low, rewrite "Where things stand". It is
the short answer to "what is done, what is open, what next", for a reader who has only the brief. It holds:

- **State:** branch, last commit, whether the working tree is clean, what must be connected or installed for
  the game to run, and the run command.
- **Done so far:** a few lines, by what the player sees.
- **Waiting on the owner's reaction:** everything checked only in stills or not heard, so they know what to
  play and listen to first.
- **Known loose ends:** things still showing as the original, checks not rerun, anything flaky and what you
  suspect, with "cause not confirmed" where that is true.
- **Suggested next steps:** numbered, the first being what the owner should look at.
- **Handy scripts added this session:** each with one line on what it is for.

Do not wait for the owner to say the session is over. Context can go without warning; rewrite the summary
after any large piece of work.

## Done when

- A fresh agent given only `AGENTS.md` and `HANDOFF.md` can say what changed last, what is unverified, which
  files it must not touch, and what to do next, without reading any chat.
- Your row of the table names only files you are changing now.
- Your newest entry has all five parts, and its "checked" list contains nothing you did not actually run or
  look at in this session.

## Traps

- **"Checked" that was not.** One false "checked" makes every earlier entry untrustworthy. The separate "not
  checked" list is what let later sessions trust earlier ones; fill it honestly, including "tests last run by
  the other agent, not by me".
- **Quoting a number that has gone stale.** When the way hashes are computed changed, every hash in older
  notes stopped matching. When you change something that invalidates old entries, say so at the top of your
  newest entry; do not rewrite history.
- **Reading the log once per session.** The other agent's note about a renamed function arrives while you
  work. Read it at every prompt.
- **Editing the other agent's section** to answer it. Two agents then write the same lines. Reply in your own.
- **Touching the other agent's untracked files.** Folders the other agent has not committed are not yours to
  move, tidy or commit. Commit only your own files.
- **A big reorganization without a quiet window.** Before moving files both agents use, announce it in the
  log, have the owner agree a time when the other agent is idle, and keep the other agent's paths unchanged.
- **Leaving the summary until the end.** The session that most needs a summary is the one that ended without
  time to write it.
- **A log that only grows.** When it passes a few hundred lines, move entries older than the last summary to
  an archive file and say where. An unread log is no log.
