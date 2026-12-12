class_name GoreStats
extends Node
## ACH-1: a cosmetic per-run tally of "litres of blood spilled" and gibs.
##
## Lives nowhere in a scene: whoever owns the run (MR.INDIA's results screen)
## adds one child instance while the run is live, then reads summary() when it
## ends. It only listens to EventBus facts and never writes gameplay state,
## never touches the gameplay RNG and never emits signals of its own.
##
## The gore gate is shared with the VFX layer: GoreSystem.active(). Outside
## the blood level (or with gore switched off) kills add nothing, so the
## results screen can show a flat zero without special-casing levels.

## Every number here is cosmetic flavour; none of it feeds gameplay.
const LITRES_PER_ENEMY := 0.35
const LITRES_PER_BOSS := 9.0
const GIBS_PER_ENEMY := 3
const GIBS_PER_BOSS := 40
## Litres are snapped to this many decimals so the summary reads cleanly and
## two identical event streams always produce byte-identical output.
const LITRE_DECIMALS := 2

var _blood_litres := 0.0
var _gibs := 0


func _ready() -> void:
	reset()
	EventBus.enemy_destroyed.connect(_on_enemy_destroyed)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.run_started.connect(_on_run_started)


## Drops every tally back to zero. Called for each fresh run.
func reset() -> void:
	_blood_litres = 0.0
	_gibs = 0


## Snapshot for the results screen. Keys are stable: blood_litres, gibs.
func summary() -> Dictionary:
	return {"blood_litres": _blood_litres, "gibs": _gibs}


func _on_run_started(_run_seed: int) -> void:
	reset()


func _on_enemy_destroyed(_enemy_id: StringName, _position: Vector2, _points: int) -> void:
	if not GoreSystem.active():
		return
	_add(LITRES_PER_ENEMY, GIBS_PER_ENEMY)


## Bosses also emit enemy_destroyed in the normal kill path, so this is the
## extra boss-sized splash on top of the shared enemy kill, not a replacement.
func _on_boss_defeated(_boss_name: String, _position: Vector2) -> void:
	if not GoreSystem.active():
		return
	_add(LITRES_PER_BOSS, GIBS_PER_BOSS)


func _add(litres: float, gibs: int) -> void:
	_blood_litres = snappedf(_blood_litres + litres, pow(10.0, -LITRE_DECIMALS))
	_gibs += gibs
