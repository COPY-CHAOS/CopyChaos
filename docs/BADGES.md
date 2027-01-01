# Badges

The game awards Roblox badges automatically after a round ends (server: `v4/server/Badges.luau`). Nothing is awarded until the owner creates the badges and pastes their ids into `v4/shared/BadgeConfig.luau` — every unset id no-ops silently, so nothing can break.

## Suggested badge set

| Key | Suggested name | Trigger | Copy |
| --- | --- | --- | --- |
| `FirstWin` | Copy or Die | Win any round | "Bet on the right leader. Win a round of COPY CHAOS." |
| `Survivor` | Still Standing | Survive any round you joined (not spectate) | "Outlast the falling arena in COPY CHAOS." |
| `Podium` | Medal Chaos | Finish 1st, 2nd or 3rd | "Podium finish in COPY CHAOS." |

## How to enable (owner's account)

1. In Creator Hub, open the COPY CHAOS experience, then **Configure > Badges > Create Badge**.
2. Create the three badges with the names/descriptions above. Upload an icon for each (the gold cup icon from `UI.art.Cup` works for all three with different color washes).
3. Copy each badge id (the number in its URL).
4. Paste them into `v4/shared/BadgeConfig.luau`:

   ```luau
   return table.freeze({
       FirstWin = 1234567890123456,
       Survivor = 2234567890123456,
       Podium = 3234567890123456,
   })
   ```

5. Rebuild and run one round in Studio. Awards are pcall'd and `UserHasBadgeAsync` is checked first, so replays never re-award and Studio sessions without API access behave as no-ops.

## Notes

- Awards use the server's placement information (`Scoring.results` rows), never client claims.
- `Podium` already excludes leavers. `FirstWin` fires for any round win, including shared-first.
- DevStats: watch Creator Hub > Analytics > Badges to see conversion; tune the set rather than the math.
