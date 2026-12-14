extends GutTest
## VFX-DISSOLVE-R: enemy death plays a round dissolve burst. The shared
## square dissolve material keeps its look; only enemy_dissolve switches to
## the radial variant, and the event map binds the kill to it.

const ROUND_MATERIAL := "res://assets/vfx/materials/dissolve_round.tres"
const SQUARE_MATERIAL := "res://assets/vfx/materials/dissolve.tres"

## Every binding the main look ships with, after adding the kill dissolve.
const EXPECTED_BINDINGS := {
	"boss_spawned": "boss_engine_haze",
	"bullets_cancelled": "bullet_cancel",
	"enemy_destroyed": "enemy_dissolve",
	"formation_cleared": "formation_bonus",
	"grazed": "graze_spark",
	"pickup_collected": "capsule_collect",
	"player_died": "player_death",
	"player_respawned": "respawn",
	"power_activated": "power_up",
	"shield_hit": "shield_hit",
	"typing_combo_changed": "typing_combo_tier",
	"typing_letter": "typing_letter_ok",
	"typing_mistake": "typing_mistake",
	"typing_phrase_completed": "typing_phrase_done",
	"typing_word_completed": "typing_word_done",
}


func test_enemy_destroyed_plays_dissolve() -> void:
	add_child_autofree(VfxEventBinder.new())
	var before := int(VFX.stats().alive.get(&"enemy_dissolve", 0))
	EventBus.enemy_destroyed.emit(&"dart", Vector2(320, 180), 10)
	assert_gt(int(VFX.stats().alive.get(&"enemy_dissolve", 0)), before,
		"the kill leaves a live enemy_dissolve instance")


func test_enemy_dissolve_uses_round_material() -> void:
	var def: VfxDef = VFX.get_def(&"enemy_dissolve")
	assert_not_null(def, "enemy_dissolve def exists")
	var mat := def.blocks[0].material as ShaderMaterial
	assert_not_null(mat, "the dissolve block names a material")
	assert_eq(mat.resource_path, ROUND_MATERIAL, "it uses the radial material")
	assert_almost_eq(float(mat.get_shader_parameter("radial")), 1.0, 0.001,
		"the radial uniform is on")


func test_shared_dissolve_material_unchanged() -> void:
	var mat := load(SQUARE_MATERIAL) as ShaderMaterial
	assert_not_null(mat)
	var radial: Variant = mat.get_shader_parameter("radial")
	assert_true(radial == null or is_equal_approx(float(radial), 0.0),
		"the shared dissolve stays square")


func test_existing_bindings_unchanged() -> void:
	var map: VfxEventMap = load(VfxEventBinder.DEFAULT_MAP)
	assert_eq(map.bindings.size(), EXPECTED_BINDINGS.size(), "no bindings lost or added")
	for sig: String in EXPECTED_BINDINGS:
		assert_true(map.bindings.has(sig), "binding for %s exists" % sig)
		assert_eq(String(map.bindings[sig]), String(EXPECTED_BINDINGS[sig]),
			"%s still maps to its effect" % sig)
