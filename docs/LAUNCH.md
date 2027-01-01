# Launch plan — COPY CHAOS

Scope: from the current private beta to a public alpha that a small team can actually operate. Companion docs: [PLAYTEST.md](PLAYTEST.md), [AUDIO_UPLOAD.md](AUDIO_UPLOAD.md), [BADGES.md](BADGES.md), [CI.md](CI.md).

## Phase 1 — Private playtest (week 1)
- Publish private (see PLAYTEST.md). 6–10 testers, 2 sessions.
- Metrics to watch in Creator Hub (Analytics): join → vote conversion, rounds started per session, average round survival time, quit points, requeue rate.
- Tuning targets from the bots: median human survival 60–120 s, 30–50 % of rounds reaching ring collapse, < 15 % "rage quit right after OUT!" (watch chat/rejoin).

## Phase 2 — Store page that converts (week 1–2)
Concepts live in `assets/store/` (icon, thumbnail, key art). Roblox facts to respect:

- **Icon**: 512×512, readable at 64 px, one clear silhouette (the split arena disc + magnet/copy arrow works). Avoid small text.
- **Thumbnail**: 16:9 (768×432 minimum, upload 1920×1080), action shot beats UI mockups. Text ≤ 4 words. Show a falling orange tile and a glowing copy-beam — the game's one sentence: "Copy friends or fall."
- **Title**: `COPY CHAOS` (required keyword "copy"). Description keywords: copy, chaos, survival, party, fall, betray.
- **Genre**: party/survival; max players 12; devices: phones (essential — most players arrive there).
- Run the Creator Hub thumbnail A/B test with two variants; keep the winner after 500–1000 impressions.

## Phase 3 — Soft public alpha (week 2–3)
- Flip public. Post in the group (create one: "COPY CHAOS Community"), pin a rules + feedback post, weekly devlog cadence.
- Group-locked trail as the join reward (uses the existing trail system).
- Ship badges (docs/BADGES.md) — cheap retention, visible progression.
- Watch Day-1 retention; if < 25 %, iterate on round length and early-game difficulty before adding content.

## Phase 4 — Retention loop (week 3–6)
- One new reason to return per week: new trail, limited event weekend, leaderboard season reset, badge drop.
- Store copy iterated on CTR every 2 weeks; keep icon/thumbnail fresher than monthly.
- Analytics dashboard: Players → Retention → D1/D7, Average session length, Funnel (lobby → vote → GO → OUT → requeue).

## Monetization (fair only — never pay-to-win)
- Cosmetic gamepasses: trail pack, name-gradient, victory emote. Deluxe bundle at a round price.
- Developer products: coin packs (small/medium/large), 2× coin boost for 3 rounds (time-boxed, not P2W — affects earnings, never survival).
- Never sell: speed, extra lives, safer floors, badge grants.
- Pricing anchored to Roblox norms (trails 75–150 R$; boosts 25–50 R$). Revisit monthly.

## Ops
- CI green on every PR (docs/CI.md) + one Studio pass on Windows per milestone; update `DEVELOPMENT.md` each time with real evidence only.
- Datastores: `_Studio` and production stores stay separate (existing behavior — do not touch).
- Moderation: keep the Robust ban list flow in Roblox (standard), plus group rules; enable voice? No — keep text chat.
- Incidents: if a shop or reward bug appears, disable via the existing `Coins.award` retry guard; announce in group; fix forward, never silently.

## What "done" means for launch
Two consecutive weekends with: no crash reports, D1 ≥ 25 %, median session ≥ 8 minutes, and group feedback dominated by "one more round". Then — and only then — consider marketing spend.
