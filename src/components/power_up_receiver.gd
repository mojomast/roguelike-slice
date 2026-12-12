class_name PowerUpReceiver
extends Node
## Gives an entity a Gradius power bar: capsules advance the cursor,
## activating buys the highlighted slot. Broadcasts every change on the
## EventBus so the HUD never needs a reference to the player.

## Emitted when the overflow rule banks a capsule as points instead of
## advancing the cursor. GameWorld routes it to the run's ScoreKeeper.
signal overflow_scored(points: int)

var bar: PowerBar


func setup(layout: PowerBarDef, rules: RuleSet) -> void:
	bar = PowerBar.new(layout, rules)
	announce()


func set_rules(rules: RuleSet) -> void:
	bar.rules = rules
	announce()


func collect(step: int = 1) -> void:
	var overflow := bar.collect(step)
	if overflow > 0:
		overflow_scored.emit(overflow)
		EventBus.overflow_scored.emit(overflow, _world_position())
	announce()


func _world_position() -> Vector2:
	if owner is Node2D:
		return (owner as Node2D).global_position
	var parent := get_parent()
	if parent is Node2D:
		return (parent as Node2D).global_position
	return Vector2.ZERO


## Returns the activated slot id, or &"" if nothing could be bought.
func activate(at: Vector2) -> StringName:
	var slot := bar.activate()
	if slot != &"":
		EventBus.power_activated.emit(slot, bar.level(slot), at)
	announce()
	return slot


func announce() -> void:
	EventBus.power_bar_changed.emit(bar.layout.slots, bar.levels.duplicate(), bar.cursor, labels())


## Weapon slots show the weapon currently wired to them ("RAIL" after the
## Rail Driver upgrade), so the bar always tells the truth.
func labels() -> PackedStringArray:
	var out := PackedStringArray()
	for s in bar.layout.slots:
		var text := s.label
		if s.weapon_rule != "":
			var w := WeaponLibrary.get_weapon(StringName(bar.rules.s(s.weapon_rule)))
			if w:
				text = w.display_name.to_upper()
		out.append(text)
	return out
