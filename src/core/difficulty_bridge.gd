class_name DifficultyBridge
extends RefCounted
## One DifficultyDirector for a run, plus the player-facing DifficultyLevel.
## The director is off unless accessibility asks for dynamic difficulty, and
## a steady-difficulty lock forces the director's identity multipliers even
## then. The level defaults to NORMAL, which leaves every scale at 1 (and
## every bonus at 0) so a run matches the director on its own.
##
## Spawn rate, bullet speed and drop bonus are read by the stage director,
## emitters and drop tables. Fire rate, damage taken, invulnerability and
## the telegraph bias are read the same way.

var director := DifficultyDirector.new()
var level: int = DifficultyLevel.Id.NORMAL


func configure(dynamic_difficulty: bool, steady_difficulty: bool) -> void:
	director.enabled = dynamic_difficulty and not steady_difficulty


func set_level(id: int) -> void:
	level = DifficultyLevel.clamp_id(id)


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
	var base := director.spawn_rate_mult()
	var scale := DifficultyLevel.fire_rate(level)
	if scale == 1.0:
		return base
	return base * scale


func bullet_speed() -> float:
	var base := director.bullet_speed_mult()
	var scale := DifficultyLevel.bullet_speed(level)
	if scale == 1.0:
		return base
	return base * scale


func drop_bonus() -> float:
	return director.drop_bonus()


func fire_rate() -> float:
	return DifficultyLevel.fire_rate(level)


func damage_taken() -> float:
	return DifficultyLevel.damage_taken(level)


func invuln_scale() -> float:
	return DifficultyLevel.invuln_scale(level)


func telegraph_bias() -> float:
	return DifficultyLevel.telegraph_bias(level)


func telegraph_scale() -> float:
	return DifficultyLevel.telegraph_scale(level)
