# Game systems

Numbers are the current values in code; check the constants before relying on them.

## Seasons (`game.gd`)
- 4 seasons of 7 days (`DAYS_PER_SEASON`). The 14-day goal covers spring and summer; "Keep playing" goes on.
- 10 crops, each with a `seasons` list. Shop sells in-season seeds only. At a new season, out-of-season crops wither (hoe clears them).
- Visuals: tint, grass, trees, frozen water and snow in winter, no flowers in winter. `Game.weather_word()` gives sunny/rainy/snowy.

## Tools and hotbar
- `TOOLS` + `TOOLS_END` come first and keep their keys all year: 1 hoe, 2 can, 3 axe, 4 rod. This season's seeds follow,
  then out-of-season seeds you still hold (greyed). Look slots up by id (`main._slot_index(id)`), never by position.

## Wood (`wood.gd`)
- Trees inside the map edge: 3 swings (3 energy each) give 4 wood; stump regrows in 5 nights. Wood sells for 8g or is a gift.

## Fishing (`fishing.gd`, `fishing_minigame.gd`)
- 10 fish by spot (farm pond, town river), hour, season, rain. One-button minigame. Fish are kept in `Game.fishing.bag`.
- Winter: cast through the ice for 3 extra energy; snow is not rain for fish; Frost Smelt bites only in winter.
- `Game.count(k)`, `Game.take_one(k)` and `Game.giftable(gifts)` work for crops, wood and fish alike.

## Time and days (`game.gd`)
- Day runs 6:00 AM to 2:00 AM. 10 game minutes per `SECONDS_PER_TICK` (4 s), so a day is about 8 real minutes.
- Midnight warning; at 2 AM you pass out: lose 10% gold (max 100), wake with 60% energy, and Bram tells the town.
- The goal run is 14 days (`DAYS`), goal 1,500 g (`GOAL`). After day 14 an end screen offers to keep playing (`endless`).
- Rain (snow in winter): from day 3, 22% chance each morning; waters every tilled tile.

