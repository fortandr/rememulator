# Music and sound

Read this before you replace a song or a sound effect, or promise the owner anything about sound. It covers
finding what the game asks its sound driver for, the hidden effects-only copy of the game the kit runs,
replacing a song or one effect, samples for the owner, loudness, loops, making new sounds (Suno) and the inventory.
You cannot hear: the owner judges every sound, and you measure. Examples marked "made up" use an invented game.

## 1. Find the request numbers

A NES game plays a sound by writing a number where its sound driver looks each frame. You need four facts.

1. **The song request.** Record a script that crosses changes of music (title to stage, stage to boss, death)
   and capture it. A request is set and then reset by the driver within a few frames (often to `$00` or `$FF`),
   and `changes-at` lists only addresses that change on exactly the rows given, so do not give it all the
   changes at once. For each change of music at row F, list everything that changed on that one row:
   `python3 kit/tools/find_address.py changes-at <capture> F --from F --to F+1`, and the rows just before and after if
   you are unsure of F. Keep the addresses common to every change (a few lines of Python over the outputs), then
   read their values on those rows with `kit/tools/mem.py`: the request holds a different number at each change.
2. **The effect requests.** The same, on rows where one event repeats (each trigger pull, each landing). A
   game may have two request addresses, one checked first. A request the driver cannot take yet may stay up
   for several frames, and one event may ask twice. Count requests against events before you trust a number.
3. **Which channels an effect has taken.** Drivers keep a state block for each of pulse 1, pulse 2, triangle and
   noise, evenly spaced, with a flag set while an effect owns the channel. Look for four bytes at one spacing
   whose flag is set only on the frames after an effect request.
4. **Where each effect's data is read from.** The driver keeps a pointer per channel into the effect's data. Log
   it through several plays of one effect: its lowest and highest values are the effect's range on that channel.

Confirm each by a throwaway write (`--set ADDR=VALUE@FRAME`) in a scripted run with `--realtime --record
/full/path/out.wav` (without `--realtime` no game sound is made), or by tracing the driver's code, for which the
kit has no tool (`03-finding-the-games-facts.md`, step 4). Put each address in the memory map with its evidence,
and name an effect by the event you counted it against: the first project took a landing tick for "the jump
sound".

## 2. Why the music cannot simply be muted, and the effects-only copy

Music and effects share the same four channels, and an effect borrows a channel from the music while it lasts.
Switch the channels off and the effects go too; leave them on and the old song plays under the new one.

So the player runs a second, hidden copy of the game (`kit/core/src/effects.rs`) on the same inputs, always in
the same state. Each frame, while a replaced song is playing, every channel playing music is switched off in the
copy's output and a channel an effect has taken is left on. Only what is heard changes; no memory is written in
either copy. The runner crossfades from the real game's sound to the copy's as the replacement song comes in
(`_mixed_audio` in `kit/godot/runner.gd`).

The pack says where to look in the `sound` section of `pack.json`; without it nothing is dropped. A made-up
example, for a game with its song request at `$00F0` and channel blocks from `$0300`, 16 bytes apart:

```
"sound": {"song_request": "0x00F0", "replaced_songs": [33, 40],
          "effect_channels": {"address": "0x0300", "step": 16, "mask": "0x80"}}
```

- `song_request`: the address of fact 1. 0 or 255 there means no request; the copy remembers the last one.
- `replaced_songs`: every song number that has a replacement. Music is dropped only while one of these plays.
- `effect_channels`: fact 3. Channel 0 to 3 (pulse 1, pulse 2, triangle, noise) has been taken by an effect
  while the byte at `address + channel * step` has a bit of `mask` set.
  Some drivers have no flag, only the number of the sound playing on each channel. Then give a list instead, for
  pulse 1, pulse 2, triangle, noise and (optional) sampled sound: `[{"address": "0x00D1", "music": []}, ...]`. An
  effect has the channel while the byte is neither 0 nor one of the `music` numbers (the song and its drums).
- `silence`: channels to leave out because one of the game's own effects has a replacement (section 4).

`03-finding-the-games-facts.md`, section 6, has all four fields in one example.
The sampled-sound channel is off whenever a replaced song plays, unless a fifth entry in that list says which
samples are the music's; without it, effects a game plays there (punches, voices) are lost.
A scripted run ends by printing `effects in step true`; `false` means the copy has drifted, so fix that first.

## 3. Replace a song

