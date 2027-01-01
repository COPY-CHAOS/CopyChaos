# COPY CHAOS agent instructions

## 2027-01-01 addendum (local working tree, uncommitted)

V4 scope is approved (see HANDOVER.md); the prototype-only "small and modular" limits below apply solely to the legacy `src/` prototype, not to `v4/`. Approved additions this pass: the seven in-round events (`docs/EVENTS.md`), `SoundBank`, `Juice`, lobby Credits and TOP WINS leaderboard, Badges, `scripts/check.*` and CI. Hard rules unchanged and still binding in `v4/`: server authority, validate every remote, Disconnect priority over cooldowns, no teleported followers, `--!strict`, explicit types, no merging to `main` without explicit owner direction and green Studio evidence, and report only checks that actually ran.

Working-tree state: nothing from 2027-01-01 is committed; `.reference/` upstream clones are excluded locally and must stay out of the game. Studio behavior of everything in this pass is unverified — say so if you touch it.

## Project goal and constraints

COPY CHAOS is a Roblox multiplayer party game. The current prototype is a floating arena for up to 12 players. Players select a nearby target, copy that player's movement direction from their own location, and can disconnect at any time.

Keep the prototype small and modular. Do not add scoring, hazards, cosmetics, monetization, persistent progression, or complicated round systems until the movement loop is verified and separately approved. The rope-like spacing idea in `PROJECT_CONTEXT.md` is undecided; leave it as a design question.

Jev/Typesafe is waived for this project. Do not require `TYPESAFE_API_KEY` or add an external dependency for it.

## Approved architecture

| Area | Responsibility |
| --- | --- |
| `src/arena/Arena.model.json` | Floating platform, edge markings, and 12 spawn pads mapped to `Workspace > Arena`. |
| `src/shared/CopyConfig.luau` | Central tuning for range, sample rates, stale timeout, walk/run speeds, cooldowns, and direction bounds. |
| `src/shared/CopyProtocol.luau` | Typed remote names and shared request/state/movement payload shapes. |
| `src/server/Bootstrap.server.luau` | Starts server services. |
| `src/server/ArenaService.luau` | Runtime arena/spawn setup when applicable. The authored model is already mapped into Workspace. |
| `src/server/CopyService.luau` | Validates requests and samples, owns copy graph, resolves chain source, directs follower Humanoids without teleporting, creates beams, applies stale/jump protections, and handles character/player cleanup. |
| `src/client/CopyController.client.luau` | Nearby target selection, local highlight, movement sampling, input suppression while copying, remote state handling, and immediate local Disconnect response. |
| `src/client/CopyHud.luau` | HUD presentation and user actions: Copy/Switch Target, Disconnect, selected/current target, and follower count. |

`default.project.json` maps source into `ReplicatedStorage`, `ServerScriptService`, `StarterPlayerScripts`, and `Workspace`. Keep scripts and docs in Git as the source of truth. Generated `build/` output is ignored and must be reproducible with Rojo.

## Gameplay and security rules

- The server owns link state. Validate every request and movement sample: live Player/character, target identity, range, self-link, cycles, finite numeric values, counter monotonicity, and rate limits.
- Use `UnreliableRemoteEvent` for replaceable movement samples and reliable `RemoteEvent`s for link actions and state.
- Copy world movement direction, walk/run mode, and jump edges using the follower's own Humanoid and position. Do not copy or teleport the target's position.
- Repeated/stale jump IDs must not cause duplicate or delayed jumps. Preserve the current event retransmission window, sequence-gap validation, grounded-at-first-observation behavior, and server cooldown unless a reviewed replacement is provided.
- Known follow-up hardening: the server currently accepts a forward jump counter even when no jump event is attached. A modified client could advance the counter and suppress later legitimate mirrored jumps. Consider bounding counter advancement in a focused reviewed change; the normal client only increments by one.
- Disconnect is central to play: restore local controls/UI immediately and reconcile with server state without allowing older acknowledgements to restore a stale link.
- Reject graph cycles. Preserve immediate-target visual links. Character death, reset, removal, disconnect, and target switching must clear or rebase movement and jump state safely.
- Never log or commit credentials, personal email addresses, tokens, Studio cookies, `.env` files, or local backup refs containing private metadata. Use the repository-configured GitHub noreply email.

## Luau conventions

- Start Luau files with `--!strict`.
- Give modules and remote payloads explicit types. Validate untrusted remote values before using them.
- Use descriptive lower camel case for locals/functions, PascalCase for module/type names and Roblox instances, and `UPPER_SNAKE_CASE` for file-local constants.
- Keep modules focused on the responsibilities above. Add dependencies only when a real need is established and document the reason.
- Prefer the existing Roblox services and APIs; preserve current movement and graph architecture rather than rewriting it during a focused bug fix.
- Make configuration changes in `CopyConfig`, not as scattered literals, when they are game-tuning values.

## Git workflow

- Stable branch is `main`; do feature work on a short `codex/...` branch and open a pull request for review.
- The arena/selection checkpoint was `c6e1286`. By the owner's explicit request, movement-copying was merged into local `main` at `1d035e5` before multiplayer tests. The merged behavior remains unverified; the owner deferred manual multiplayer tests until after two further implementation tasks.
- Before editing: `git status --short --branch`, `git log --oneline --decorate -5`, and `git fetch origin` when network is available.
- Commit only intended source/docs. Use `git diff --check` and review the actual diff before committing.
- Push only the named feature branch. Never push local backup branches, especially refs containing rewritten private-email history. Never force-push. Do not merge future feature work to `main` without explicit owner direction and the applicable review/testing gates. The `codex/movement-copying` merge was an explicit owner-directed exception; do not infer a general relaxation of review gates.
- Configure `user.email` locally using the account's GitHub noreply address; never disable GitHub email privacy.

## Subagents

- Use subagents when requested or when independent review materially helps. Give each a narrow task and make it read-only by default.
- Do not let multiple agents edit the same files or run concurrent Git operations. The primary agent owns edits, integration, commit, and push.
- For code changes, request an independent review of security, lifecycle, and failure cases. For handovers, request a separate documentation/completeness review.
- Incorporate findings by inspecting source and deterministic checks; do not treat an agent statement as proof of a runtime test.

## Testing and reporting

- For source changes, run `rojo build --output build/CopyChaos-prototype.rbxlx` and `git diff --check` when available.
- Studio runtime is required for Humanoid, replication, UI, and multiplayer behavior. Use at least two clients for direction/run/jump, independent follower position, Disconnect, and target switching. After those pass, use four clients to verify a chain and cycle rejection.
- Exercise airborne jump receipt, repeated/delayed/dropped samples, stale stop, switching/disconnecting in flight, death, reset, and player removal.
- State clearly which cases were actually run. A successful Rojo build does not prove runtime behavior. Never claim multiplayer verification without running it.
- Update `README.md`, `DEVELOPMENT.md`, and `PROJECT_CONTEXT.md` when implementation or verification status changes. Use `HANDOVER.md` for machine setup and assignment transfer.
