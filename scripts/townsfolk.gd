## The cast villagers in the world (everyone in cast.gd): their sprites, their
## daily schedules, gossip as they meet, and talking to them.
## Juniper is still handled by main.gd; this node handles everyone else the same way.
## Villagers live in map areas (farm, town): each one walks to the exit and crosses over
## when their next spot is in another area, even while the player is somewhere else.
extends Node

const OPPOSITE := {"up": "down", "down": "up", "left": "right", "right": "left"}

var main: Node2D
var walkers := {}   # id -> Walker
var brains := {}    # id -> VillagerBrain
var areas := {}     # id -> the area the villager is in now
var talking := ""   # id of the villager in the open dialog, or ""
var _wander := {}
var _last_hour := -1


func setup(m: Node2D) -> void:
	main = m
	for id in Cast.ids():
		var v: Dictionary = Cast.FOLK[id]
		var w := Walker.new()
		w.step_time = v["step_time"]
		w.setup(load(v["sheet"]), Vector2i(v["start"][0], v["start"][1]))
		w.name = v["name"]
		main.entities.add_child(w)
		walkers[id] = w
		var b := VillagerBrain.new()
		b.profile = load(v["profile"])
		b.backend = main.backend
		w.add_child(b)
		brains[id] = b
		_wander[id] = randf_range(0.2, 1.5)
	reset_positions()


## Morning (or new game): everyone back to where their day starts.
func reset_positions() -> void:
	for id in walkers:
		var spot: String = Cast.spot_at(id, Game.minute)
		var w: Walker = walkers[id]
		var s: Array = Cast.FOLK[id]["start"]
		var start := Vector2i(s[0], s[1])
		areas[id] = Cast.spot_area(spot)
		w.place(start if _in_spot(start, spot) else _spot_tiles(spot)[0])
		brains[id].end_conversation()
	_last_hour = Game.minute / 60
	area_changed()


## The player changed area (or villagers did): show only who is in the same area.
func area_changed() -> void:
	var out := Game.npc_out()
	for id in walkers:
		walkers[id].visible = out and here(id)
	_update_blockers()


## Is the villager in the area the player is in?
func here(id: String) -> bool:
	return areas.get(id, "farm") == main.world.area


func villager_at(c: Vector2i) -> String:
	if not Game.npc_out():
		return ""
	for id in walkers:
		if here(id) and walkers[id].tile == c:
			return id
	return ""


func _process(delta: float) -> void:
	var out := Game.npc_out()
	for id in walkers:
		var w: Walker = walkers[id]
		w.visible = out and here(id)
		w.bubble = out and Game.folk[id]["talked_day"] != Game.day
	_update_blockers()
	if Game.paused or Game.over or not out:
		return
	var hour := Game.minute / 60
	if hour != _last_hour:
		_last_hour = hour
		if Gossip.spread_now(Game.minute) > 0:
			_show_gossip_bubbles()
	for id in walkers:
		_wander[id] -= delta
		var w: Walker = walkers[id]
		if w.is_moving() or _wander[id] > 0.0:
			continue
		var spot: String = Cast.spot_at(id, Game.minute)
		if areas[id] != Cast.spot_area(spot):
			_wander[id] = 0.0
			_step_to_area(id, Cast.spot_area(spot))
		elif _in_spot(w.tile, spot):
			_wander[id] = randf_range(1.5, 4.0)
			var d: String = ["up", "down", "left", "right"].pick_random()
			w.try_move(d, func(c: Vector2i) -> bool: return not _in_spot(c, spot) or _blocked_for(id, c))
		else:
			_wander[id] = 0.0
			_step_toward(id, spot)
		_update_blockers()


## One step along the shortest path to the spot (going around people).
func _step_toward(id: String, spot: String) -> void:
	var w: Walker = walkers[id]
	var goal := Vector2i(-1, -1)
	var best := 9999
	for t in _spot_tiles(spot):
		var dist := absi(t.x - w.tile.x) + absi(t.y - w.tile.y)
		if dist < best and not _blocked_for(id, t):
			best = dist
			goal = t
	if goal.x < 0:
		return
	var path := _find_path(id, w.tile, goal)
	if path.is_empty():
		_wander[id] = 0.8  # someone is in the way; try again soon
		return
	w.face_toward(path[0])
	w.try_move(w.dir, func(c: Vector2i) -> bool: return _blocked_for(id, c))


## Walk toward the exit to another area; standing on it crosses over.
func _step_to_area(id: String, to: String) -> void:
	var w: Walker = walkers[id]
	var a: String = areas[id]
	var ex := Areas.exit_to(a, to)
	if w.tile == ex:
		var e: Array = Areas.exit_at(a, ex)
		if _blocked_in(id, to, e[1]):
			_wander[id] = 0.5
			return
		areas[id] = to
		w.place(e[1], e[2])
		w.visible = Game.npc_out() and here(id)
		return
	var path := _find_path(id, w.tile, ex)
	if path.is_empty():
		_wander[id] = 0.8
		return
	w.face_toward(path[0])
	w.try_move(w.dir, func(c: Vector2i) -> bool: return _blocked_for(id, c))


func _blocked_for(id: String, c: Vector2i) -> bool:
	return _blocked_in(id, areas.get(id, "farm"), c)


func _blocked_in(id: String, a: String, c: Vector2i) -> bool:
	var t: String = main.world.tile_in(a, c)
	if main.world.SOLID.contains(t) or t == "f":
		return true
	if a == main.world.area and main.player.occupies(c):
		return true
	if a == "farm" and Game.npc_out() and c == main.juniper.tile:
		return true
	for other in walkers:
		if other != id and areas.get(other, "farm") == a and walkers[other].tile == c:
			return true
	return false