1. Convert the track to WAV (`ffmpeg -i in.mp3 -ar 48000 packs/<name>/audio/stage.wav`) and add it to `"music"` in `assets.json` at
   the top of the pack (`res://assets.json`; make it if it is not there: a whole one is in section 4) under the song number: `"33": {"name": "...", "file": "res://audio/stage.wav",
   "loop_begin": 0, "volume_db": -1.0}`. `loop_begin` (in samples) and `volume_db` are required; `loop_begin` is
   where the loop starts; it ends at the end of the file. `"loop": false` plays once.
2. Add the number to `replaced_songs` in `pack.json`. Write a test that fails when the two lists differ: in the
   first project a second song played over its replacement because the list held only the first.
3. The snapshot must carry the request as `music`, or override `_song_request` in the main script. **Every frame `music`
   is not 0 starts the song again,** so give a request on its first frame only, and 0 when the address holds 0 or
   255. In `facts.gd` (made-up address), with `var last_song = 0` above `snapshot`:

   ```gdscript
   var asked = w[0x00F0] if w[0x00F0] != 0xFF else 0
   d["music"] = asked if asked != last_song else 0
   last_song = asked
   ```
   Effects need none of this: a request held for several frames is taken as one. Override
   `_music_silent` for places the game stops its music without asking (a title screen), and `_paused`.
4. For a loop, find two places a whole number of bars apart that sound the same, align them by waveform to a few
   milliseconds, cut the file at the second, and crossfade about a beat into the seam (no kit tool yet). Report
   the waveform match at the seam; the owner listens for a click.

## 4. Replace one effect

1. The snapshot must carry the effect request as `sound` (0 for none), or override `_sound_requests(state)` to
   return the numbers. Add the sound to `"effects"` in `assets.json` under the effect number: `"21": {"name":
   "...", "file": "res://audio/shot.wav", "volume_db": -3.0}` (`volume_db` is required). `kit/godot/effects.gd`
   starts it when asked. A name in place of a number is a sound the original never had: call
   `effects.start("name")`.
2. Give the effect a rule in `"silence"`, with a bit of its own: `{"bit": 1, "request": ["0x00F2", 21],
   "channels": [[1, "0x0308", "0xB240", "0xB29C"]]}` (made up). `request` is the request address and the
   effect's number; each of `channels` is a channel (0 to 3), the address of its data pointer, and the effect's
   range on it from fact 4, the end not included. The request covers the first frame and the pointer the rest.
3. Override `_quiet()` in the main script to return the bits of the effects that have a file, and 0 while the
   original view is showing, because replacements play only in the new view:
   `func _quiet(): return SHOT_BIT if want_3d and effects.has(21) else 0`.
4. Override `_sound_requests` if the game has more than one request address. Set `effects.again` to the number
   of frames within which a repeated request is one event.
   A whole `assets.json`, with one song, one effect and one sound of your own (made-up numbers):

   ```
   {"music":   {"33": {"name": "Stage 1", "file": "res://audio/stage.wav", "loop_begin": 0, "volume_db": -1.0}},
    "effects": {"21": {"name": "Shot", "file": "res://audio/shot.wav", "volume_db": -3.0},
                "landing": {"name": "Landing", "file": "res://audio/landing.wav", "volume_db": -6.0}}}
   ```
5. Run a replay with the environment variable `KIT_SOUND_LOG` set and count the starts it prints against events.

## 5. Samples first, then the owner's pick

Nothing goes into `assets.json` until the owner names a cut: the first project wired two sounds in unheard and
had to take them out. Keep source files outside the repository. Read the look book's `sound/` entries first.

1. Cut three or four versions that differ in one stated way (start, length, fade). Work from the loudness curve:
   start at the first window above the noise floor so the sound does not lag the event, end where the level has
   fallen away, and fade the last part to zero. Keep frequent sounds short.
2. Build the page: `python3 kit/tools/approval_page.py audio <out.html> A=<a.wav> B=<b.wav> C=<c.wav>`, in the
   working folder. Send the page, not the files: attached WAVs did not play in the owner's app.
3. Say in one line what each letter is, and wait. Wire in the cut they name.

## 6. Loudness

- Record a replay before and after with `--realtime --record /full/path/out.wav` and compare level second by
  second. The kit has no tool for this yet; a short numpy script does it. Two real-time recordings never match
  sample for sample.
- To show a replacement song is what is heard, correlate each second of the recording against the track. Where
  it matches, the song is playing; where the level is high and nothing matches, the original is leaking.
- Start a new effect near the level the original had in the recording, then let the owner adjust. In the first
  project a shot at -9 dB could not be heard over the music and went to -2; explosions went up 6 to 8 dB.
- A held fire button can ask ten times a second. `effects.gd` pushes earlier tails of the same effect down 8 dB
  each and keeps six. Run a held-fire replay and count that no start was dropped.
