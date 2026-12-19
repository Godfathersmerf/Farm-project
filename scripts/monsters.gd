## Monsters in the forest and the Old Mine: who spawns where, how they move, bumping the player,
## and being hit. Simple on purpose: the combat-tree work can deepen it (hearts, more foes, drops).
##
## main.gd makes one Monsters node and calls area_changed() whenever the area changes and
## try_hit() from act() (Use). Monsters live only while you're in their area; leaving and coming
## back spawns a fresh set. Getting bumped costs energy; at 0 energy you black out and wake at
## the mine entrance having dropped some of your finds.
##
## Combat hooks: CombatSkill.on_hit / on_defeat / on_hurt / on_dodge, Combat.roll_damage for damage.
class_name Monsters
extends Node2D

## hp: hits to take. speed: px per second. dmg: energy a bump costs. sight: tiles at which it chases.
## drop: [item, chance]. fly: bats flutter about. hide: looks like a rock until you come close.
const KINDS := {
	"slime": {"name": "Slime", "sheet": "slime", "hp": 20, "speed": 20.0, "dmg": 6, "sight": 5, "drop": ["jelly", 0.6]},
	"blue_slime": {"name": "Blue Slime", "sheet": "blue_slime", "hp": 34, "speed": 24.0, "dmg": 8, "sight": 6, "drop": ["jelly", 0.8]},
	"bat": {"name": "Cave Bat", "sheet": "bat", "hp": 14, "speed": 38.0, "dmg": 5, "sight": 7, "fly": true, "drop": ["scrap", 0.3]},
	"crab": {"name": "Rock Crab", "sheet": "crab", "hp": 40, "speed": 28.0, "dmg": 10, "sight": 2, "hide": true, "drop": ["copper", 0.7]},
	"king_slime": {"name": "Slime King", "sheet": "blue_slime", "hp": 120, "speed": 18.0, "dmg": 12, "sight": 8, "boss": true,
		"scale": 2.0, "drop": ["amethyst", 1.0]},
	# Put in the world by bounties.gd: crows on the farm (drop nothing), Old Gloop on the forest path (named bounty).
	"crow": {"name": "Crow", "sheet": "../bounties/crow", "hp": 10, "speed": 34.0, "dmg": 3, "sight": 5, "fly": true, "drop": ["jelly", 0.0]},
	"gloop": {"name": "Old Gloop", "sheet": "slime", "hp": 90, "speed": 16.0, "dmg": 10, "sight": 6, "boss": true,
		"scale": 1.7, "drop": ["fossil", 1.0]},
}

## What spawns in each area: [kind, how many]. More appear over time, up to CAP.
const SPAWNS := {
	"forest": [["slime", 3]],
	"cave1": [["slime", 4]],
	"cave2": [["slime", 3], ["bat", 2]],
	"cave3": [["blue_slime", 3], ["bat", 2], ["crab", 2]],
	"cave4": [["blue_slime", 3], ["bat", 3], ["crab", 3]],
	"cave5": [["blue_slime", 3], ["crab", 3], ["king_slime", 1]],
}
const RESPAWN := 25.0      # real seconds between top-ups while you're in the area
const HURT_GRACE := 1.0    # seconds you can't be bumped again after a bump
const T := 16

var main: Node  # main.gd
var list: Array = []  # each: {"kind", "node": Sprite2D, "pos": Vector2 (feet, art px), "hp", "dir", "t", "awake", "flash"}
var area := ""
var _grace := 0.0
var _respawn := RESPAWN
var _dodged := {}
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()


func area_changed(a: String) -> void:
	clear()
	area = a
	_respawn = RESPAWN
	for s in SPAWNS.get(a, []):
		for i in s[1]:
			spawn(s[0])


func clear() -> void:
	for m in list:
		m["node"].queue_free()
	list.clear()


func cap() -> int:
	var n := 0
	for s in SPAWNS.get(area, []):
		n += int(s[1])
	return n


