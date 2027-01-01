# In-round events

Seven server-driven events layered on top of the existing floor waves, ring collapse, corner tiles, moving platform and rotor. Shipped in the 2027-01-01 working-tree pass; **none of this has been run in Studio yet** (see Verification at the bottom). Everything lives in `v4/server/RoundEvents.luau`, is tuned from `v4/shared/MatchConfig.luau` → `Events`, and talks to the arena through three new methods (`WarnCellAt`, `CollapseOuterRing`, `RandomSolidPosition`) on the session object from `ArenaTemplateService` and `FloorHazard`.

| Event | Fires | What it does | Telegraph |
| --- | --- | --- | --- |
| **Copy Frenzy** | ~30% and ~62% of the round, 8 s | Copy Challenge/Chaos copy-seconds accrue at **2×** | `COPY FRENZY!` banner + sound, visible before it matters |
| **Lightning** | From 25% on, every ~7.5 s | 1–2 live players' cells are struck: the cell under them flashes orange and falls after 1.6 s (gone 2.5 s) | Same visual language as floor waves; escape rule unchanged |
| **Wind Gust** | From 15% on, every ~22–32 s | All players pushed horizontally for 2.6 s (18 u/s² world-space force); anti-cheat allowance relaxes by 22 u/s while a gust blows | `WIND GUST!` banner + Warn sound; you feel it instantly |
| **Lava Surge** | 55% of the round | The outermost remaining solid ring is permanently collapsed (2.4 s warning) | Banner + `COLLAPSE` sound; same red-neon warning as ring collapse |
| **Sudden Death** | 85% of the round | The next outer ring collapses for good with a 3.5 s warning | `SUDDEN DEATH!` banner |
| **Low Gravity** | ~35% and ~70%, 5 s | Everyone floats (45% gravity cancelled, weaker than Sky Islands) | `LOW GRAVITY!` banner |
| **Coin Ring** | From 20% on, every ~45 s | A golden spinning ring spawns on a random solid cell for 12 s; first 3 live players to touch it get **+15 coins, +5 XP** | `COIN RING!` banner; glows through cells |

Rules every event obeys:

- **No new damage paths.** Lightning/lava/sudden-death remove floor through the same `FloorHazard.warn` machinery, so the same "every warned cell keeps a safe neighbour" guarantee is NOT re-checked for targeted lightning cells (the target is warned directly, like corner tiles) — see Known gaps.
- **No eliminations inside the event code.** Players who fall go out through the normal `fallY` path with the normal reasons.
- **Eliminated players never get event forces.** All force attachment goes through `liveEntrants`, which skips anyone with an order.
- **Cleanup is bounded.** `RoundEvents.roundEnd` runs on `Match.finish()` and destroys every force, ring and banner attribute a round can create. Events never own threads; `step()` is driven by the match loop like `FloorHazard.step`.
- **Coins flow through `Coins.award("CoinRing", receipt, …)`** — one monotonic receipt counter per server, idempotent retries, same session-locked save path as round rewards.
- **Anti-cheat unchanged except one knob.** `plausible()` refills the travel allowance faster (`Events.WindTravelBonus`) only while the player's own `windUntil` is in the future.

## Tuning

All values in `MatchConfig.Events`. Lightning pacing (`LightningInterval`, `LightningTargets`) is the main difficulty lever; `LightningLead` must stay ≥ `Floor.MinimumWarning` (1.2 s) to remain fair. `WindAccel` above ~25 will start to outrun the anti-cheat bonus — raise `WindTravelBonus` alongside it.

## Known gaps / honest status

- **Not run in Studio.** Implemented "build anyway" per the owner: parse-checked with Luau 0.751, unit-rules pass 13/13, no more. No one has seen a gust, a surge, a ring or lightning in-game yet.
- **Lightning targeted cells are not guaranteed a safe neighbour** (unlike wave-dropped cells). A strike can land under someone with no adjacent escape if their cell and its neighbours are both gone/warning. Mitigate by watching `tests/studio` on Windows; if it feels unfair, raise `LightningLead` or check `FloorPlan.choose`-style escape validation before warning a targeted cell.
- **Forces on client-simulated characters** (wind, low gravity) apply from the server via `VectorForce`; this mirrors `MatchService.lift()` (Sky Islands), which shipped working, but wind magnitude/direction vs `Humanoid` friction is untested and may need tuning.
- **Coin ring uses `part.Touched`** — fast players could clip through at extreme speeds; the ring is 4.2 studs wide so this is unlikely to matter.
- **Sudden Death/Lava Surge** announce only when a ring actually collapsed; if the arena is already down to the core, the event banner does not fire (correct, but invisible to players — intentional).
- Feedback/HUD: banners render in `Juice.client.luau` (Event/EventId/EventSound attributes on `MatchAction`). `EventUntil` is informational; the client banner self-hides after ~2.4 s.

## What to check in the first Studio run

Fastest: `lune run tests/studio/run events` (single client, 40 s round, every event firing early). As of 2027-01-01 it has **never been run**; expect assertion churn on the first pass. Checks it makes: round starts, at least three distinct event banners reach clients, both permanent-collapse events actually collapsed outer rings for good, the round ends on the time limit, results arrive, and — via the harness — no server errors or warnings. Then the manual pass:

1. Two clients, Server & Clients, one full round: event banners appear for both clients, sounds respect SFX volume.
2. Wind pushes both players equally; copied followers keep up; no speed-snap-back glitches.
3. Lightning: stand on a cell, watch it warn, move off; verify it drops and returns.
4. Low gravity arc feels fair; landing cancels it.
5. Coin ring: spawn, touch, +15 coins; three claims max; ring disappears.
6. Lava Surge/Sudden Death: ring reddens, drops for good; round keeps playing on the core.
7. Copy Frenzy during a Copy Challenge round: copy points accrue double, cap still respected.
