extends GutTest
## Contract: every VfxDef validates, and every effect id the game names
## (data or code) exists, so a typo fails here instead of on camera.

const Util := preload("res://tests/vfx/vfx_test_util.gd")


func _defs() -> Array[Resource]:
	return ResourceDirectory.load_all(VfxBus.DEFS_DIR)


func test_every_def_validates() -> void:
	var defs := _defs()
	assert_gte(defs.size(), 25)
	for def: VfxDef in defs:
		assert_ne(def.id, &"", "def has an id")
		assert_gt(def.lifetime, 0.0, "%s lifetime" % def.id)
		assert_gte(def.max_alive, 1, "%s max_alive" % def.id)
		for b in def.blocks:
			assert_eq(VfxBlocks.validate(b), PackedStringArray(), "%s / %s" % [def.id, b.block])


func test_blocks_are_discovered_from_their_folder() -> void:
	var names := VfxBlocks.names()
	for expected: StringName in [&"emitter", &"glow_sprite", &"light_pop", &"ring", &"beam_core",
			&"lightning_arc", &"line_trail", &"distortion_event", &"shake_event", &"hitstop_event",
			&"zoom_punch", &"post_pulse", &"sound"]:
		assert_has(names, expected)
	assert_false(VfxBlocks.has(&"vfx"), "the base class is not a block")
	for block: StringName in names:
		var built := VfxBlocks.create(block)
		assert_true(built is VfxBlock, "%s builds a VfxBlock" % block)
		built.free()
		assert_gt(VfxBlocks.known_params(block).size(), 0, "%s declares KNOWN_PARAMS" % block)


func test_ids_named_by_data_exist() -> void:
	var ids: Array[StringName] = []
	for w: WeaponDef in ResourceDirectory.load_all("res://data/weapons"):
		ids.append_array([w.muzzle_vfx, w.beam_vfx, w.impact_vfx, w.trail_vfx])
	for e: EnemyDef in ResourceDirectory.load_all("res://data/enemies"):
		ids.append_array([e.death_vfx, e.hit_vfx])
	for b: BossDef in ResourceDirectory.load_all("res://data/bosses"):
		ids.append_array([b.phase_vfx, b.death_vfx, b.hit_vfx])
	for bullet: BulletDef in ResourceDirectory.load_all("res://data/bullets"):
		ids.append(bullet.hit_vfx)
	var map: VfxEventMap = load(VfxEventBinder.DEFAULT_MAP)
	for sig in map.bindings:
		ids.append(StringName(map.bindings[sig]))
	for id in ids:
		if id != &"":
			assert_true(VFX.has_def(id), "VFX id '%s' exists" % id)


func test_ids_named_by_code_exist() -> void:
	var re := RegEx.create_from_string("(?:VFX\\.(?:play|attach)\\(|vfx_requested\\.emit\\(|_vfx: StringName = )&\"([a-z0-9_]+)\"")
	var found := 0
	for path in _scripts("res://src"):
		var text := FileAccess.get_file_as_string(path)
		for m in re.search_all(text):
			found += 1
			assert_true(VFX.has_def(StringName(m.get_string(1))), "%s names VFX '%s'" % [path, m.get_string(1)])
	assert_gt(found, 5)


func test_signature_weapon_looks_are_built_from_the_right_blocks() -> void:
	var expect := {
		&"laser_beam": [&"beam_core"],
		&"rail_shot": [&"beam_core", &"distortion_event", &"light_pop"],
		&"chain_arc": [&"lightning_arc"],
		&"missile_trail": [&"line_trail"],
		&"explode_medium": [&"ring", &"distortion_event", &"emitter"],
		&"explode_boss": [&"ring", &"distortion_event", &"hitstop_event", &"post_pulse"],
	}
	for id: StringName in expect:
		var kinds := Util.block_kinds(VFX.get_def(id))
		for k: StringName in expect[id]:
			assert_has(kinds, k, "%s uses %s" % [id, k])
	var rail_beam: VfxBlockDef = VFX.get_def(&"rail_shot").blocks[0]
	assert_true(bool(rail_beam.params.get("instant", false)), "rail is an instant line")


func test_hitstop_blocks_are_never_delayed() -> void:
	for def: VfxDef in _defs():
		for b in def.blocks:
			if b.block == &"hitstop_event":
				assert_eq(b.delay, 0.0, "%s hitstop is synchronous" % def.id)


func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir + "/" + d))
	return out
