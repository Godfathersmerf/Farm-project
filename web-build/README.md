# Browser build of the Godot farm demo

Artifact: https://claude.ai/artifact/Sz32cVWQksckqTsNPY5pVz (built 2026-12-17 from demo/farm-godot; game pack refreshed 2026-12-18 23:32 UTC with chibi characters + dodge roll, and ~23:50 UTC with levels + the four skill trees).

- site/ = what was published. Godot 4.5.1 Web export, nothreads template (no COOP/COEP headers needed).
- The artifact host caps files at 32 MiB and won't serve .pck, so index.wasm is gzipped+base64 in
  engine_wasm.js and index.pck is base64 in game_pck.js; a fetch shim in index.html hands them to the engine.
  ensureCrossOriginIsolationHeaders set to false. Portrait phones get a "turn sideways" overlay.
- source-changes/export_presets.cfg = the Web export preset (copy into the project before exporting).
  Touch controls (scripts/touch_controls.gd: 8-way D-pad, Use, Tool, Memory) are in demo/farm-godot since 2026-12-17 19:50.

Quick rebuild (game changes only, same Godot 4.5.1 engine): copy farm-godot to temp, add export_presets.cfg,
`godot --headless --path farm --import`, then `godot --headless --path farm --export-pack Web ../index.pck`
(needs no export templates), base64 it into game_pck.js as `window.GODOT_PCK_B64="..."`, and update
"index.pck" in fileSizes in index.html. engine_wasm.js and index.js stay as they are.

Full rebuild: copy farm-godot to temp, add export_presets.cfg, install web_nothreads_release.zip into
~/.local/share/godot/export_templates/4.5.1.stable/, `godot --headless --path farm --export-release Web ../web/index.html`,
then redo the base64 packing (see index.html shim).
