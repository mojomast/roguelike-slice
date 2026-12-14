class_name HowToCopy
extends RefCounted
## How to Play sections. Each row names the training lesson that drills it
## ("lesson"), so the page can offer a practice run. Bindings come from
## InputGlyphs and weapon lines from the shipped power bar.


static func sections(layout: PowerBarDef) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append(_section("Move", "Keyboard {move_keys}. Pad {move_pad}.".format({
		"move_keys": " / ".join(InputGlyphs.key_labels("move")),
		"move_pad": " / ".join(InputGlyphs.pad_labels("move")),
	}), "move"))
	out.append(_section("Fire", "Auto-fire is on by default (pause menu can turn it off). %s also fires." % _both("fire"), "shoot"))
	out.append(_section("Dash", "Press %s. A %.1fx speed burst with a brief invulnerability window." % [_both("dash"), CombatFeel.DASH_SPEED_MULT], "dash"))
	out.append(_section("Swap", "Press %s to exchange your two guns. Each slot keeps its own weave, mods, essences and cards, and the first volley after a swap hits harder. A draft's Tab / L3 picks which slot receives the card." % _both("weapon_swap"), "swap"))
	out.append(_section("Bomb", "Press %s. Clears enemy shots and chips everything on screen." % _both("bomb"), "bomb"))
	out.append(_section("Parry", "Press %s as a shot reaches the ship (%.0f ms window, %d px). The shot is cancelled. %s shots are reflected." % [
		_both("parry"), ParryWindow.WINDOW_S * 1000.0, int(CombatKit.PARRY_REACH), TutorialCatalog.reflect_list(),
	], "parry"))
	out.append(_section("Charge shot", "Hold %s for %.1fs. Releases a %d-shot volley. A whiffed hold does not fire." % [
		_both("charge"), HoldAction.HOLD_S, CombatKit.CHARGE_SHOTS,
	], "charge"))
	out.append(_section("Lock-on", "Hold %s to lock targets in front of the ship, then release to fire." % _both("lock_on"), "lock_on"))
	out.append(_section("Power bar", _power_body(layout), "mod"))
	out.append(_section("Fusion", "Buying a new main gun never throws the old one away: it is absorbed into the Fusion Core and keeps firing its essence as a payload. The right essences together ignite a named fusion.", "fusion"))
	out.append(_section("Essence", "Gold elites drop an Essence Orb carrying an essence your core lacks. Fly into it to infuse the core.", "essence"))
	out.append(_section("Weave", "Every %d capsules weave a new layer (pierce, burn, fork and on) into your shots. Mod cards and gun mods slot layers too, and some sets light a named combo." % WeaveMods.CAPSULES_PER_LAYER, "weave"))
	out.append(_section("Shield", "Buy the shield box with %s. Each shield hit spends one charge before a life, and a quiet spell restores one." % _both("power"), "shield"))
	out.append(_section("Typing", "Some stretches and Type Pew replace flying with words. Type the letters; the lit letter is the next one. A letter that matches a glyph shot inside the deflect ring sends that shot back.", "type"))
	out.append(_section("Stage select", "On the title, S opens stage select (or the STAGES button). 1-4 or the stick picks a region. Q and E, or LB and RB, switch briefing, recon and boss. Enter or A launches. Esc or B closes.", "stage"))
	out.append(_section("Pause", "%s pauses. Restart seed, settings, this page and quit live there. In training it also skips or replays a lesson." % _both("pause")))
	return out


static func _power_body(layout: PowerBarDef) -> String:
	var lines: PackedStringArray = []
	lines.append("Capsules move the cursor. %s buys the highlighted box." % _both("power"))
	if layout == null:
		return "\n".join(lines)
	for slot: PowerSlotDef in layout.slots:
		if slot.id == &"shield":
			lines.append("%s: buys the shield. Hits spend it before a life." % TutorialCatalog.slot_title(slot))
		elif TutorialCatalog.is_weapon_mod(slot):
			lines.append(TutorialCatalog.with_weave("%s: weapon mod." % TutorialCatalog.mod_name(slot), slot))
		else:
			lines.append("%s: power-bar upgrade." % TutorialCatalog.slot_title(slot))
	return "\n".join(lines)


static func _both(action: String) -> String:
	return "keyboard %s, pad %s" % [" / ".join(InputGlyphs.key_labels(action)), " / ".join(InputGlyphs.pad_labels(action))]


static func _section(title: String, body: String, lesson: String = "") -> Dictionary:
	return {"title": title, "body": body, "lesson": lesson}