## Farming (`game.gd`, `main.gd`)
- Hotbar: hoe, watering can, radish / carrot / pumpkin seeds (`SLOTS`). Tilling and watering cost energy.
- Field tiles (`f` on the farm map) hold `{water, crop, age}`. A crop ages one day overnight only if watered.
- Crops: see `CROPS` in `game.gd` (10 crops; e.g. radish 3 days, 15 g seed, sells 40; pumpkin seeds unlocked by Juniper's quest).
- Watering can holds 20 (big can: 40 for 250 g). Refill at the pond, fountain, well or river.
- Ship crops in the bin; they're paid when the day ends.

## Shop
Juniper's stall, 8 AM to 6 PM. Sells seeds and the big watering can.

## Areas and movement (`areas.gd`, `world.gd`, `main.gd`)
- Farm (32x22) and Willowbrook Square (48x34), joined by an exit on the farm's east edge.
  Forest arch north of the town is a placeholder for the next area.
- The player walks freely in 8 directions (`Walker.move_free`): diagonals are normalized, a small feet hitbox
  (`Walker.FEET`) slides along walls, and walking straight at a gap you're up to 6 px off from nudges you into it.
  `player.tile` is the tile under the feet; tools still act on `facing_tile()` (tile + facing). Tiles the feet
  already touch never block, and villagers avoid every tile the feet touch (`player.occupies`).
- Villagers (and tap-to-walk) still step tile to tile (`try_move`, BFS over the grid). Exits fire when the feet's tile is an exit.
- Touch: `touch_controls.gd` has an 8-way D-pad (sends WASD key presses) and Use/Tool/Roll/Memory, each tracking its own finger.
- Characters: every sheet is 96x120, 4 columns x 5 rows of 24x24 chibi frames (down, left, right, up, roll), made by
  `art/make_characters.py <art dir> [preview.png]` (edit colours/extras there, re-run). Walker centres any frame size over the
  16x16 feet cell. Dodge roll: `Walker.roll(v)` / `roll_step()`, `main.dodge()` (Shift or C, touch Roll = Shift);
  `is_rolling()` is there for future dodge-through-attacks (i-frames).
- Ground look: `world._paint_ground()` paints the area once per season into one image (cached): tile art, then
  bilinear blending of the class grid (grass / path / cobble / plaza / garden / water / bridge) plus noise for
  rounded, wobbly edges, a darker grass line and pale shoreline, and scattered tufts/pebbles/flowers. A small
  shader adds big light/dark patches on grass pixels (marked alpha 254). Water ripples, fields, flowers, rocks,
  bushes, fences and trees are still drawn each frame, nudged slightly off the grid.
- Camera follows and clamps to the area.

## Villagers (`cast.gd`, `townsfolk.gd`, `juniper_lines.gd`, `folk_lines.gd`)
- Juniper (seed stall, loves pumpkin, quest giver), Mira (baker, carrot), Bram (old boatwright, radish), Wren (mail carrier, pumpkin).
- Schedules are lists of named spots by hour; villagers walk there, crossing areas through exits.
- Gifts: crops, wood, and fish (for anyone with a `"fish"` entry in their gift table: everyone now; Bram loves fish).
- Friendship 0-100 per villager, shown as hearts (friendship / 20, max 5). Talk once a day, one gift a day; loved gifts give more.
- Each villager has a `VillagerMemory` of facts ("You saw Nessa's bin overflowing"). Press M to see them.

## Gossip (`gossip.gd`)
- Events (gifts, finished quest, passing out, big shipments, scripted town happenings) start a rumor with one villager.
- Villagers at the same spot at the same time trade up to 2 rumors, at most 5 days old. Hearing one adds a fact to memory,
  so they bring it up next time, scripted or through the AI. All game code; the AI only reads the facts.

## Social: the Politician's systems (`social.gd`, state in `Hooks.state("social")`)
- **Rumor tone**: each rumor gets a tone (good / bad / neutral) and who it's about (`player` or a villager), kept by
  rumor id in social's state (`Game.rumors` keeps its shape). News about the player is good unless it says they passed
  out and the like (`BAD_WORDS`); a "polite thanks" gift is neutral; town happenings are neutral, about their villager.
  Other systems: `start(source, news, news_you, tone)` or `set_tone(id, tone)`.
- **Approval 0-100**: each night moves 10% of the way to a target: 50 x average friendship + 30 x town tone (each
  villager's impression from the rumors about you they've heard, -1..1) + 5 per brokered favor (max 20); falls at 15%.
  The sim's talker: ~32 on day 8, 50 on day 13, 74 on day 28 (friendship maxes on day 9). Fires `approval_changed`.
  Shows small under the top bar once a Politician unlock is set.
- **Working rumors** (`rumor_view`): G by a villager (or inside their talk menu) opens a word with them; G elsewhere shows
  the rumors going around and who heard them. Spin a deed from today or yesterday (harvests, fish, trees, ore,
  shipments, dishes, forge work, bounties, mine floors) into a rumor at them (`rumor_started`); mention good news or pass
  on town news; set the record straight with someone carrying a bad rumor (whoever hears it from them gets the soft
  version). Backfire (-5 approval and a bad rumor): telling one rumor to everyone in a day, or passing on news about a
  friend (3+ hearts; they also lose 10 friendship).
- **Social web** (`social_web`): one want per villager (`WANTS`), learned by asking at 2+ hearts (`learn_want`); the town
  view lists wants, offers, and who's close to whom (3+ shared hours in the schedules, or a favor you brokered).
- **Brokering** (`brokering`): introduce a villager who offers what another needs (you must know the want):
  +6 friendship with both, +2 approval, a good rumor from each, `favor_brokered {a, b}`.
- **Election**: `call_election()` schedules it for the season's end (Wren offers "Run for mayor" once `town_board` is set
  and approval is 50+); `run_election()` votes now: each villager votes yes if 0.6 x friendship + 0.4 x tone >= 0.55;
  a majority wins (`election {won, votes, yes, of}`), unlocks `mayor`, and everyone remembers it. Losing costs nothing;
  you may run again next year (28 days).

## Story director (`addons/story_director/`, `story/beats.json`)
- 15 hand-written beats with conditions (`day >= 2`, flags, items), choices and effects (gold, items, friendship, flags, facts, gossip).
- Each morning: filter eligible beats; with AI, the model picks one by id (enum incl. `none`) and writes the opening text;
  without AI or on failure, a deterministic score picks (priority x10, +3 per matching player tendency, novelty).
- The game's facts include `season`, `weather`, `felled`, `fish_caught`, `inv.*`, `friendship.*`. Beats that need
  rain, open water or a set season say so (`season != winter`, `season == summer`).
- Choices set flags that unlock follow-ups (locket chain, Bram's rowboat, Mira's festival pie). F3 forces a beat.

## Local AI (`addons/villager_ai/`)
- Model writes `{line, mood, remember}` against a JSON schema. Recommended model: Gemma 4 E4B Q4_0 (4.6 GB).
- Built-in mode downloads llama.cpp + model on first use to `user://ai/`, or uses an `ai/` folder next to the exe.
- Ollama and an external llama-server also work. All failures fall back to scripted lines.

## Saving
JSON in `user://farm_save.json` every morning. See ARCHITECTURE.md.
