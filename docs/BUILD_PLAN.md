# Build plan: systems from the design docs

The organizer is the main thread; helper threads each build one system in their own git worktree and branch,
then the organizer merges them into the `systems` branch. Design is in `docs/design/` (start at its README).
Rules for every thread: `docs/FEATURE_WORKFLOW.md`, `docs/design/PHILOSOPHY.md`.

## Shared plumbing (already on `systems`)
- `scripts/hooks.gd`: each system is one script in `Hooks.SYSTEMS` with optional static functions
  `attach`, `input`, `use_object`, `overnight`, `on_event`, `new_state`, `debug_command`, `debug_help`.
  Use these instead of editing `main.gd` / `game.gd`.
- Saved state: `Hooks.state("<id>")` (stored in `Game.ext`, saved and loaded for you).
- Events: `Game.notify(name, data)`; core names in `Hooks.EVENTS`. Systems fire their own (list below).
- Objects: an `areas.gd` kind with `"system": "<id>"` routes its use to that system's `use_object`.
- Debug console: `debug_command` / `debug_help` add commands without touching `debug_tools.gd`.

## Contracts between systems
Names other threads rely on. Change one only by telling the organizer.

### Unlocks (quest rewards). Check with `Hooks.unlocked(id)`; set with `Hooks.unlock(id)` (fires `unlocked {id}`).
Stored in `Game.ext["quests"]["unlocks"]`, so systems work before quests.gd lands. Debug: `unlock <id>` (quests.gd adds it).
| Job | Unlock ids, in chapter order |
|---|---|
| Cook | `cook_minigame`, `fillet`, `buff_meals`, `catering`, `head_chef` |
| Delver | `ore_map`, `lantern`, `deep_stairs`, `map_selling`, `delver_done` |
| Smith | `forge`, `smelting`, `sprinklers`, `order_board`, `masterwork` |
| Politician | `rumor_view`, `social_web`, `brokering`, `town_board`, `mayor` |
Until a system's quest is wired, the system must work in debug with the unlock set.

### Items (add to `Game.GOODS` so they save, ship and gift)
| Owner | Ids |
|---|---|
| cooking | `dish_<recipe>` (one per recipe) |
| smithing | `copper_bar`, `iron_bar`, `sprinkler` |
| delving | `lantern_oil`, `floor_map` |

### Events systems fire (add to `Hooks.EVENTS` too)
| Owner | Events |
|---|---|
| cooking | `cooked {dish, quality}` (quality 0 normal, 1 silver, 2 gold), `ate {dish}`, `catered {event}` |
| smithing | `smelted {bar, n}`, `upgraded {tool, level}`, `crafted {item}`, `order_done {who}` |
| delving | `floor_cleared {floor}`, `map_made {floor}`, `lantern_lit {}` |
| bounties | `bounty_posted {id, by}`, `bounty_done {id}` |
| social | `rumor_started {id, tone}`, `approval_changed {value}`, `favor_brokered {a, b}`, `election {won, votes}` |
| quests | `chapter_done {line, n}`, `line_done {line}` |

## Workstreams
| # | System | Script | Branch | Status |
|---|---|---|---|---|
| 1 | Quest tracker, quest log (J), the 4 quest lines as data | `quests.gd` | `feat/quests` | in progress |
| 2 | Cooking: auto-cook (silver cap), recipes, buffs, minigame | `cooking.gd` | `feat/cooking` | in progress |
| 3 | Social: rumor tone, approval, social web, brokering, election | `social.gd` | `feat/social` | in progress |
| 4 | Bounties: town board, event bounties, named bounties | `bounties.gd` | `feat/bounties` | in progress |
| 5 | Smithing: forge, smelting, tool upgrades, sprinklers, orders | `smithing.gd` | `feat/smithing` | in progress |
| 6 | Delving: lantern and dark floors, floor clearing, maps | `delving.gd` | `feat/delving` | in progress |
| 7 | Balance: skill rows, capstones, Hearty Lunch, Light Cast, re-run sim | skill tree files | `feat/balance` | in progress |
| 8 | Wire quest chapters to the systems, end to end | `quests.gd` data | after 1-6 merge | waiting |
| 9 | Post-game hidden quests, town rebuild votes | new | after 8 | waiting |

## Merge order
balance, then quests, then each system as it lands. Every merge: all `tests/*_test.gd` suites pass, plus
`tests/integration_test.gd`, and a quick `tests/sim.gd -- 14 all 1` to see pacing didn't jump.
