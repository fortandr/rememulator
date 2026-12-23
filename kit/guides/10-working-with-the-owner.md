# Working with the owner

The owner directs the project and judges the result by looking, listening and playing. You do the technical work, with as
much say in it from the owner as they want. Read this before you first show the owner anything, and again whenever a session has run long enough
that you are unsure what the standing rules are. The rules themselves live in the project's `RULES.md` (start
from `kit/guides/templates/rules.md`).

## How an owner actually gives direction

The owner's prompts in the project this kit came from were reviewed. They are one person's way of working, not a rule for
everyone: learn how your owner works from what they write, and match it.

- **Short.** Most were under fifteen words: a direction for the look ("more background detail"), a reaction to
  what they saw or heard, a bug found by playing, "run the game", "commit".
- **Mostly about the result.** That owner left memory, the emulator and the build to the agent. Yours may not: another may
  read the code, name an address, question a method or ask for a certain fix.
- **Intent, often with a reason.** The reason came from the story, or from what the old hardware could not
  show: this debris should fall, because only the player's machine can turn gravity over; this enemy should
  turn around what it circles, because the console could only draw it upright.
- **A letter, when offered letters.** "C and C." "D, with the muted one lifted."

What follows from that:

- Take a short prompt as intent, not as a specification. (A detailed one is a specification: follow it.) Work out what in the picture it refers to, do that,
  and say in one line what you took it to mean, so a wrong reading costs one exchange.
- When a reason is given, write it down (the look book's `README.md` for the look, the brief for a rule). A reason
  settles the next ten cases without asking.
- When you need a decision, do not ask an open question about taste. Make two to four versions and ask which.
- **Meet the owner at their level.** Do not assume they are not technical, or that they are. When feedback is technical, treat
  it as such: answer in the same terms, show the evidence (the address, the capture, the code), and check a claim about the
  game as you would your own, then say plainly what you found, whether it agrees or not.
- Find out for yourself what you can find out. Bring a technical choice to an owner who has shown they want a say in those;
  otherwise decide, mark it as your call, and move on. Either way, write it down where they can overrule it.

## Rules

1. **Comps before anything goes in.** A change to how something looks is shown first, as stills or a clip, and
   goes into the game only after the owner picks. Put the options side by side with the original sprite and the
   look-book reference: `python3 kit/tools/approval_page.py stills <out.html> A=<png> B=<png> ...` builds one page. The
   rule came from a color change that was about to go straight in.
2. **Samples before any sound is wired in.** Cut several versions, label them, and build
   `python3 kit/tools/approval_page.py audio <out.html> A=<wav> B=<wav> ...`. Wire in only the cut the owner names.
   The rule came from two sounds being wired in unheard; the owner's words were "give me samples before wiring
   them in - I want to approve first". (In that project, plain sound files attached to a chat message did not
   play; a page with a player for each did.)
3. **You cannot hear.** You can measure length, loudness, peaks, silence and where a loop joins. You cannot
   tell whether a sound is right, harsh, or fits. Say what you measured, never describe how a sound sounds,
   and write "not heard by me" in the report. The owner's ear is the only test; see `09-music-and-sound.md`.
4. **Lettered options.** Label every choice A, B, C. Say in one line what differs between them, and which you
   would pick and why. Keep the letters stable until the choice is made; if you add a version, it gets the next
   letter. Record the pick and the date where the asset's notes are.
5. **Mark your own calls.** Anything you chose that the owner did not decide carries `[my call]` in the design,
   the brief and your report. Anything you inferred about the look is headed as your reading. This lets the
   owner find and overrule your choices, and stops a later session treating them as the owner's.
6. **Standing rules go in a file, in the same turn.** When the owner says something that applies from now on
   ("commit only when I ask", "no camera shake from enemies"), add it to `RULES.md` with the date and their
   words before doing anything else. Long sessions lose their beginning; in the project this kit came from that
   happened about thirteen times, and a rule that was only in chat was gone. Read `RULES.md` at the start of
   every session and after any loss of context.
7. **Tell the owner before anything appears on their screen or leaves the machine.** Say so first when you are
   about to open a game window, a browser page, a folder or a player, since it takes over their screen and may
   make sound. Ask first, and wait for a yes, before anything outward-facing: pushing to a remote, publishing,
   opening a pull request, uploading a file to any service, sending a message. Approval of a design is not
   permission to commit or publish it.
8. **Commit only when asked,** unless `RULES.md` says otherwise. Say "not committed" in the report.
9. **Report "checked" and "not checked" separately**, every time. "Checked: three replays match, stills at
   rest and at the peak of the motion. Not checked: not seen in motion; not heard." An owner who judges by
   playing needs to know what to look at; a list of only successes hides it.
10. **Do not state what you have not verified.** If asked something about the game that the memory map does
    not record with evidence, say "not checked" and offer to check. In the project this kit came from the
    agent was confidently wrong twice (which item appears first; what a numbered sound was).

## Showing work

- **Stills lie about motion.** If the change is a movement, show a clip, or say "checked in stills, not seen in
  motion" and ask the owner to play that spot. Tell them where: the stage, and a recording that reaches it.
- **Show it at the size it will be played.** A close-up flatters detail that vanishes at game size. Give both.
- **One thing per question.** If two things changed, show them as two choices, or the answer ("B") is unclear.
- **Bugs found by playing are replays.** Live play is recorded (see `kit/README.md`); when the owner reports
  something odd, take the recording named when the game closed and replay it with `--script`. Do not ask them
  to describe the steps.
- **When the owner turns something down, take it out completely** and note in the hand-off log that it was
  tried and refused, so the next session does not offer it again.
- **Keep replies short.** What changed, in terms of what they will see or hear; what to look at; checked; not
  checked; anything you need from them. No account of how you got there unless asked.

## Done when

For any change to look or sound, all of these are true:

- the owner picked it from a comp or a sample, and the pick is recorded with its date;
- nothing else changed that they did not see or hear first;
- the report listed what was checked and what was not, and said whether it was committed;
- any rule or reason the owner gave along the way is in `RULES.md`, the brief or the look book's `README.md`.

## Traps

- **"It is obviously better, I will just put it in."** That is how both approval rules came to exist.
- **Describing a sound.** "A punchy, satisfying thud" from an agent is invention. Give the length in
  milliseconds, the peak level, and "not heard by me".
- **Asking the owner to choose between things described in words.** They judge by eye and ear. Make them.
- **Re-asking a settled question after losing context.** Read `RULES.md`, the look book's `README.md` and the
  hand-off log before asking anything.
- **Overdoing a direction.** In the project this kit came from, a larger version of one boss's idle motion
  was built and turned down as too much. Offer a small, a medium and a large version by letter.
- **Treating silence as approval of a call.** A `[my call]` the owner did not object to is still your call.
  Keep the mark, or write "stated to the owner without objection".
- **Opening a window mid-task without warning.** The owner may be using the machine. Say first.
- **A full check run while something else is running.** Real-time speed and sound-gap measurements fail under
  load. If the owner offers to make sure nothing else is running, take the offer.
