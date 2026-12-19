# Story director

Small story events ("beats") that fit what the player has been doing. You write the beats; the
local AI picks which one happens next and writes its opening lines. If no model is running, a
fixed rule picks instead, so the game works the same way with or without AI.

## How it works

Every morning (after the "Day N done" summary) the game asks the director for a beat:

1. The director checks every beat in `res://story/beats.json` against the game's current state
   and drops any that aren't allowed right now (wrong day, missing item, already happened, cooling down).
2. **AI on:** the local model gets the list of allowed beats, plus what the player did lately and
   which kinds of choices they tend to make (kind, practical, social...). It answers
   `{"beat_id", "text", "reason"}`. The `beat_id` is limited to the allowed beats (or `none` for a quiet day).
   If it answers anything else, the fallback takes over.
3. **AI off or failed:** the fallback scores each allowed beat by priority, by how well its tags
   match the player's past choices, and whether it's new, then picks the best. The same game
   state always gives the same pick.
4. The game shows the beat with its choices. The player's choice applies the effects written in
   the beat (gold, items, friendship...), sets story flags, and is remembered for later beats and for the AI.

The AI never decides an outcome. It can't give gold, invent an event, or skip a condition.

## Writing a beat

```json
{
  "id": "lost_locket",
  "title": "The lost locket",
  "summary": "Juniper lost her grandmother's locket near the pond and asks {player} to help.",
  "text": "Juniper is walking slow circles by the pond...",
  "conditions": ["met", "day >= 3", "friendship >= 10"],
  "once": true, "cooldown": 3, "priority": 1,
  "tags": ["juniper", "kind", "mystery"],
  "effects": {},
  "choices": [
    {"label": "Help her search (tiring)",
     "requires": ["energy >= 20"],
     "effects": {"energy": -20, "friendship": 12, "fact": "{player} helped you find the locket.", "set_flags": ["locket_found"]},
     "result": "Twenty minutes in the reeds and there it is...",
     "tags": ["kind"],
     "remember": "{player} helped Juniper find her locket."}
  ]
}
```

| Field | Meaning |
|---|---|
| `summary` | What happens, for the AI. One sentence. |
| `text` | The opening text used when the AI is off. The AI writes its own version from `summary`. |
| `conditions` | All must be true for the beat to be allowed. See below. |
| `once` / `cooldown` | `once: false` lets it repeat, at most every `cooldown` days. Default is once. |
| `priority` | Higher wins in the fallback (each point is worth about 3 matching past choices). Use 3 or 4 for must-see events like festivals. |
| `tags` | What kind of moment it is. Used to match the player's tendencies. |
| `effects` | Applied as soon as the beat fires (most beats leave this empty). |
| `choices` | What the player can do. No choices means a single "OK". `requires` greys a choice out if it fails. `tags` count toward the player's tendencies. `remember` is how the choice is described to the AI later (a default is made if empty). |

`{player}` is replaced with the player's name everywhere.

**Conditions** are short strings:
`"day >= 3"`, `"rain"`, `"!rain"`, `"quest == active"`, `"inv.carrot >= 2"`,
`"flag:locket_found"`, `"!flag:scarecrow"`, `"fired:flower_festival"`, `"days_since.lost_locket >= 2"`.
The keys come from the game's `snapshot()` (see `scripts/farm_story_world.gd` for the list).

**Effects** in the farm demo: `gold`, `energy`, `water`, `friendship`, `items` (`{"carrot": -2}`),
`unlock_pumpkin`, `fact` (a sentence Juniper remembers, written to her), plus `set_flags` / `clear_flags`,
which the director handles itself.

**Branching** comes from flags. In the sample beats, promising to "keep an eye out" for the locket
sets `locket_missing`, which unlocks "Something shiny" a day later; finding the locket either way
unlocks "Tea and a story", which unlocks pumpkin seeds.

## Hooking it into a game

The director only talks to the game through a `StoryWorld` (`story_world.gd`). Extend it with
four functions: `snapshot()`, `recent_history()`, `apply_effects(effects)`, `player_name()`.

```gdscript
Story.world = MyStoryWorld.new()
Story.backend = any_llm_backend   # from addons/villager_ai; optional
Story.use_ai = true               # false = fallback only
var pick := await Story.choose_next()        # {} = quiet day
# show pick.beat.title, pick.text, Story.choices_for(pick.beat)
var out := Story.resolve(pick.beat.id, choice_index)   # out.text = the choice's result
# saving: Story.to_dict() / Story.from_dict(d), new game: Story.reset()
```

Pacing: at most `max_beats_in_a_row` (2) beat days in a row, then a quiet day. The AI may also choose a quiet day.
