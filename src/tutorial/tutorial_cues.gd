class_name TutorialCues
extends RefCounted
## One compact cue per lesson phase: a control chip, a two- or three-word
## verb and the real thing to look at (a drone, capsule, orb, shot or a
## power-bar box). Lesson paragraphs live in How to Play, not on the field.
##   chip   key cap for the active device ("" when the action is just flying)
##   hold   true when the chip is held rather than tapped
##   verb   upper-case action words
##   target world-local position to ring, or Vector2.INF
##   slot_index, slot_count  power-bar box to bracket (-1 for none)

const NONE := Vector2.INF


static func build(drills: TutorialDrills) -> Dictionary:
	var lesson := drills.id
	var bar := drills.bar
	var drone := drills.first_drone()
	match lesson:
		"move":
			return _cue(InputGlyphs.chip("move"), false, "FLY", drone)
		"shoot":
			return _cue(InputGlyphs.chip("fire"), false, "SHOOT", drone)
		"dash":
			return _cue(InputGlyphs.chip("dash"), false, "DASH", NONE)
		"parry":
			return _cue(InputGlyphs.chip("parry"), false, "PARRY IT", drills.nearest_shot())
		"charge":
			return _cue(InputGlyphs.chip("charge"), true, "CHARGE", drone)
		"lock_on":
			return _cue(InputGlyphs.chip("lock_on"), true, "LOCK, RELEASE", drone)
		"bomb":
			return _cue(InputGlyphs.chip("bomb"), false, "BOMB", NONE)
		"swap":
			if drills.phase == 0:
				return _cue(InputGlyphs.chip("weapon_swap"), false, "SWAP GUN", NONE)
			return _cue(InputGlyphs.chip("fire"), false, "FINISH IT", drone)
		"mod":
			if bar.phase == 0:
				return _cue("", false, "GRAB", drills.nearest_pickup())
			return _slot_cue("BUY %s" % TutorialCatalog.slot_title(bar.mod_slot), bar.mod_slot, bar)
		"fusion":
			if bar.phase == 0:
				return _slot_cue("FUSE %s" % TutorialCatalog.slot_title(bar.fusion_slot), bar.fusion_slot, bar)
			var recipe := bar.recipe_name().to_upper()
			return _cue(InputGlyphs.chip("fire"), false, recipe if recipe != "" else "FUSED SHOT", drone)
		"essence":
			if bar.phase == 0:
				return _cue(InputGlyphs.chip("fire"), false, "KILL ELITE", drone)
			return _cue("", false, "GRAB ORB", drills.nearest_pickup())
		"weave":
			if bar.phase == 0:
				var left := WeaveMods.CAPSULES_PER_LAYER - bar.capsules % WeaveMods.CAPSULES_PER_LAYER
				return _cue("", false, "GRAB  %d / %d" % [bar.capsules, bar.capsules + left], drills.nearest_pickup())
			var layer := String(bar.new_layer()).to_upper()
			return _cue(InputGlyphs.chip("fire"), false, "%s SHOT" % (layer if layer != "" else "WOVEN"), drone)
		"shield":
			if bar.phase == 0:
				return _slot_cue("BUY SHIELD", bar.shield_slot, bar)
			return _cue("", false, "TAKE THE HIT", drills.nearest_shot())
		"type":
			return _cue("", false, "TYPE  %d / %d" % [mini(drills.words, TutorialCatalog.TYPE_WORDS), TutorialCatalog.TYPE_WORDS], NONE)
		"stage":
			var tab := "LB" if InputGlyphs.device == InputGlyphs.DEVICE_PAD else "Q"
			if drills.saw_q():
				tab = "RB" if InputGlyphs.device == InputGlyphs.DEVICE_PAD else "E"
			return _cue(tab, false, "STAGE TABS", NONE)
	return _cue("", false, "", NONE)


static func _slot_cue(verb: String, slot: PowerSlotDef, bar: TutorialBarDrills) -> Dictionary:
	var cue := _cue(InputGlyphs.chip("power"), false, verb, NONE)
	var layout := bar.power_bar().layout if bar.power_bar() != null else null
	if slot != null and layout != null:
		cue["slot_index"] = layout.index_of(slot.id)
		cue["slot_count"] = layout.slots.size()
	return cue


static func _cue(chip: String, hold: bool, verb: String, target: Vector2) -> Dictionary:
	return {"chip": chip, "hold": hold, "verb": verb, "target": target, "slot_index": -1, "slot_count": 0}
