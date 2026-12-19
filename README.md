# Marnessa game

A cozy farming and life-sim game made in **Godot 4.5**, where the villagers can be voiced by a **local AI model** and a story director adapts the story to your choices.

- **Play in the browser:** https://claude.ai/artifact/Sz32cVWQksckqTsNPY5pVz
- **Run it yourself:** install [Godot 4.5](https://godotengine.org/download), open `project.godot`, press F5.
- **Developer docs:** [docs/](docs/README.md) (architecture, systems, skills, how to run the tests).
- **Web build notes:** [web-build/README.md](web-build/README.md).

AI model files (GGUF) and the llama.cpp server are not in this repo. The game downloads them on first use when you pick the built-in AI (F2), or you can point it at Ollama / llama-server.

This is a work in progress.

---

# Cozy Farm Demo (Godot 4.5)

The farming loop demo, rebuilt in Godot 4.5 with GDScript. It has the same game as the browser demo:
till, plant, water, sleep, harvest, ship, buy seeds, and befriend the villagers: Juniper, Mira the baker,
Bram the old boatwright and Wren the mail carrier. Each can be voiced by a local AI model, with scripted
lines as a fallback. They keep daily schedules and gossip about you (and each other) when they meet.

![screenshot](screenshot.png)

## Two areas: the farm and Willowbrook Square

The world is split into areas you walk between, like Stardew Valley or Zelda: Link's Awakening.
Each area is bigger than the screen and the camera follows you, stopping at the edges.

- **Your farm** (32x22 tiles): house, field, shipping bin, Juniper's seed stall, the pond, and meadows to the east and south.
- **Willowbrook Square** (48x34 tiles): walk east along the path from the farm. It has Mira's bakery, the general store,
  the post office, cottages, a fountain in the plaza, Mira's bread cart, a notice board, a river with a bridge,
  gardens and a well. Fill your watering can at the fountain, the well or the river.
  The forest arch to the north is a placeholder for the next area.

![Willowbrook Square](screenshot_town.png)

The ground of each area is painted once (per season) into a single image: paths, cobbles, the plaza and
water get rounded, slightly wobbly edges where they meet grass, with a darker line of grass along them and a
pale shoreline on the water. Bigger light and dark patches drift across the grass, and tufts, pebbles and tiny
flowers are scattered off the tile grid, so the map doesn't read as a grid of squares. The gameplay is still
on tiles: the outline in front of you shows the tile the hoe, can, axe or rod will hit.

Villagers cross between areas on their own: Mira sells bread in the square from 11 to 4, and Wren does her
post office round at 11 and stops in the square from 3. You always wake up at home.

## Fishing

Pick the fishing rod (key 4), face the farm pond or the town river, and press Space to cast (3 energy).
Wait for the **!**, press to hook the fish, then press each time the light is inside the green water to reel
it in. Three slips and it gets away. Fish go in your bag (the fish count at the bottom right); put them in the
shipping bin like crops and you're paid overnight.

| Fish | Where | When | Sells for |
|---|---|---|---|
| Sunfish | pond | 6 AM to 7 PM, spring and summer | 30g |
| Pond Carp | pond | any time | 40g |
| Mud Catfish | pond | 6 PM to 2 AM | 90g |
| Golden Koi (rare) | pond | 6 to 10 AM, spring and fall | 220g |
| River Chub | river | any time | 30g |
| Speckled Trout | river | 6 AM to noon, spring and fall | 65g |
| Sunset Perch | river | noon to 8 PM, summer and fall | 70g |
| Moss Eel | river | 8 PM to 2 AM, more in the rain | 110g |
| Old Willow Pike (rare) | river | 4 to 10 PM, rain only | 260g |
| Frost Smelt | pond | 8 AM to 6 PM, winter only | 75g |

Harder fish have a smaller green zone, a faster light and more reels. Fish follow the season. In winter the
water is frozen: you chip a hole in the ice first (3 more energy), and snow doesn't count as rain for the eel
and pike. Bram hears about your first fish and about any rare catch, and the rare ones become town gossip.
Fish make good gifts: Bram loves them, Mira bakes them into pie, Wren and Juniper are politely puzzled. All of this is in `FISH` in `scripts/fishing.gd`.

![fishing](screenshot_fishing.png)

## Run it

1. Install **Godot 4.5** (standard version, not .NET) from godotengine.org.
2. Open Godot, click **Import**, and pick this folder's `project.godot`. The first import takes a few seconds.
3. Press **F5** to play.

To make a version you can double-click (a Windows .exe, for example): **Project > Export**, add a preset, and let Godot
download the export templates when it asks.

## Controls

| Key | What it does |
|---|---|
| WASD or arrow keys | Walk, in 8 directions: hold two keys to walk diagonally. You slide along walls and around corners. You can also click a spot to walk there, or click something next to you to use it. Walk off the end of a path to go to the next area. |
| Space / E / Enter | Use the selected tool on the tile you're facing. Also talks, ships, shops, sleeps. |
| 1 to 9, Q, Tab | Pick a tool or seed. Tools keep their keys all year: 1 hoe, 2 watering can, 3 axe, 4 fishing rod; this season's seeds follow |
| Shift or C | Dodge roll: a quick tumble about 4 tiles toward the direction you're holding (or the way you face). Slides along walls; short cooldown. |
| M | Show what each villager remembers (press again for the next one) |
| F2 | Switch the villagers' AI: off, built-in, Ollama, llama-server |
| F3 | Debug: play a story event now |
| 1 to 9 / Esc in a dialog | Pick an answer / leave |

On a phone or tablet, on-screen controls appear: a round D-pad on the left (8 directions: touch between two
arrows to walk diagonally, and slide your thumb around without lifting it), and Use, Tool, Roll and Memory on the
right. Each control follows its own finger, so you can walk and press Use at the same time. Tapping the map
still walks there.

## Turn on the villagers' AI

### Built-in (nothing else to install)

1. Start the game and press **F2** until the top-right says **AI: built-in**.
2. The first time, the game offers a one-time download: the llama.cpp engine (30 to 200 MB) and the model
   (Gemma 4 E4B, 4.6 GB). Pick **Download** and keep playing; progress shows top-right.
3. When it says **AI: built-in ready**, talk to any villager. You can type to them too.

The game starts the model itself in the background, talks to it only on this computer (127.0.0.1),
and stops it when you quit or press F2 again. Next time it starts with no download.
Files go to Godot's user folder (`user://ai/`; on Windows `%APPDATA%\Godot\app_userdata\Cozy Farm Demo\ai`).
If the model won't start, its log is `user://ai_server.log`.

**Shipping it as a gift with no download:** after exporting the game, copy the `ai` folder from the user folder
above next to the exported `.exe`, so you have `CozyFarm.exe` and `ai/engine/...` and `ai/models/gemma-4-E4B-it-Q4_0.gguf`.
The game checks that folder first. (To test the same layout from the editor, put the `ai` folder in this project
folder and add an empty file `ai/.gdignore` so Godot doesn't try to import it. Keep `ai/` out of git; it's big.)

**Which engine it downloads:** the newest llama.cpp release from github.com/ggml-org/llama.cpp. Windows gets the
Vulkan build (works on NVIDIA, AMD and Intel graphics, and falls back to the CPU), Macs get the Metal build,
Linux the Vulkan build. To pin a version or change the model, edit the settings at the top of
`addons/villager_ai/builtin_backend.gd` (`llama_release`, `model_file`, `model_url`). For a weaker PC, a
Gemma 4 E2B GGUF is about half the size.

### Ollama or your own llama-server

1. Install Ollama from ollama.com and run `ollama pull gemma4:e4b` (smaller PCs: `gemma4:e2b`).
2. Start the game and press **F2** until the top-right says **AI: Ollama connected**.

If the model isn't running or fails, the villagers use their scripted lines, so the game never stalls.
The AI only writes their words (and picks which story event comes next). Money, items, friendship, quests and
facts are all decided by game code. To use a different Ollama model, edit `AI_MODES` at the top of `scripts/main.gd`.

## Chopping wood

Pick the axe (key 3) and use it on any tree inside the farm (the ring of trees around the edge is the map's wall,
so those stay). Three swings fell a tree for **4 wood** (3 energy a swing). It leaves a stump, which grows back
into a tree after **5 nights**. A tree you only started chopping heals overnight.

Wood shows in the bag. The shipping bin asks before it takes your wood (8g each, paid overnight), so you can keep
some to give away: Bram the old boatwright loves it, Mira burns it in the bakery oven, and Wren doesn't quite know
what to do with it. The rules and numbers are at the top of `scripts/wood.gd`; the price is `GOODS` in `scripts/game.gd`.

## Story events

Most mornings, a small story event can happen: a letter Wren delivers from home, Juniper's lost locket,
crows in the field, Bram's old rowboat, Mira's secret festival pie, the Flower Festival. They're
hand-written in `story/beats.json`, with rules for when each one is allowed and what each choice does.
With the AI on, the model picks the event that best fits what Nessa has done and chosen so far, and
writes its opening lines. With it off, a fixed rule picks, still leaning toward the kinds of choices
she tends to make. Choices set flags that unlock follow-up events, and some start town gossip.
See `addons/story_director/README.md` to write your own.

## Where things are

```
project.godot              settings (960x672 window, pixel-crisp textures, Game autoload)
scenes/main.tscn           the only scene; main.gd builds everything else in code
scripts/game.gd            autoload "Game": all rules and state (clock, crops, money, energy, saving)
scripts/main.gd            input, the Use action, shop, talking to Juniper, day summaries, AI switch, camera, area changes
scripts/areas.gd           the map areas: text grids, buildings and props, exits between areas
scripts/world.gd           draws the current area (ground painted once with soft edges); "what's on this tile"; tap-to-walk path finding
scripts/walker.gd          a walking sprite (24x24 chibi frames, 5th row = dodge roll): villagers step tile to tile, the player walks freely in 8 directions and rolls
scripts/touch_controls.gd  phone/tablet controls: 8-way D-pad, Use, Tool, Roll, Memory (touchscreens only)
scripts/hud.gd             top bar, hotbar, dialog box, memory panel
scripts/juniper_lines.gd   Juniper's scripted lines and story beats (quest, pumpkin seeds)
scripts/cast.gd            the other villagers as data: schedules, gifts, lines, town happenings
scripts/folk_lines.gd      their scripted lines and gift rules
scripts/townsfolk.gd       their sprites, walking to scheduled spots, talking, AI
scripts/gossip.gd          news passing between villagers who meet; becomes facts in their memory
scripts/weather.gd         rain
scripts/wood.gd            wood chopping: which trees, swings, stumps, regrowth
scripts/fishing.gd         fishing rules: the fish (where, when, price), casting cost, bag, shipping, pay
scripts/fishing_minigame.gd  the fishing minigame panel (wait, hook, reel)
villagers/*.tres           each villager's personality for the AI (edit in the Inspector)
addons/villager_ai/        the AI villager module; builtin_backend.gd runs the model inside the game
addons/story_director/     the story director (autoload "Story"): picks and runs story events
story/beats.json           the hand-written story events
scripts/farm_story_world.gd  connects the story director to this game (facts it reads, effects it applies)
art/                       placeholder pixel art (make_seasons.py: newer crops, seasonal grass; make_wood.py; make_fish.py)
tests/                     headless tests
```

**Easy things to tweak:** the maps are the text grids in `scripts/areas.gd`, with the buildings and props
placed in `OBJECTS` there. To add an area, add a grid, its objects, and an exit tile on each side. Crop prices, grow times and seasons are
`CROPS` in `scripts/game.gd`; season length is `DAYS_PER_SEASON`. Day speed is `SECONDS_PER_TICK`. The season goal is `GOAL`. What villagers call the
player is `PLAYER_NAME`.

The game saves every morning to `user://farm_save.json` (Godot's per-user data folder).

## Seasons and crops

The calendar runs spring, summer, fall, winter, 7 days each (`DAYS_PER_SEASON` in `scripts/game.gd`; set it to 28
for a Stardew-length year). The two-week goal covers spring and summer; "Keep playing" goes on into fall and winter.
The top bar shows the season and day ("Summer 3"). Each season tints the light and changes the grass, the farm's
trees (orange in fall, bare and snowy in winter) and the pond (frozen in winter); rain falls as snow in winter.

Each crop grows in certain seasons. The stall only sells seeds that are in season (and says what's coming next),
and you can't plant out of season. On the first morning of a new season, every crop that doesn't grow in it
withers, ripe or not, and leaves a dead plant that the hoe clears. Planting something that won't be ready before
its season ends gets a warning, and the last day of a season says so in the morning summary.

| Season | Crops (days to grow, sell price) |
|---|---|
| Spring | radish (3, 40g), carrot (4, 70g), strawberry (5, 120g), pumpkin (6, 260g) |
| Summer | tomato (4, 85g), sunflower (5, 110g), corn (5, 130g), melon (6, 230g), pumpkin |
| Fall | radish, carrot, eggplant (4, 95g), sunflower, corn, pumpkin |
| Winter | kale (3, 55g) |

Pumpkin is Juniper's grandmother's heirloom, so it grows in every season but winter (the story's pumpkin events
can happen in spring). The hotbar shows the tools, this season's seeds, then any out-of-season seeds you still
carry (greyed out). Every villager has a reaction to every crop as a gift.

![The farm in each season](screenshot_seasons.png)

## Villagers and gossip

| Who | Where they spend the day | Loves |
|---|---|---|
| Juniper | the seed stall, all day | pumpkin |
| Mira, the baker | stall (bread delivery) until 11, her bread cart in town until 4, pond in the evening | carrot |
| Bram, retired boatwright | pond until 1, your farmyard 1 to 5, pond again | radish |
| Wren, the mail carrier | your farmyard until 9, stall, the post office in town, pond, the town square, east lawn | pumpkin |

Gifts, a finished quest, passing out in the field, a full shipping bin, and small town happenings
(Bram's catfish, Mira's burned buns...) start a piece of news with one villager. When two villagers are
at the same spot at the same time, each passes the other up to 2 recent pieces of news. Hearing news
adds a fact to their memory ("Mira told you: ..."), so the next time you talk they bring it up, in
scripted lines or through the AI. A little "..." bubble shows villagers trading news.
Everything about who knows what is game code; the AI only reads it. Add a villager by adding an entry
to `FOLK` in `scripts/cast.gd`, a `.tres` profile, and a walk sheet.

## Tests

```
godot --headless --path . -s tests/run_tests.gd          # core loop: farming, shipping, shop, quest, gifts, saving
godot --headless --path . -s tests/story_test.gd         # story director: conditions, AI pick, fallback, choices, saving
godot --headless --path . -s tests/villagers_test.gd     # villagers, schedules, gossip (AI part runs if the fake server is up)
godot --headless --path . -s tests/areas_test.gd         # walking between areas, the follow camera, town objects
godot --headless --path . -s tests/movement_test.gd      # 8-direction walking, sliding, gaps, the touch D-pad
godot --headless --path . -s tests/seasons_test.gd       # calendar, seasonal seeds and shop, withering, winter, saving
godot --headless --path . -s tests/wood_test.gd          # axe, felling trees, stumps regrowing, shipping and gifting wood
godot --headless --path . -s tests/fishing_test.gd       # fishing: which fish where and when, the minigame, selling, saving
godot --headless --path . -s tests/integration_test.gd   # the features together: tool keys, winter, fish/wood gifts, story facts
godot --headless --path . -s tests/roll_test.gd          # chibi sheets, dodge roll distance/walls/cooldown, Shift key, touch Roll button

xvfb-run -a godot --path . --resolution 960x672 -s tests/screenshot.gd -- out.png 22   # screenshot (22 = a winter day)
xvfb-run -a godot --path . --resolution 960x672 -s tests/screenshot.gd -- out.png 1 town 24 20   # day 1, standing in town at 24,20

python3 tests/fake_llm_server.py 18080 &                 # AI wiring, against a fake model server
godot --headless --path . -s tests/ai_wiring_test.gd
godot --headless --path . -s tests/story_ai_test.gd      # story director over HTTP, and its fallback

# built-in AI: download, start, talk, stop. FOLDER holds a llama.cpp Linux build packed as
# *-bin-ubuntu-x64.tar.gz and any small GGUF named tiny.gguf
python3 tests/fake_release_server.py 18090 FOLDER &
godot --headless --path . -s tests/builtin_ai_test.gd
```

## Not done yet

- The farm's house, stall, trees, fence and pond are still drawn with simple shapes (the town has real art, in `art/town/`, made by `art/make_town.py`).
- Town buildings can't be entered yet.
- No sound or music.
- The maps are text grids drawn in code rather than Godot TileMapLayers. Moving to TileMapLayer would let you paint maps in the editor.
- The AI has been tested against a fake server and a real llama-server running a tiny random test model,
  not yet with the real Gemma 4 model or on Windows/Mac.