func _find_path(id: String, from: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var prev := {from: from}
	var q: Array[Vector2i] = [from]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == goal:
			while c != from:
				out.push_front(c)
				c = prev[c]
			return out
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + d
			if not prev.has(n) and not _blocked_for(id, n):
				prev[n] = c
				q.append(n)
	return out


static func _in_spot(c: Vector2i, spot: String) -> bool:
	var b: Array = Cast.SPOTS[spot]["box"]
	return c.x >= b[0] and c.x <= b[2] and c.y >= b[1] and c.y <= b[3]


static func _spot_tiles(spot: String) -> Array[Vector2i]:
	var b: Array = Cast.SPOTS[spot]["box"]
	var out: Array[Vector2i] = []
	for y in range(b[1], b[3] + 1):
		for x in range(b[0], b[2] + 1):
			out.append(Vector2i(x, y))
	return out


func _update_blockers() -> void:
	var bl := {}
	if Game.npc_out():
		for id in walkers:
			if here(id):
				bl[walkers[id].tile] = true
	main.world.blockers = bl


func _show_gossip_bubbles() -> void:
	for p in Gossip.pairs_at(Game.minute):
		for id in p:
			if walkers.has(id):
				walkers[id].chat_time = 3.0
			elif id == "juniper":
				main.juniper.chat_time = 3.0


# ---------- talking ----------

func _ctx(id: String) -> Dictionary:
	var spot: String = Cast.spot_at(id, Game.minute)
	return {"day": Game.day, "season": Game.season_name(), "time_of_day": Game.time_of_day(),
		"weather": Game.weather_word(), "location": Cast.SPOTS[spot]["name"],
		"player_name": Game.PLAYER_NAME, "town_name": "Willowbrook"}.merged(SpeechSkill.ai_ctx(id))


## Ask the model for a line; the scripted line is used if the AI is off or fails.
func _ai_line(id: String, prompt: String, fallback: String) -> String:
	if not main.ai_ok:
		return fallback
	var brain: VillagerBrain = brains[id]
	brain.memory = Game.folk_memory[id]
	main.hud.set_thinking(true)
	var r: Dictionary = await brain.say(prompt, _ctx(id))
	main.hud.set_thinking(false)
	Game.changed.emit()
	if r.get("source", "") == "model":
		return r["line"]
	return fallback


func talk(id: String) -> void:
	Game.notify("talked", {"who": id})
	talking = id
	var w: Walker = walkers[id]
	w.dir = OPPOSITE[main.player.dir]
	var n: Dictionary = Game.folk[id]
	var met: bool = n["met"]
	if n["talked_day"] != Game.day:
		n["talked_day"] = Game.day
		Game.befriend_id(id, SpeechSkill.talk_friend(4))
		SpeechSkill.on_talk(id)
	var line := FolkLines.greet(id)
	_menu(id, line)
	if met and main.ai_ok:
		var hint := ""
		if line != Cast.FOLK[id]["greet"][Game.day % Cast.FOLK[id]["greet"].size()]:
			hint = " You were going to say: \"%s\" Say something like that, in your own words." % line
		_menu(id, await _ai_line(id, "[EVENT] %s walks up to say hello. Greet them in one or two sentences; you may mention something you remember or heard.%s" % [Game.PLAYER_NAME, hint], line))


func _menu(id: String, text: String) -> void:
	if talking != id:
		return
	var ch := []
	ch.append({"label": "Chat", "fn": func(): _on_chat(id)})
	var crops := Game.giftable(Cast.FOLK[id]["gifts"])  # crops, wood, and fish if they have a "fish" reaction
	if not crops.is_empty() and SpeechSkill.can_gift(Game.folk[id]):
		ch.append({"label": "Give a gift", "fn": func(): _gift_menu(id, crops)})
	ch.append_array(Hooks.talk_choices(id))  # feature systems (quests...)
	ch.append({"label": "Goodbye", "esc": true, "fn": func():
		brains[id].end_conversation()
		talking = ""
		main.hud.close_dialog()})
	main.hud.show_dialog({"npc": true, "who": id, "text": text, "choices": ch, "input": main.ai_ok})


func _on_chat(id: String) -> void:
	SpeechSkill.on_chat(id)
	var line := FolkLines.chat(id)
	if not main.ai_ok:
		_menu(id, line)
		return
	_menu(id, await _ai_line(id, "[EVENT] %s wants to chat for a minute. Make small talk about your day, the town, the other villagers, or something you remember." % Game.PLAYER_NAME, line))


func _gift_menu(id: String, crops: Array) -> void:
	var ch := []
	for k in crops:
		ch.append({"label": SpeechSkill.gift_label(k, Cast.FOLK[id]["gifts"]), "fn": func(): _give(id, k)})
	ch.append({"label": "Never mind", "esc": true, "fn": func(): _menu(id, "Hm?")})
	main.hud.show_dialog({"npc": true, "who": id, "text": "What do you want to give %s?" % Cast.display_name(id), "choices": ch})


func _give(id: String, item: String) -> void:
	Game.notify("gift", {"who": id, "item": item})
	var scripted := FolkLines.gift(id, item)
	var fact: String = Game.folk[id]["log"][0]["text"]
	_menu(id, scripted)
	if main.ai_ok:
		_menu(id, await _ai_line(id, "[EVENT] %s React to this in character." % fact, scripted))


func on_player_said(text: String) -> void:
	var id := talking
	if id == "" or not main.ai_ok or brains[id].busy:
		return
	SpeechSkill.on_typed(id)
	_menu(id, "[i]You: %s[/i]" % text.replace("[", "[lb]"))
	_menu(id, await _ai_line(id, text, "Hm? Sorry, I was miles away. Say that again?"))
