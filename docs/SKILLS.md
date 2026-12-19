# Levels and skill trees: framework spec

Owner of the framework: the "levels and skill trees" thread (it also merges the four trees).
Each tree (farming, combat, speech, exploration) is built by its own thread against this spec.

## The idea

- **Player level** (Kingdom Hearts style). All XP from every skill also counts toward the player level.
  Each new level gives **1 SP**, spendable in any tree.
- **Skills level by use** (Oblivion style). `Skills.add_xp("farming", 2)` when you till, etc.
  Each skill level gives **1 point for that tree only**. Skills go from 1 to 20.
- **Perks** cost points (that tree's points are used first, then SP), can need a minimum skill level and
  other perks, and can have several ranks. Effects are data (`effects`), summed with `Skills.bonus(stat)`.
- Curves (in `skills.gd`, tune later): skill level L -> L+1 needs `20 * L` XP; player level L -> L+1 needs `60 + 40 * L`.
  Budget for XP: an ordinary action gives 1-5 XP, a big moment 10-25. Aim for about 100 XP a day in a skill you use a lot.

## Files

| File | Owner | What |
|---|---|---|
| `scripts/skills.gd` (`class_name Skills`, static) | framework | XP, levels, points, perk registry, `bonus()`, save state |
| `scripts/skills_screen.gd` (`SkillsScreen`) | framework | the skills screen (K key, or the "Lv" button in the top bar) |
| `scripts/skills/farming.gd` (`FarmingSkill`) | farming thread | `HINT`, `PERKS`, optional `on_learn`, this tree's helpers |
| `scripts/skills/combat.gd` (`CombatSkill`) | combat thread | same |
| `scripts/skills/speech.gd` (`SpeechSkill`) | speech thread | same |
| `scripts/skills/exploration.gd` (`ExplorationSkill`) | exploration thread | same |

All four trees are merged (2026-12-18 ~23:55 UTC). Each tree thread owns its file; you may add more files of your own
(e.g. `scripts/combat.gd` for a training dummy); keep the file name above for the perk data.

## API (all static, call from anywhere)

```gdscript
Skills.add_xp(skill: String, amount: int, reason := "") -> Dictionary   # {"level": gained, "skill": gained}
Skills.rank(perk_id) -> int          # 0 = not taken
Skills.has(perk_id) -> bool
Skills.bonus(stat: String) -> float  # sum of effects[stat] * rank over every taken perk, any tree; 0.0 if none
Skills.skill_level(skill) -> int     # 1..20
Skills.data(skill) -> Dictionary     # free saved storage for your tree (JSON-friendly; ints come back as floats)
Skills.learn(perk_id) -> bool        # the screen calls this; tests can too
Skills.perk(perk_id) -> Dictionary   # the entry with defaults filled in
```

Skill ids: `"farming"`, `"combat"`, `"speech"`, `"exploration"` (all reserved).
`Skills` is a `class_name`, not an autoload, so `-s` test scripts reach it with `load("res://scripts/skills.gd")`.

## Perk data format

In your tree file:

```gdscript
class_name FarmingSkill
extends RefCounted

const HINT := "Rises when you till, water, plant and harvest."   # shown on the screen

const PERKS := {
	"farm_green_thumb": {
		"name": "Green Thumb",
		"desc": "Tilling costs 1 less energy.",   # short; say the number. For ranks, say per rank.
		"row": 0, "col": 1,                       # grid: col 0-2 across, row 0-3 down (12 cells max)
		"ranks": 1,                               # default 1
		"cost": 1,                                # points per rank, default 1
		"requires": [],                           # perk ids; all needed...
		"requires_any": false,                    # ...or any one, if true
		"min_level": 1,                           # skill level needed, default 1
		"effects": {"till_energy": -1},           # stat -> value per rank (numbers only)
	},
}

## Optional: called right after a rank is taken (rank = new rank). For one-off effects.
static func on_learn(id: String, rank: int) -> void:
	pass
```

Rules:
- **Prefix perk ids with your tree** (`farm_`, `combat_`, `speech_`, `explore_`): ids are global.
- **Prefix your stat names** too (`farm_till_energy`, `explore_walk_speed`), except the shared ones below.
- Lines between perks are drawn from `requires`; put a perk below the ones it needs.
- Effects are read on use: `Game.spend(2 + int(Skills.bonus("farm_till_energy")))`. Don't store perk results yourself.

### Shared stats the framework applies

| Stat | Effect |
|---|---|
| `max_energy` | added to `Game.max_energy` (and you get the energy at once). Safe after load. |
| `max_water` | added to `Game.max_water` (stays on top of the big can). |

Any tree may use these. Everything else is read by the tree's own code.

## Hooking into the game

Follow `FEATURE_WORKFLOW.md`: one-line calls in the hot spots, the logic in your own file. Examples:

```gdscript
# main._use_on_field, after tilling:
FarmingSkill.on_till()      # inside: Skills.add_xp("farming", 2, "till")
# game.sell_price:
return int(round(base * FarmingSkill.price_mult(k) * SpeechSkill.price_mult(k)))
```

Shared hot spots more than one tree will touch (keep your line separate and say so in MERGE.md):
`Game.sell_price` / `end_day` payout (farming, speech, exploration fish), `Game.spend` (combat second-wind-like perks),
`Wood.chop` and `start_fishing` / `_on_fish_done` (exploration), villager talk/gift (speech).
The skills screen, top-bar button, level-up banner and saving are done: don't touch `hud.gd` or the save code for this.

## Showing things to the player

- Level-ups show as a gold banner automatically.
- For a perk proc, use `Game.toast.emit("Bumper crop!")` sparingly.

## Combat and the dodge roll

No fighting exists yet. The combat tree should give a way to earn combat XP now (e.g. a practice dummy) and
keep hooks for later: hit, defeat, damage taken. The dodge roll is being built by the character-art thread;
ask it for its roll function and read your perk via `Skills.bonus("combat_roll_energy")` there.

## Hand-off

Build on a copy of `demo/farm-godot/` (it has the framework since 2026-12-18 ~23:50 UTC), add `tests/<tree>_skill_test.gd`,
and hand off in `demo/features/skill-<tree>/` (patch, MERGE.md, NOTES.md) as `FEATURE_WORKFLOW.md` says.
Then message the levels-and-skill-trees thread; it merges.
`tests/skills_test.gd` tests the framework (XP, levels, points, learn, bonus, save/load).
