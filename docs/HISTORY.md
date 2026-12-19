# History

All dates 2026-12. Times UTC.

| When | What | Where it came from |
|---|---|---|
| 16th | Build plan and local-AI research | plan + research threads |
| 16th-17th | Browser prototype of the farming loop (`demo/index.html`) | demo thread |
| 17th early | Placeholder pixel art generated in code (`demo/art/make_art.py`) | art thread |
| 17th early | Standalone AI villager chat module for Godot (`demo/ai-villager-chat/`) | AI chat thread |
| 17th | Switch to Godot 4.5 + GDScript; farming loop rebuilt (`demo/farm-godot/`), Juniper voiced by the AI module | demo thread |
| 17th ~11:00 | Merged: Mira, Bram, Wren + gossip (`demo/villagers/`); built-in AI sidecar (`demo/builtin-ai/`); story director (`demo/story-director*/`) | three parallel threads, merged by the demo thread |
| 17th ~17:40 | Map split into areas: farm + Willowbrook Square, follow camera, villagers cross areas | demo thread |
| 17th 18:25 | Feature threads started: wood chopping, fishing, seasons + new seeds (`demo/features/`) | three parallel threads |
| 17th ~19:00 | Merged seasons, then wood, then fishing (15 conflicts, all in shared hotbar/bag/bin/day-end code). Fixed fishing reading the season wrongly. | docs + post-mortem thread |
| 17th ~19:15 | Evaluation pass: tools keep keys all year (1 hoe, 2 can, 3 axe, 4 rod), ice fishing + Frost Smelt in winter, snow is called snow (AI, lines, story), fish giftable (Bram loves them), Juniper takes wood, story sees trees felled / fish caught, season-wrong story events gated, no flowers in snow, honest season-change summary. New `tests/integration_test.gd` and `tests/screenshot.gd`. | docs + post-mortem thread, 3 evaluator agents |
| 17th ~19:50 | Smoother map + diagonal walking: player walks freely in 8 directions (sliding, corner nudges), ground painted with soft edges, grass patches and scattered details, 8-way touch D-pad (touch_controls.gd now in the main build). New `tests/movement_test.gd`. | map/movement thread |
| 18th ~23:50 | Chunkier chibi characters: player (Nessa) and all villagers redrawn at 24x24 with big heads, shading, coloured outlines, shadows (`art/make_characters.py`). Dodge roll (Shift/C, touch Roll button). New `tests/roll_test.gd`. Backup: `demo/farm-godot.prev-before-chibi/`; patch in `demo/features/chibi-roll/`. | chibi/roll thread |
| 18th ~23:35 | Levels and skill trees framework: player XP/levels give SP (any tree); farming, combat, speech and exploration level by use and give tree points; perks as data with ranks, requirements and summed effects (`scripts/skills.gd`); skills screen (K or the Lv button, touch-friendly), level-up banner, saved in `Game.skills`. Trees are empty stubs in `scripts/skills/`, built by four tree threads. New `tests/skills_test.gd`, spec `docs/SKILLS.md`. Backup: `demo/farm-godot.prev-before-skills/`. | levels/skills thread |
| 18th ~23:45 | Merged the speech tree (10 perks: friendship, gifts, prices, AI notes; `tests/speech_skill_test.gd`) and the farming tree (10 perks: tilling, watering, harvest, growth, prices; `tests/farming_skill_test.gd`). Patches in `demo/features/skill-speech/`, `demo/features/skill-farming/`. 16 suites pass. | speech + farming tree threads, merged by levels/skills thread |
| 18th ~23:55 | Merged the exploration tree (12 perks: walk speed, chopping, fishing, foraging; `tests/exploration_skill_test.gd`) and the combat tree (12 perks + a straw training dummy on the farm, roll perks; `scripts/combat.gd`, `tests/combat_skill_test.gd`). `skills_test` now also checks all four trees together (ids, grid, every rank learnable, save/load, a night with every perk). `Skills` looks up the Game autoload at run time, so `-s` tests compile cleanly. 18 suites pass. | exploration + combat tree threads, merged by levels/skills thread |
| 19th ~00:55 | Merged the forest and the 5-floor Old Mine: forest north of town, cave floors with rocks (stone, copper, iron, amethyst, finds), ladders, spawning monsters (`scripts/mine.gd`, `scripts/monsters.gd`), pickaxe on key 5, 8 new GOODS, `Game.mine` saved. Fixed stale ground classes when re-entering a cached area (`world.gd`). New `tests/mine_test.gd`; 19 suites pass. Backup: `demo/farm-godot.prev-before-mine/`. | exploration thread, merged by levels/skills thread |

Test suites now (18: run_tests ... builtin_ai_test, + roll_test, skills_test, farming/speech/exploration/combat_skill_test): run_tests, story_test, villagers_test, areas_test, movement_test, seasons_test, wood_test, fishing_test,
integration_test, ai_wiring_test, story_ai_test, builtin_ai_test. All passing at 19:50 on the 17th.

Post-mortem of the wood/fishing/seasons round: https://claude.ai/artifact/GwHgSJdvXvFMi4KozCEXcr

Backups: `demo/farm-godot.prev/` is the build before the smoother-map/diagonal change (the 19:15 build);
`demo/farm-godot.prev-before-areas/` is the build from before the areas split (the 17:40 build was replaced as a backup). Feature hand-offs stay in `demo/features/`.
