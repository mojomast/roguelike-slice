class_name PlayerShotTint
extends RefCounted
## Cosmetic colour shift for the player team's bullets while a Fusion Core
## recipe is active, so the build reads on screen. BulletField feeds it
## EventBus.fusion_changed and asks it for each player bullet type's instance
## colour; enemy bullets never go through it. It reads FusionLibrary only and
## never writes back into gameplay.
##
## The fused colour keeps a lift toward white so tinted shots stay pale and
## hot against the saturated enemy bullet palette, even for red recipes.

## How far a procedural bullet's colour moves toward the recipe colour.
const STRENGTH := 0.8
## How far skinned (textured, white-tinted) bullets move toward the recipe.
const SKIN_STRENGTH := 0.6
## Lift toward white after the blend, for readability against enemy fire.
const LIFT := 0.18
## Brightness gain on tinted shots so the recipe colour blooms.
const GAIN := 1.15
## Seconds to blend in when a recipe lights and out when it clears.
const FADE_IN := 0.35
const FADE_OUT := 0.25

var recipe_id: StringName = &""
## 0 = untinted, 1 = fully fused. Eases toward the goal in advance().
var amount := 0.0

var _goal := 0.0
var _target := Color.WHITE
var _shown := Color.WHITE


## Follows EventBus.fusion_changed's recipe_id (&"" clears the tint).
func set_recipe(id: StringName) -> void:
	var recipe: FusionRecipeDef = FusionLibrary.recipe(id) if id != &"" else null
	if recipe == null:
		recipe_id = &""
		_goal = 0.0
		return
	recipe_id = id
	_goal = 1.0
	_target = recipe.color
	if amount <= 0.0:
		_shown = _target


func reset() -> void:
	recipe_id = &""
	_goal = 0.0
	amount = 0.0


func is_active() -> bool:
	return amount > 0.0


## The recipe colour being blended toward (white when none ever lit).
func color() -> Color:
	return _shown


func advance(dt: float) -> void:
	if amount != _goal:
		var rate := 1.0 / (FADE_IN if _goal > amount else FADE_OUT)
		amount = move_toward(amount, _goal, dt * rate)
	if _shown != _target:
		_shown = _shown.lerp(_target, minf(1.0, dt * 8.0))


## Instance colour for a player bullet whose untinted colour is `base`.
## `textured` bullets draw a skin sprite with a white base tint.
func apply(base: Color, textured: bool) -> Color:
	if amount <= 0.0:
		return base
	var fused := base.lerp(_shown, SKIN_STRENGTH if textured else STRENGTH).lerp(Color.WHITE, LIFT)
	fused = Color(fused.r * GAIN, fused.g * GAIN, fused.b * GAIN, base.a)
	return base.lerp(fused, amount)
