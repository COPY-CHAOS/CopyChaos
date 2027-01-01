# Playtest & release checklist

Two different passes. The first is cheap and do it often; the second is the real one.

## A. Studio MCP pass (bot playtests, owner's Windows machine)

The [roblox-gamesmith](https://github.com/ishsharm0/roblox-gamesmith) skill drives a live Studio through its built-in **MCP server** (Assistant panel → … → Manage MCP Servers → enable "Enable Studio as MCP server"), then plays scenarios with bots, screenshots the HUD on desktop and a simulated phone, and iterates. Useful loop:

1. `rokit install`, rebuild `CopyTheMove_V4_Studio.rbxl`, open in Studio, enable the MCP server.
2. Ask the agent: "hover/run a three-minute COPY CHAOS round with two bots; screenshot lobby, vote, GO!, collapse warning, OUT!, results; list any visual bugs."
3. Fix what it finds, rerun, keep before/after screenshots in `docs/playtest/`.

This pass was **not run in the Linux sandbox** that produced the current working tree (no Studio there). Nothing in the repo claims otherwise.

## B. Human private playtest (the actual gate)

1. `rojo build v4.project.json --output CopyTheMove_V4_Studio.rbxl`
2. Studio → **File > Publish to Roblox As** → new experience → keep **Private**.
3. Creator Hub → set max players **12**, enable phone and tablet.
4. Group/friends join from the **Roblox app** (Studio uses a separate save store):
   - Save/reload: earn coins, daily gift, buy + wear a trail, rejoin — everything persists.
   - Phone: one full round; RUN, Copy, Disconnect mid-motion; spectate after elimination.
   - Group: 5+ rounds of 4–8 players. Note who survives past 90 seconds, whether rounds reach the ring-collapse stage, and every misunderstanding.
5. Tune `v4/shared/MatchConfig.luau` from real numbers: `Floor.ShareStart/ShareEnd` (difficulty), `ShrinkFrom` (round length), `WarningStart/WarningEnd` (fairness). The current values come from scripted bots, not people — expect drift.
6. Only then flip the experience to public.

## C. Before flipping public

- [ ] `DEVELOPMENT.md` updated with real evidence (this file is not that evidence)
- [ ] `docs/AUDIO_UPLOAD.md` done — real sounds, no pitch-shifted placeholder
- [ ] `docs/BADGES.md` done — or the feature explicitly descoped
- [ ] Credits screen shows in lobby (`v4/client/Credits.client.luau`) — asset licenses verified
- [ ] `TOP WINS` lobby panel works on live (server-only OrderedDataStore; needs API access enabled)
- [ ] Thumbnail + icon replaced (see `docs/LAUNCH.md`)
- [ ] Group-only trail reward announced
- [ ] Creator Hub analytics bookmarked: D1/D7 retention, average session, funnel lobby → vote → round → requeue

## What the working tree shipped without (honest list)

- No Studio run of any new client module in this pass (Juice, Credits, Leaderboard, SoundBank wiring). Parse-checked with the real Luau 0.751 compiler and reviewed by hand only.
- `assets/audio/*.wav` are synthesized placeholders-grade originals: usable and CC0, but they have not been heard in-game yet.
- The three store images in `assets/store/` are concept art, not final creator-marketing assets.
