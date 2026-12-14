extends SceneTree

# Aislar el reloj de ataque sin variar la formación ni consumir aleatorios de la escena.
class Game extends Node:
	var difficulty := 0
	var level := 15
	const DIFF := [{"ball_cd":1.62}]
	func _dl() -> int:
		return 0

class Trial extends Titan:
	func _start_crack() -> void:
		pass

func _initialize() -> void:
	var game := Game.new()
	for level in [5,10,15]:
		game.level = level
		for difficulty in 4:
			game.difficulty = difficulty
			var titan := Trial.new(game,Titan.kind_for(level))
			for seconds in [0.0,44.9,45.0,90.0]:
				titan.ft = seconds
				titan.att_n = 0
				seed(104)
				var expected := 1.62 * randf_range(0.85,1.15)
				if difficulty==1 and level==5:
					expected *= 0.90
				elif difficulty!=2 or seconds>=45:
					expected *= 1.15
				seed(104)
				titan._next_attack()
				if not is_equal_approx(titan.att_cd,expected):
					push_error("Ritmo incorrecto: %d / %d / %.1f" % [level,difficulty,seconds])
					quit(1)
					return
	game.free()
	print("Ritmo de titanes: 48 casos OK")
	quit()
