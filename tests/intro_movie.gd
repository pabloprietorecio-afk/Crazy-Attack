extends Node
## Graba la intro sola: godot --write-movie out.avi --fixed-fps 30 res://tests/intro_movie.tscn
func _ready() -> void:
	var sfx := Sfx.new()
	add_child(sfx)
	var it := Intro.new()
	it.finished.connect(func() -> void: get_tree().quit())
	add_child(it)
