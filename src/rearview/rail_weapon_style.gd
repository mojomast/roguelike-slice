class_name RailWeaponStyle
extends RefCounted
## Art and palette come from the same definitions used by the side renderer.
const BEAM_SOUND_GAP := 0.12

var cache: Dictionary = {}
var tint := PlayerShotTint.new()
var _sounds: Dictionary = {}
var _sound_times: Dictionary = {}
var _looks: Dictionary = {}
var _look_signature := ""
var _look_stack: LayerStack
var _look_recipe: StringName
var _look_mode := -1
var _look_contrast := false
var _look_gore := -1
var _look_tint: Resource


func effect(id: StringName, fallback: Color) -> Dictionary:
	if cache.has(id):
		return cache[id]
	var result := {"color": fallback, "asset_key": "", "life": 0.16, "blocks": []}
	var def := VFX.get_def(id)
	if def != null:
		result.life = def.lifetime
		var colored := false
		for block in def.blocks:
			# Retain authored timing, animation, trail and lightning parameters.
			# Block dimensions remain logical pixels; the renderer converts once.
			result.blocks.append({"block": block.block, "delay": block.delay,
				"params": block.params.duplicate(true), "material": block.material,
				"texture": block.texture, "skip_if_art": block.skip_if_art})
			if not colored and block.params.has("color"):
				result.color = block.params.color
				colored = true
			if block.block in [&"sprite_beam", &"flipbook"]:
				result.asset_key = String(block.params.get("key", ""))
			if not colored and block.material is ShaderMaterial:
				var shader := block.material as ShaderMaterial
				for parameter in [&"color", &"glow_color", &"core_color"]:
					var value: Variant = shader.get_shader_parameter(parameter)
					if value is Color:
						result.color = value
						colored = true
						break
	cache[id] = result
	return result


func apply(p: Dictionary, id: StringName, fallback: Color) -> void:
	var look := effect(id, fallback)
	p.vfx_id = id
	p.color = look.color
	p.asset_key = look.asset_key
	p.effect = look
	if VfxBus.tint != null:
		p.color *= VfxBus.tint.tint


func weapon_color(w: WeaponDef) -> Color:
	var essence := FusionLibrary.essence(w.essence)
	return essence.color if essence != null else Palette.PLAYER


func bullet(p: Dictionary, def: BulletDef) -> void:
	p.asset_key = def.sprite_key
	p.size = def.visual_size * RailWeaponSpace.UNITS
	p.color = tint.apply(def.color, false)
	p.vfx_id = def.hit_vfx
	p.impact_vfx = def.hit_vfx


func look_for(weapon: StringName, stack: LayerStack, recipe: StringName = &"") -> Dictionary:
	var access := AccessibilityOptions.live
	var mode := access.colorblind_mode if access else 0
	var contrast := access.high_contrast_bullets if access else false
	var gore := Settings.instance().gore_intensity
	# Runtime builds are immutable snapshots. Resolve once per build/gun or
	# preference change, never once per pellet, option or beam tick.
	if stack != _look_stack or recipe != _look_recipe or mode != _look_mode or \
			contrast != _look_contrast or gore != _look_gore or VfxBus.tint != _look_tint:
		_look_stack = stack
		_look_recipe = recipe
		_look_mode = mode
		_look_contrast = contrast
		_look_gore = gore
		_look_tint = VfxBus.tint
		_look_signature = stack.signature()
		_looks.clear()
	if not _looks.has(weapon):
		var look := WeaveLook.resolve(weapon, PackedStringArray(stack.ids()), recipe)
		_looks[weapon] = {"gun": look.gun, "teeth": look.teeth, "fan": look.fan,
			"length": look.length, "shapes": look.shapes, "motions": look.motions,
			"impacts": look.impacts, "elements": look.elements, "head": look.head,
			"tail": look.tail, "spark": look.spark, "combo": look.combo,
			"recipe": look.recipe, "valid": look.valid, "signature": _look_signature}
	return _looks[weapon]


func weapon_look(r: RailWeapons, weapon: StringName) -> Dictionary:
	return look_for(weapon, r.weave, r.fusion.recipe.id if r.fusion.recipe != null else &"")


func reset_audio() -> void:
	_sound_times.clear()


func firing_sound(w: WeaponDef, now: float, at: Vector3, continuous: bool = false) -> void:
	var gap := BEAM_SOUND_GAP if continuous else 0.0
	if not w.sound.is_empty():
		_request_sound(w.sound, 1.0, now, gap)
		return
	# A firing cue belongs to the muzzle or beam, never the impact/explosion.
	for id: StringName in [w.muzzle_vfx, w.beam_vfx]:
		var sound := sound_for(id)
		if not String(sound.hook).is_empty():
			_play_sound(sound, now, at, gap)
			return


func effect_sound(id: StringName, now: float, at: Vector3) -> void:
	_play_sound(sound_for(id), now, at, 0.0)


func sound_for(id: StringName) -> Dictionary:
	if _sounds.has(id):
		return _sounds[id]
	var result := {"hook": "", "pitch": 1.0, "jitter": 0.0}
	var definition := VFX.get_def(id)
	if definition != null:
		for block in definition.blocks:
			if block.block != &"sound":
				continue
			var hook := String(block.params.get("hook", ""))
			if hook.is_empty():
				continue
			result.hook = hook
			result.pitch = float(block.params.get("pitch", 1.0))
			result.jitter = float(block.params.get("pitch_jitter", 0.0))
			break
	_sounds[id] = result
	return result


func _play_sound(sound: Dictionary, now: float, at: Vector3, gap: float) -> void:
	var pitch := float(sound.pitch) + sin(at.x * 12.9898 + at.y * 78.233) * float(sound.jitter)
	_request_sound(String(sound.hook), pitch, now, gap)


func _request_sound(hook: String, pitch: float, now: float, gap: float) -> void:
	if hook.is_empty():
		return
	var minimum := maxf(gap, SfxMix.min_gap(hook))
	if now - float(_sound_times.get(hook, -INF)) < minimum - 0.000001:
		return
	_sound_times[hook] = now
	# AudioDirector still owns voice admission, coalescing, priority and mixing.
	EventBus.sound_requested.emit(hook, pitch)
