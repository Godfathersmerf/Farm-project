# Cozy Farm Demo: project docs

Docs for the Godot 4.5 game in `demo/farm-godot/` (zip: `demo/farm-godot.zip`).
The game's own `farm-godot/README.md` is the player-facing guide (controls, turning on the AI).
These pages are for whoever builds the game next, person or AI.

| Page | Read it when |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | You need to know how the code fits together, and where a change goes |
| [SYSTEMS.md](SYSTEMS.md) | You're changing a gameplay system (farming, time, villagers, gossip, story, AI) |
| [RUN_AND_TEST.md](RUN_AND_TEST.md) | You want to run the game or the tests, headless or in the editor |
| [DEBUG.md](DEBUG.md) | You want to try systems fast: the debug console (`) and debug room (F9) |
| [HISTORY.md](HISTORY.md) | You want to know what was built, when, and by which work stream |
| [FEATURE_WORKFLOW.md](FEATURE_WORKFLOW.md) | You're building a feature in a separate thread to be merged later |
| [SKILLS.md](SKILLS.md) | You're adding perks, XP or a skill tree (levels, SP, perk data format, API) |
| [design/README.md](design/README.md) | You want the design status: what's decided, drafted, parked, and what's next |

The one rule that runs through everything: **game code owns facts, the AI only writes words.**
Money, items, friendship, quests and story outcomes are decided in GDScript. The local model
writes villager lines and picks among already-allowed story events. If the model is off or fails,
scripted lines and a deterministic picker take over, so the game always works without AI.
