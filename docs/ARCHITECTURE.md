# Architecture

Godot 4.5, GDScript, GL Compatibility renderer, 960x672 window, pixel art at 3x.
There is **one scene** (`scenes/main.tscn`); `scripts/main.gd` builds every other node in code.
No TileMapLayers or hand-made scenes yet: maps are text grids, sprites are made at runtime.

## Autoloads (global singletons)

| Name | File | Owns |
|---|---|---|
| `Story` | `addons/story_director/story_director.gd` | story beats, flags, player tendencies, story log |
| `Game` | `scripts/game.gd` | every rule and all saved state: clock, energy, water, gold, inventory, field, shipping bin, villager friendship and memory, rumors, save/load |

`Story` loads first so `Game.new_game()` can reset it.

## Node tree at runtime

```
Main (main.gd)                     input, the "use" action, shop, Juniper talk, day summary, AI switch, area change
├─ World (world.gd)                draws current area from areas.gd; tile queries; A* path finding for tap-to-walk
│   ├─ ground (Sprite2D)           the area's ground, painted once per season with soft edges (+ grass patch shader)
│   └─ props (Sprite2D...)         buildings and props for the area
├─ Entities                        y-sorted
│   ├─ Player (walker.gd)
│   ├─ Juniper (walker.gd)
│   └─ Townsfolk (townsfolk.gd)    Mira, Bram, Wren walkers; schedules; one VillagerBrain each
├─ FishingMinigame (fishing_minigame.gd, CanvasLayer)  active while a line is cast
├─ Camera2D                        follows player, clamped to the area
├─ CanvasModulate                  night tint
├─ Weather (weather.gd)            rain particles
└─ HUD (hud.gd, CanvasLayer)       top bar, hotbar, toasts, dialog box with choices/typing, memory panel (M)
```

## Data and code by layer

- **Rules/state:** `game.gd` (autoload). Signals: `changed`, `toast(text)`, `day_ended(summary)`.
  UI and world listen; they never change rules themselves except through `Game` functions.
- **Feature rules:** `wood.gd` (class `Wood`), `fishing.gd` (class `Fishing`), seasons inside `game.gd`.
- **Content as data:** `areas.gd` (maps, objects, exits), `cast.gd` (villagers, schedules, gifts,
  town happenings), `juniper_lines.gd` / `folk_lines.gd` (scripted lines), `story/beats.json`
  (story events), `villagers/*.tres` (AI personalities, `VillagerProfile` resources).
- **Presentation:** `world.gd`, `walker.gd`, `hud.gd`, `weather.gd`, `touch_controls.gd`.
- **Glue/controller:** `main.gd`, `townsfolk.gd`.
- **Levels and skills:** `skills.gd` (class `Skills`: XP, levels, SP, perk registry, `bonus()`), one perk file per tree in
  `scripts/skills/`, `skills_screen.gd` (built by `hud.gd`). State in `Game.skills`. See SKILLS.md.
- **AI module (reusable addon):** `addons/villager_ai/`
  - `llm_backend.gd` base class; `mock_backend.gd`; `openai_compat_backend.gd` (Ollama / llama-server HTTP,
    JSON-schema replies); `builtin_backend.gd` (downloads and runs its own llama-server sidecar on 127.0.0.1).
  - `villager_brain.gd` builds the prompt from profile + memory + context and returns
    `{line, mood, remember, source}`; falls back to scripted lines on any failure.
  - `villager_memory.gd` (friendship 0-100, facts, notes; serialisable), `villager_profile.gd`.
- **Story module (reusable addon):** `addons/story_director/` talks to the game only through the
  `StoryWorld` interface; `scripts/farm_story_world.gd` is this game's adapter.

## AI wiring

`main._use_backend(b)` gives the same backend to Juniper's brain, every townsfolk brain and the
story director, so F2 switches all of them at once. Modes: off, built-in, Ollama, llama-server
(`AI_MODES` in `main.gd`; choice saved in `user://ai_settings.json`).

## Saving

`Game.save_game()` runs every morning (end of day), writing JSON to `user://farm_save.json`,
`SAVE_VERSION = 1`. Later additions (villagers, rumors, story) are read with `.get(..., default)`
so older saves still load. A save with a different version number is ignored (new game).

## Where a change goes

| Change | File |
|---|---|
| Crop prices, grow days, energy, day length, goal | `game.gd` constants |
| A new map area or prop | `areas.gd` (+ art in `art/`, drawing in `world.gd`) |
| A new villager | `cast.gd` FOLK entry, `villagers/<id>.tres`, walk sheet in `art/npcs/` |
| A new story event | `story/beats.json` |
| A new tool | `TOOLS_END` in `game.gd`, its use in `main.act()`, icon `art/ui/<id>.png` (found by id) |
| A new item to ship or gift | `GOODS` in `game.gd` (name, price, gift noun), gift lines in `cast.gd` / `juniper_lines.gd` |
| A new fish | `FISH` in `fishing.gd`, icon via `art/make_fish.py` |
| A new perk, or XP for an action | the tree file in `scripts/skills/` (see SKILLS.md) |
| What the AI may read | `main._ctx()`, `townsfolk._ctx()`, `farm_story_world.gd` |
