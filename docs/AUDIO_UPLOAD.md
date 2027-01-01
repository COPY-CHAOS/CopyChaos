# Audio upload guide

The game's sound cues no longer depend on one pitch-shifted placeholder. The repo now ships **original CC0 chiptune audio** synthesized for this game in `assets/audio/`. Roblox experiences cannot play local files, so the WAVs must be uploaded to the Creator Hub once. Until the ids are pasted into `v4/shared/SoundBank.luau`, every cue falls back to the same engine-bundled sounds it used before — nothing breaks.

## Files to upload

| File | Purpose | Upload as |
| --- | --- | --- |
| `assets/audio/ui_click.wav` | Button presses, vote, queue pop | `COPY CHAOS UI click` |
| `assets/audio/coin.wav` | Coin reward tick / balance increase | `COPY CHAOS coin` |
| `assets/audio/gift.wav` | Daily gift claim, practice step, shop claim | `COPY CHAOS gift` |
| `assets/audio/copy_on.wav` | Copy link established | `COPY CHAOS copy on` |
| `assets/audio/copy_off.wav` | Copy disconnected | `COPY CHAOS copy off` |
| `assets/audio/jump.wav` | Mirrored jump | `COPY CHAOS jump` |
| `assets/audio/warn.wav` | Floor cell about to drop under you | `COPY CHAOS warning` |
| `assets/audio/collapse.wav` | Floor cell falling / collapse cue | `COPY CHAOS collapse` |
| `assets/audio/countdown.wav` | Prepare countdown ticks | `COPY CHAOS countdown` |
| `assets/audio/out.wav` | Elimination "OUT!" | `COPY CHAOS out` |
| `assets/audio/win.wav` | GO! sting and win fanfare | `COPY CHAOS win` |
| `assets/audio/lobby_theme.wav` | Looping lobby music (replaces the 16-note test loop) | `COPY CHAOS lobby theme` |

Regenerate or tweak them any time with `python3 assets/audio/synth.py` (no dependencies).

## Upload steps (owner's Roblox account required)

1. Open [Creator Hub > Development items > Audio](https://create.roblox.com/dashboard/creations) and upload each WAV. Confirm each upload passes moderation (keep uploads under one minute; all are).
2. Note each new asset id.
3. Open `v4/shared/SoundBank.luau` and set the matching `id = "rbxassetid://<id>"` per key:

   | SoundBank key | File |
   | --- | --- |
   | `UiClick` | ui_click.wav |
   | `Coin` | coin.wav |
   | `Gift` | gift.wav |
   | `CopyOn` | copy_on.wav |
   | `CopyOff` | copy_off.wav |
   | `Jump` | jump.wav |
   | `Warn` | warn.wav |
   | `Collapse` | collapse.wav |
   | `Countdown` | countdown.wav |
   | `Out` | out.wav |
   | `Win` | win.wav |
   | `LobbyTheme` | lobby_theme.wav |

4. In `v4/client/Feedback.client.luau` nothing else changes: `CopyOn`/`CopyOff`/etc. already route through `SoundBank.resolve`. `Jump` is reserved for a future jump-sound cue.
5. `lobby_theme.wav` switches the lobby from the chiptune fallback loop to real looping music automatically, volume-driven by the player's **Music** setting.
6. Rebuild (`rojo build v4.project.json --output CopyTheMove_V4_Studio.rbxl`), open in Studio, and listen in a Server & Clients session. Toggle the music/SFX sliders in Settings — cues must respect both.
7. These files are CC0 for this project; no attribution is required, but `Credits.client.luau` already credits them as original work.

## Not covered (deliberately)

- No music or SFX ship inside `CopyTheMove_V4_Studio.rbxl` until step 6 is done: Roblox cannot read local WAVs.
- Engine fallbacks are used until `SoundBank` ids are filled in, so the current build stays exactly as good as it was.