## Put one monster on a random free floor tile away from the player. Returns it ({} if no room).
func spawn(kind: String, at := Vector2i(-1, -1)) -> Dictionary:
	if at.x < 0:
		at = _free_tile()
		if at.x < 0:
			return {}
	var k: Dictionary = KINDS[kind]
	var sp := Sprite2D.new()
	sp.texture = load("res://art/cave/%s.png" % k["sheet"])
	sp.hframes = 2
	sp.scale = Vector2.ONE * float(k.get("scale", 1.0))
	sp.offset = Vector2(0, -8)
	main.entities.add_child(sp)
	var m := {"kind": kind, "node": sp, "pos": Vector2(at) * T + Vector2(8, 12), "hp": int(k["hp"]),
		"dir": Vector2.ZERO, "t": 0.0, "awake": not k.get("hide", false), "flash": 0.0}
	list.append(m)
	_place(m)
	return m


func _free_tile() -> Vector2i:
	var s := Areas.size_of(area)
	for i in 60:
		var c := Vector2i(rng.randi_range(1, s.x - 2), rng.randi_range(1, s.y - 2))
		if main.world.is_blocked(c) or not Areas.exit_at(area, c).is_empty():
			continue
		if not ".,p".contains(main.world.tile(c)):
			continue
		if Vector2(c).distance_to(Vector2(main.player.tile)) < 6:
			continue
		return c
	return Vector2i(-1, -1)


func _place(m: Dictionary) -> void:
	var sp: Sprite2D = m["node"]
	sp.position = m["pos"].round()
	sp.modulate = Color(1, 0.5, 0.5) if m["flash"] > 0.0 else Color.WHITE


func _player_feet() -> Vector2:
	return main.player.px + Vector2(8, 13)


func _process(delta: float) -> void:
	if list.is_empty() and SPAWNS.get(area, []).is_empty():
		return
	if Game.paused or Game.over or main._switching or main.fishing_game.active or main.hud.is_open():
		return
	_grace = maxf(0.0, _grace - delta)
	_respawn -= delta
	if _respawn <= 0.0:
		_respawn = RESPAWN
		if list.size() < cap():
			var kinds: Array = SPAWNS[area].filter(func(s): return not KINDS[s[0]].get("boss", false))
			if not kinds.is_empty():
				spawn(kinds[rng.randi_range(0, kinds.size() - 1)][0])
	var feet := _player_feet()
	for m in list.duplicate():
		step(m, delta, feet)


## Move one monster for one frame and check if it bumps the player.
func step(m: Dictionary, delta: float, feet: Vector2) -> void:
	var k: Dictionary = KINDS[m["kind"]]
	m["t"] += delta
	m["flash"] = maxf(0.0, m["flash"] - delta)
	var d: float = m["pos"].distance_to(feet)
	if not m["awake"]:
		if d < float(k["sight"]) * T:
			m["awake"] = true
		else:
			m["node"].frame = 0
			_place(m)
			return
	var v := Vector2.ZERO
	if d < float(k["sight"]) * T:
		v = (feet - m["pos"]).normalized()
		if k.get("fly", false):
			v = v.rotated(sin(m["t"] * 5.0) * 0.8)
	else:
		if m["t"] > 1.5 or m["dir"] == Vector2.ZERO:
			m["t"] = 0.0
			m["dir"] = Vector2.from_angle(rng.randf() * TAU) if rng.randf() < 0.7 else Vector2.ZERO
		v = m["dir"] * 0.5
	_move(m, v * float(k["speed"]) * delta)
	m["node"].frame = int(m["t"] * (8.0 if k.get("fly", false) else 3.0)) % 2
	_place(m)
	var reach := 10.0 * float(k.get("scale", 1.0))
	if m["pos"].distance_to(_player_feet()) < reach:
		bump(m)


func _move(m: Dictionary, step: Vector2) -> void:
	for axis in 2:
		var n: Vector2 = m["pos"]
		n[axis] += step[axis]
		var c := Vector2i(floori(n.x / T), floori(n.y / T))
		if not main.world.is_solid(c):
			m["pos"] = n


## A monster touched the player: a roll dodges it, otherwise it costs energy.
func bump(m: Dictionary) -> void:
	var k: Dictionary = KINDS[m["kind"]]
	if main.player.is_rolling():
		var id: int = m["node"].get_instance_id()
		if not _dodged.has(id):
			_dodged[id] = true
			CombatSkill.on_dodge(false)
		return
	_dodged.clear()
	if _grace > 0.0:
		return
	_grace = HURT_GRACE
	var h: Dictionary = CombatSkill.on_hurt(float(k["dmg"]), float(Game.energy))
	var dmg := int(round(float(h.get("damage", k["dmg"]))))
	Game.energy = maxi(0, Game.energy - dmg)
	Game.changed.emit()
	Combat.popup(main.entities, main.player.position + Vector2(8, 0), "-%d" % dmg, Color("#ff7a6a"))
	var away: Vector2 = (_player_feet() - m["pos"]).normalized() * 10.0
	main.player._slide(away, main.world.is_blocked)
	if Game.energy <= 0:
		knocked_out()


