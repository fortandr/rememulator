# Standing rules

<!-- kit/tools/new_pack.sh puts this in a new pack as RULES.md. How to use it:
     kit/guides/10-working-with-the-owner.md. -->

Rules for working with the owner on this project. Every agent reads this file at the start of every session and
again after any loss of context. A rule the owner gives in chat is added here in the same turn, with the date
and their words. Only the owner removes or changes a rule; note the date when they do.

## Starter rules

These come with the kit. Each exists because of a mistake made without it. The owner may change any of them.

1. **Comps first.** No change to how anything looks goes into the game until the owner has picked it from
   stills or a clip shown beside the original.
2. **Samples first.** No sound goes into the game until the owner has picked a specific cut by ear. The agent
   cannot hear and says "not heard by me".
3. **Lettered options.** Choices are labeled A, B, C, with one line on what differs and which the agent would
   pick.
4. **The agent's own choices are marked** `[my call]` in documents and reports.
5. **Commit only when asked.** Reports say "not committed" until then.
6. **Say before opening anything on the owner's screen** (the game, a page, a folder, a player).
7. **Ask before anything outward-facing:** pushing, publishing, pull requests, uploads, messages. Wait for yes.
8. **Reports list "checked" and "not checked" separately.**
9. **Nothing about the game is stated as fact unless a file records it with evidence.** Otherwise "not checked".
10. **The ROM is never copied into the pack, committed, or downloaded.** Its path is in `rom-path.local`.
11. **Anything the owner may not share goes in `lookbook/private/`**, which Git ignores.

## The owner's rules

<!-- Newest first. One rule per entry. Keep the owner's own words; add the reason if they gave one. -->

| Date | Rule | Owner's words | Why |
|---|---|---|---|
| <date> | <the rule, as an instruction> | "<what they said>" | <their reason, or "not given"> |

## Where things go

<!-- Fill in once, so no session has to ask again. -->

- Files the owner supplies (recordings, images) arrive in: <folder>
- Comps and samples for approval are written to: <folder in the working folder>
- Approved sounds go in: <folder>, and are listed in: <file>
- Large working files go in: <the folder named in `work-path.local`>

Things the owner tried and turned down are listed at the end of `HANDOFF.md`, so no session offers them again.
