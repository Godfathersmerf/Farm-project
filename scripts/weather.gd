## Rain streaks drawn over the world on rainy days.
extends Node2D

var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if not Game.rain or Mine.is_cave(Mine.here):
		return  # no rain underground
	if Game.season() == "winter":  # snow instead of rain
		var so := _t * 18.0
		for i in 90:
			var sx := fmod(i * 53 + so * (0.6 + (i % 3) * 0.2) + sin(_t * 1.5 + i) * 6.0, 320.0)
			var sy := fmod(i * 97 + so * (1.0 + (i % 4) * 0.25), 224.0)
			draw_rect(Rect2(sx, sy, 1 + i % 2, 1 + i % 2), Color(1, 1, 1, 0.85))
		return
	var o := _t * 80.0
	var col := Color(0.75, 0.84, 1.0, 0.55)
	for i in 70:
		var x := fmod(i * 53 + o, 320.0)
		var y := fmod(i * 97 + o * 2.2, 224.0)
		draw_rect(Rect2(x, y, 1, 4), col)
