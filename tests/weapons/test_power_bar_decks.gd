extends GutTest
## PWR-1: alternate power bars are data decks. Every shipped bar validates and
## the new decks keep their advertised slot order and reuse shipped icons.

const BAR_DIR := "res://data/power_bar"
const VANGUARD := preload("res://data/power_bar/vanguard.tres")
const SALVO := preload("res://data/power_bar/salvo.tres")
## Slots may only point at icons the art contract already ships.
const EXISTING_ICONS := ["icon_speed", "icon_missile", "icon_double", "icon_laser", "icon_option", "icon_shield"]


func _bars() -> Array[Resource]:
	return ResourceDirectory.load_all(BAR_DIR)


func test_every_bar_validates() -> void:
	var bars := _bars()
	assert_gte(bars.size(), 3, "classic, vanguard and salvo ship")
	for res: Resource in bars:
		var bar := res as PowerBarDef
		assert_not_null(bar, "%s is a PowerBarDef" % res.resource_path)
		if bar == null:
			continue
		assert_eq(bar.validate(), PackedStringArray(), "%s validates" % bar.resource_path)
		assert_between(bar.slots.size(), PowerBarDef.MIN_SLOTS, PowerBarDef.MAX_SLOTS, "%s slot count" % bar.resource_path)
		var ids := {}
		for slot: PowerSlotDef in bar.slots:
			assert_false(ids.has(slot.id), "%s: duplicate slot %s" % [bar.resource_path, slot.id])
			ids[slot.id] = true
			assert_true(EXISTING_ICONS.has(slot.icon_art_key()), "%s: %s reuses a shipped icon" % [bar.resource_path, slot.id])


func test_vanguard_has_no_missile() -> void:
	var bar := PowerBar.new(VANGUARD)
	assert_eq(bar.layout.index_of(&"missile"), -1)
	assert_eq(bar.max_level(&"missile"), 0)
	for slot: PowerSlotDef in bar.layout.slots:
		assert_ne(slot.weapon_rule, "missile_weapon", "%s must not grant missiles" % slot.id)
		assert_false(slot.label.to_upper().contains("MISSILE"), "%s is not a missile slot" % slot.id)


func test_salvo_buys_missile_twice() -> void:
	var bar := PowerBar.new(SALVO)
	var missile := bar.layout.index_of(&"missile")
	var missile_plus := bar.layout.index_of(&"missile_plus")
	assert_gte(missile, 0, "Salvo has a MISSILE slot")
	assert_gte(missile_plus, 0, "Salvo has a MISSILE+ slot")
	bar.cursor = missile
	assert_eq(bar.activate(), &"missile")
	bar.cursor = missile_plus
	assert_eq(bar.activate(), &"missile_plus")
	assert_eq(bar.level(&"missile"), 1)
	assert_eq(bar.level(&"missile_plus"), 1)
	assert_eq(bar.total_levels(), 2, "Salvo buys missiles twice")
