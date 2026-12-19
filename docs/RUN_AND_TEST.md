# Running and testing

## Play
1. Install Godot 4.5 (standard, not .NET).
2. Import `demo/farm-godot/project.godot` (or unzip `demo/farm-godot.zip` first) and press F5.

## Headless tests (Linux, used by every work thread)
Download Godot 4.5.1 from the GitHub release
(`https://github.com/godotengine/godot/releases/download/4.5.1-stable/Godot_v4.5.1-stable_linux.x86_64.zip`).
Work on a **copy** of the project (the shared folder is a slow network mount), then:

```
G=./Godot_v4.5.1-stable_linux.x86_64
$G --headless --path . --import          # once, builds .godot/ and class cache
$G --headless --path . -s tests/run_tests.gd        # core loop
$G --headless --path . -s tests/story_test.gd       # story director
$G --headless --path . -s tests/villagers_test.gd   # villagers, schedules, gossip
$G --headless --path . -s tests/areas_test.gd       # areas, camera, town
$G --headless --path . -s tests/movement_test.gd    # 8-direction walking, sliding, touch D-pad
python3 tests/fake_llm_server.py 18080 &            # fake OpenAI-compatible model
$G --headless --path . -s tests/ai_wiring_test.gd
$G --headless --path . -s tests/story_ai_test.gd
python3 tests/fake_release_server.py 18090 ../builtin-ai/fixtures &   # built-in AI download/start
$G --headless --path . -s tests/builtin_ai_test.gd
```
Each suite prints PASS/FAIL lines and ends with `ALL PASSED` (or the expected output for the AI ones).
Feature suites: `skills_test.gd` (levels, SP, perks, skills screen), `roll_test.gd` (chibi sheets + dodge roll), `seasons_test.gd`, `wood_test.gd`, `fishing_test.gd`, and `integration_test.gd`
(the features together: tool keys, winter, gifts, story facts). Run the integration suite after every merge.

Debug tools: `tests/debug_test.gd` (console commands and the debug room). Pacing simulator: `tests/sim.gd`, see DEBUG.md.

Known flake: random rain can make "dry crop does not grow" fail occasionally.

## Screenshots
`xvfb-run -a $G --path . --resolution 960x672 -s tests/screenshot.gd -- out.png 22` starts a fresh game on
day 22 (winter) and saves a screenshot. Leave the day out for day 1. Add an area and a tile to stand on: `-- out.png 1 town 24 20`. Look at one after any visual change.

## Rebuilding the zip
From `demo/`: `rm farm-godot.zip && zip -qr farm-godot.zip farm-godot -x 'farm-godot/.godot/*'`.