## Out of energy in a fight: wake at the mine entrance an hour later with a little energy,
## having dropped some of what you found.
func knocked_out() -> void:
	var lost: PackedStringArray = []
	for id in Mine.ITEMS:
		var q := int(Game.inv.get(id, 0))
		if q > 0:
			var drop := ceili(q / 2.0)
			Game.inv[id] = q - drop
			lost.append("%d %s" % [drop, String(Game.GOODS[id]["name"]).to_lower()])
	Game.energy = 15
	Game.minute = mini(Game.minute + 60, Game.PASS_OUT_MINUTE - 10)
	main.go_to_area("forest", Vector2i(20, 4))
	Game.remember_for("bram", "%s got knocked out by monsters in the Old Mine and woke up at the entrance." % Game.PLAYER_NAME, "knockout")
	main.hud.show_dialog({"title": "You blacked out...", "center": true,
		"text": "You wake up at the mine entrance an hour later." + (" You dropped " + ", ".join(lost) + "." if not lost.is_empty() else ""),
		"choices": [{"label": "Ouch", "fn": main.hud.close_dialog, "esc": true}]})


## The monster on (or right next to the middle of) tile c, or {}.
func at_tile(c: Vector2i) -> Dictionary:
	var centre := Vector2(c) * T + Vector2(8, 10)
	var best := {}
	var bd := 14.0
	for m in list:
		var r := 12.0 * float(KINDS[m["kind"]].get("scale", 1.0))
		var d: float = m["pos"].distance_to(centre)
		if d < maxf(bd, r):
			best = m
			bd = d
	return best


## Use (E / tap) facing a monster: swing whatever you're holding at it. Returns true if a monster was there.
func try_hit(c: Vector2i, tool_id: String) -> bool:
	var m := at_tile(c)
	if m.is_empty():
		return false
	var cost := CombatSkill.swing_energy()
	if cost > 0 and not Game.spend(cost):
		return true
	var base: float = {"pick": 10.0, "axe": 12.0}.get(tool_id, 6.0)
	var r: Dictionary = Combat.roll_damage(base, rng)
	hit(m, int(r["damage"]), r["crit"], r["finisher"])
	return true


func hit(m: Dictionary, dmg: int, crit := false, finisher := false) -> void:
	var k: Dictionary = KINDS[m["kind"]]
	m["hp"] = int(m["hp"]) - dmg
	m["flash"] = 0.15
	m["awake"] = true
	CombatSkill.on_hit(m["kind"], crit, finisher)
	Combat.popup(main.entities, m["node"].position, str(dmg) + ("!" if crit else ""), Color("#ffd35a") if crit else Color.WHITE)
	var back: Vector2 = (m["pos"] - _player_feet()).normalized() * 8.0
	_move(m, back)
	_place(m)
	if int(m["hp"]) <= 0:
		defeat(m)


func defeat(m: Dictionary) -> void:
	var k: Dictionary = KINDS[m["kind"]]
	list.erase(m)
	m["node"].queue_free()
	var res: Dictionary = CombatSkill.on_defeat(m["kind"], k.get("boss", false))
	Game.notify("monster_defeated", {"kind": m["kind"], "area": area, "boss": k.get("boss", false)})
	var heal := int(round(float(res.get("heal", 0.0)) * 10.0))
	if heal > 0:
		Game.energy = mini(Game.max_energy, Game.energy + heal)
	var drop: Array = k["drop"]
	var msg := "You beat the %s!" % k["name"]
	if rng.randf() < float(drop[1]):
		Mine.give(drop[0], 1)
		msg += " It dropped %s." % Game.GOODS[drop[0]]["gift"]
	if m["kind"] == "king_slime":
		Game.remember_for("bram", "%s beat the Slime King on the bottom floor of the Old Mine." % Game.PLAYER_NAME, "boss")
		Gossip.start("bram", "%s beat the Slime King deep in the Old Mine" % Game.PLAYER_NAME, "you beat the Slime King")
	Game.changed.emit()
	main.hud.toast(msg)
