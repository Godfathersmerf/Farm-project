# Debug tools

A command console and a debug room for trying every system quickly.
They exist only in debug builds: running from the Godot editor (F5), or a debug export. Release exports don't have them.
Code: `scripts/debug_tools.gd`. Room map and stations: `scripts/areas.gd` (area `debug`, kinds `dbg_*`).

## Keys
| Key | Does |
|---|---|
| ` (backquote) or F1 | Open or close the console. The game pauses while it's open. |
| F9 | Go to the debug room, or back to where you were |
| F3 | Force a story beat now (already in the game) |
| K | Skill trees |

In the console: Enter runs a command, Up/Down go through history, Esc closes.

## The debug room
Walk up to a station and press E (or click it). Every button runs a console command, and the menu stays open so you can click again.

| Station | What it does |
|---|---|
| Clock lamp (top left) | Set the time, sleep to the next day, jump to a season, toggle rain |
| Perk well | Learn or forget every perk, +10 SP, open the skill trees |
| Skill fountain (top middle) | Set any skill's level (1, 5, 10, 20, +1), add XP or points, learn one tree |
| Supply crates | 10 of everything, gold, wood, ore and finds, fish, seeds |
| Friendship bench (left) | Change friendship for everyone or one villager |
| Story board (right) | Play any story beat now (* = its conditions are met today) |
| Rest flowers (bottom left) | Full energy, fill the can, god mode, save |
| Training dummy | The real dummy, for Combat XP |
| Monster barrel | Spawn any monster (including the Slime King) in the room, clear them, god mode |
| Travel sign (bottom right) | Go to the farm, town, forest, any mine floor, or back |
| Pond | Fill the watering can |

Entering the room doesn't count as discovering a new area (no Exploration XP).

## Commands
| Command | Does |
|---|---|
| `help [command]` | List commands, or one |
| `status` | Day, time, gold, energy, area, skill levels |
| `room` | Debug room, or back (same as F9) |
| `tp <area> [x y]` | Go to farm, town, forest, cave1-5, debug |
| `gold <n>` | Add gold (negative takes away) |
| `give <item\|all> [n]` | Give items (default 10). `items` lists ids: crops, `<crop>_seed`, goods, fish |
| `energy [n]` | Set energy (default full) |
| `water` | Fill the watering can |
| `god [on\|off]` | Energy stays full, so monsters can't knock you out |
| `xp <skill> <n>` | Add XP the normal way (levels and SP follow) |
| `level <skill\|all> <n>` | Set a level 1-20; gives the tree points those levels would have earned |
| `sp <n>` / `points <skill> <n>` | Add SP, or points for one tree |
| `perks [skill]` | List perk ids and ranks |
| `perk <id\|all> [skill]` | Learn at max rank, skipping cost and requirements |
| `unperk <id\|all>` | Forget perks (one-off effects from learning aren't undone) |
| `friend <villager\|all> <n>` | Add friendship. Villagers: juniper, mira, bram, wren |
| `fact <villager> <text>` | Add a memory fact the villager will bring up |
| `rumor <villager> <text>` | Start a rumor with a villager |
| `time <hh[:mm]>` | Set the clock, 6 to 25 (25 = 1 AM) |
| `day <n>` / `season <name>` | Jump to a day, or the first day of a season |
| `sleep` | End the day now |
| `rain [on\|off]` | Set the weather |
| `beats` / `beat <id>` | List story beats, or play one now |
| `flag <name> [on\|off]` | Set or clear a story flag; `flag` lists them |
| `spawn <monster> [n]` / `clear` | Spawn monsters where you are, or remove them |
| `save` | Save now |

Skill names can be shortened: `level comb 10`.

## Notes for whoever extends it
- Add a command: a `match` case in `DebugTools.run()` plus a row in `HELP` (and here).
- Add a station: a `dbg_*` kind in `Areas.KINDS` with `"use": "debug"` and a `"station"` id, place it in
  `Areas.OBJECTS["debug"]`, and handle the id in `DebugTools.use_station()`.
- Debug commands change state directly (Game, Skills, Story). They are not game rules, so the
  "game code owns facts" rule still holds: the AI never calls them.
- Hooks in shared files are three lines: `main._ready` creates it, `main._use_object` routes `"debug"`,
  `main._unhandled_input` returns while the console is open.

## The pacing simulator (headless)
`tests/sim.gd` fast-forwards whole days with an auto-player, using the real game functions so XP hooks and perks fire.
All five strategies over 28 days take about 3 seconds.

```
G=./Godot_v4.5.1-stable_linux.x86_64
$G --headless --path . -s tests/sim.gd -- 28 all 1 perks=on
$G --headless --path . -s tests/sim.gd -- days=14 strategy=talker seed=3 perks=off
```
- Strategies: `farmer`, `explorer`, `fighter`, `talker`, `mixed`, or `all`.
- `perks=on` learns the cheapest available perk whenever it has points.
- Prints one line per day (gold, energy, each skill's level and XP, points, what it did), then a summary:
  the day each skill reached 3 / 6 / 10, gold at day 14 and the end, whether the 1,500 g goal was met, hearts, events.
- Writes `/tmp/sim_<strategy>.csv` for charts.
- It backs up your real save and puts it back afterwards.
- Approximations (tune the constants at the top of the file): fights are rolled, not played; fishing catches use a fixed
  chance; time per action is estimated; villagers are always findable; story beats don't play.

Latest findings: [design/pacing-findings.md](design/pacing-findings.md).
