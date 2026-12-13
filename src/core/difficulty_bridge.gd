class_name DifficultyBridge
extends RefCounted
## One DifficultyDirector for a run. Off unless accessibility asks for
## dynamic difficulty, and a steady-difficulty lock forces the identity
## multipliers even then. Spawn rate, bullet speed and drop bonus are read
## by the stage director, emitters and drop tables.

var director := DifficultyDirector.new()


func configure(dynamic_difficulty: bool, steady_difficulty: bool) -> void:
	director.enabled = dynamic_difficulty and not steady_difficulty


func begin_sector() -> void:
	var enabled := director.enabled
	director = DifficultyDirector.new()
	director.enabled = enabled


func tick(dt: float) -> void:
	director.tick(dt)


func note_kill() -> void:
	director.on_kill()


func note_grazes(count: int) -> void:
	var left := count
	while left > 0:
		director.on_graze()
		left -= 1


func note_damage() -> void:
	director.on_damage_taken()


func note_death() -> void:
	director.on_death()


func spawn_rate() -> float:
	return director.spawn_rate_mult()


func bullet_speed() -> float:
	return director.bullet_speed_mult()


func drop_bonus() -> float:
	return director.drop_bonus()
