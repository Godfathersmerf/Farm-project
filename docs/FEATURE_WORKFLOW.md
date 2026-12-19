# Building a feature in a parallel thread

Several AI threads build features at once; one thread merges them into `demo/farm-godot/`.

1. Copy `demo/farm-godot/` to your own work folder. Never edit the shared copy directly.
2. Build and test there. Add a `tests/<feature>_test.gd` suite that prints PASS/FAIL and `ALL PASSED`.
3. Hand off in `demo/features/<name>/`:
   - `<name>.patch`: unified diff against the farm-godot you started from (`diff -ruN` or `git diff`), run from inside the project.
   - `MERGE.md`: base timestamp, files touched, hand-merge notes for shared hot spots, tests to run.
   - `NOTES.md`: what you built, design choices, known issues, what you'd do next.
4. Keep edits to shared hot spots small and additive: `game.gd` (state, `new_game`, `save_game`, `load_game`, `end_day`),
   `main.gd` (`act`, `_use_object`, `_unhandled_input`), `hud.gd` (hotbar), `areas.gd` (maps). Prefer a new script
   (e.g. `scripts/fishing.gd`) called from one line in the hot spot.
5. New save fields: read with `d.get("key", default)` so older saves load.
6. New facts for villagers: use `Game.remember_for(id, text, kind)` and `Gossip.start(...)` so the AI and scripted lines see them.

## Lessons from the wood / fishing / seasons round (see the post-mortem)

- Before parallel work, the integrator adds any shared list the features will need (tools, items, gifts) so each
  feature is a data entry plus its own file. Ask "which of these hot spots will two features both touch?"
- Make patches from a throwaway git repo: commit a fresh copy of the base, copy your feature over, then
  `git add -A && git diff --cached --binary > feature.patch`. Leave out `.godot/`, `*.import` and new `.uid`
  files for files you didn't add. Check it with `git apply --check` on a fresh copy.
- After merging, run every suite **and** `tests/integration_test.gd`, and take a screenshot in each season.
- When you rely on another feature's code (like `Game.season()`), write a test that uses it for real, so a later
  change of shape (property to function) fails loudly instead of silently.

## GDScript gotchas we hit

- A `class_name` script or a `-s` test script can't name an autoload (`Game`, `Story`) at compile time.
  Use `get_node("/root/Game")` / `root.get_node("Game")`, or `load()` for classes in tests.
- `CONST_A + CONST_B` is folded into one shared constant array; appending to the result grows it every call.
  `duplicate()` first.
- Lambdas capture variables by value: assigning to an outer variable inside one does nothing. Mutate a dictionary.
- `var x := node.method()` fails to parse when `node` is untyped. Write `var x: int = node.method()`.
- Random rain makes growth tests flaky: set `Game.rain` explicitly in tests.