- The runner limits the mix at -1 dB. Check each file's peak anyway: no level setting repairs a clipped file.

## 7. Making new music and sound: the Suno MCP

**Recommended: Suno, through its official MCP server,** which lets you make songs and sounds from inside the session,
on the owner's own Suno account. The first project made its stage music on Suno, and later its effect takes through this server. It is
optional: recordings, a sample library or any other generator work just as well with everything above. Suno's own steps
are at <https://help.suno.com/en/articles/14551425>.

**Connect it** (once; the owner needs a Suno account, and no API key):

- Claude Code: the owner runs `claude mcp add --transport http suno https://api.suno.com/mcp`, then `/mcp` in a session,
  and signs in on the page that opens. Add `--scope user` before `suno` to have it in every project.
- The Claude app: Customize, Connectors, +, Add custom connector; name it Suno, give it the same address, Connect.
- Another agent: add the same address as a remote (HTTP) MCP server, if it takes them. Suno does not list Codex by name.

Signing in and approving are the owner's to do. Start a new session if the Suno tools do not appear.

**Use it:**

1. Agree first what to make. Each request spends the owner's credits: say how many takes you mean to ask for, and ask
   what is left before a large batch.
2. Write the prompt as below. Ask for instrumentals by name. For stage music, say it must run steadily with no fade-out, so it
   can be looped (section 3, step 4). Suno makes songs first: short effects do come out, but usually with silence or extra
   sound round them, so expect to cut them (section 5).
3. Title every take so it can be traced: `<Game> <event> v1`. Keep the picks together in one Suno workspace.
4. The owner listens in Suno, where playing is free of limits, and picks. **Download only the picks:** downloads are counted
   by plan (when this was written, 7 in all on the free plan, 20 a month on Pro, 60 on Premier).
5. Ask for WAV where it is offered; otherwise convert. Then carry on at section 3 for a song, section 4 for an effect.

**Rights, before sharing.** By Suno's help pages when this was written (December 2026), songs made on the free plan are for
non-commercial use only, subscribing later does not normally cover them, and songs downloaded on a paid plan carry
commercial rights. The pages read say nothing about putting a song in a game or a pack. Record for each sound the date,
the plan and the prompt, have the owner read Suno's current terms, and follow `12-rights.md`.

**Prompts, for Suno or any generator**

First measure how long the original is loud and how long until the next sound,
so the new one fits. Then say, in order: what the thing is and how big; what happens, in time order; what it is
made of; what it is not; the length; "no music, no voice". Made up: "A small courier drone's cargo clamp letting
go: a sharp metal latch click, a short hiss of air, a falling whirr that stops dead. Dry and mechanical, about
0.5 seconds, no music, no voice." If the generator will not export a file (no downloads left, say), wait; do not extract its stream.

## 8. The inventory

Keep `docs/sound-inventory.md` with three tables, and update it with every change. Add request numbers seen but
not understood. A sound's source decides whether it may be published (`12-rights.md`).

- **In the game:** sound, game event and number, file, length, level, the approved cut, and where it came from
  (the owner's recording, a generator and the prompt used, a library and its license).
- **Waiting on the owner:** samples sent and not picked; prompts written and not generated.
- **Missing:** events that keep the original sound or have none, the request number if traced, a target length.

## 9. What you can and cannot check

- **Can:** length; peak and level over time; leading silence and gaps; clipping; that a file loads; one start
  per event; that a recording contains the replacement song; that a silenced effect no longer raises the level.
- **Cannot:** whether it sounds right, whether a loop seam is audible, whether an old sound is still faintly
  there, whether the balance feels right. Write "not checked: by ear" and ask the owner to listen.

## Done when

- Every replay keeps its hash and ends with `effects in step true`; a real-time run prints 0 sound gaps.
- The sound log shows one start per event for each replaced effect, including a held-fire replay.
- A recording matches the replacement song throughout, with no rise in level from a silenced effect.
- The owner picked each cut from a page and has heard it in play. The inventory is current.

## Traps

- **Re-enabling a channel every frame let the original music through.** The code that silences an effect in the
  real game switched the channel back on every frame the effect was not playing. The effects-only copy runs
  the same code, so channels it had just muted came back on and the old tune played over the new one. The
  kit now touches channels only while a silencing bit is set; keep it so, and re-check with a recording.
- **A one-shot tune never played**: the game asks for it on a screen where the game's own "music is silent
  here" rule was true. Check the mode on the frame of every song request.
- **Looping effects** (a hum, a rotor) have no player in the kit yet. Say so before promising one.
