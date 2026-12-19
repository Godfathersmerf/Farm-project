## Smithing's drawing (added by Smithing.attach under the world): sprinklers on the farm field, and the
## town forge's fire (its sprite frame: 0 cold, 1 and 2 lit, flickering). Rules live in smithing.gd.
extends Node2D

var main: Node
var _tex: Texture2D
var _t := 0.0
var _area := ""


func _ready() -> void:
	_tex = load("res://art/smithing/sprinkler.png")
	get_node("/root/Game").changed.connect(queue_redraw)


func _process(delta: float) -> void:
	_t += delta
	var area: String = main.world.area
	if area != _area:
		_area = area
		queue_redraw()
	if area == "town":
		_light_forge()


func _light_forge() -> void:
	var objs: Array = Areas.OBJECTS["town"]
	var props: Array = main.world._props
	var lit := Smithing.forge_lit()
	for i in mini(objs.size(), props.size()):
		if objs[i][0] == "forge":
			props[i].frame = (1 + int(_t / 0.35) % 2) if lit else 0


func _draw() -> void:
	if main == null or main.world.area != "farm":
		return
	for k in Smithing.sprinklers():
		var p := String(k).split(",")
		draw_texture(_tex, Vector2(int(p[0]) * Smithing.T, int(p[1]) * Smithing.T))
