class_name WeaveLook
extends RefCounted
## Immutable after resolution. Cache per gun until a layer, recipe or viewing
## preference changes; live bursts can finish with their original colours.

const STYLES: WeaveStyles = preload("res://data/vfx/weave/styles.tres")
const SHAPES := [&"spread", &"beam", &"burst", &"orbit", &"mine", &"boomerang", &"helix", &"wave"]
const MOTIONS := [&"pierce", &"bounce", &"homing", &"split", &"chain", &"return", &"phase", &"fork"]
const IMPACTS := [&"explode", &"spawn", &"lightning", &"leech", &"mark", &"nova", &"implode", &"swarm"]
# Bit order is the contract with weave.gdshader. Never average a complementary
# pair to grey: keep both ends of the gradient and use the third for sparks.
const ELEMENTS := [&"burn", &"shock", &"freeze", &"poison", &"bleed", &"void"]
const BURN := 1
const SHOCK := 2
const FREEZE := 4
const POISON := 8
const BLEED := 16
const VOID := 32

var gun: StringName
var teeth: int
var fan: float
var length: float
var shapes: Array[StringName] = []
var motions: Array[StringName] = []
var impacts: Array[StringName] = []
var elements := 0
var head: Color
var tail: Color
var spark: Color
var combo: StringName
var recipe: StringName
var valid := true


static func resolve(weapon: StringName, layers: PackedStringArray, fusion: StringName = &"") -> WeaveLook:
	var look := WeaveLook.new()
	look.gun = weapon
	look.valid = STYLES.guns.has(weapon)
	var style: Array = STYLES.guns.get(weapon, STYLES.guns[&"shot"])
	look.teeth = int(style[1])
	look.fan = deg_to_rad(float(style[2]))
	look.length = float(style[3])
	var ids: Array[StringName] = []
	for key in layers:
		var id := StringName(key)
		ids.append(id)
		if id in SHAPES:
			look.shapes.append(id)
		elif id in MOTIONS:
			look.motions.append(id)
		elif id in IMPACTS:
			look.impacts.append(id)
		elif id in ELEMENTS:
			look.elements |= 1 << ELEMENTS.find(id)
		else:
			look.valid = false
	var named := LayerLibrary.resolve_combo(ids)
	if named:
		look.combo = named.id
		look.valid = look.valid and WeaveSigils.has_signature(&"combo", named.id)
	var mix := FusionLibrary.recipe(fusion)
	if fusion != &"":
		look.recipe = fusion
		look.valid = look.valid and mix != null and WeaveSigils.has_signature(&"recipe", fusion)
	var base := Color.html(style[0])
	if mix:
		base = base.lerp(mix.color, 0.65)
	look.head = base
	look.tail = base.lerp(Color("70ffff"), 0.56)
	var n := 0
	for i in ELEMENTS.size():
		if look.elements & (1 << i):
			var ink := Color.html(STYLES.elements[ELEMENTS[i]])
			if i == 4 and VfxBus.tint and Settings.instance().gore_intensity > 0:
				ink = VfxBus.tint.resolve_color(&"blood", ink)
			if n == 0:
				look.head = ink
				look.tail = ink.lerp(base, 0.42)
			elif n == 1:
				look.tail = ink
			else:
				look.spark = ink
			n += 1
	if n < 3:
		look.spark = base.lerp(Color("afffff"), 0.52)
	var access := AccessibilityOptions.live
	if access:
		look.head = AccessibilityOptions.remap_color(look.head, access.colorblind_mode)
		look.tail = AccessibilityOptions.remap_color(look.tail, access.colorblind_mode)
		look.spark = AccessibilityOptions.remap_color(look.spark, access.colorblind_mode)
		look.head = AccessibilityOptions.contrast_bullet_color(look.head, access.high_contrast_bullets)
		look.tail = AccessibilityOptions.contrast_bullet_color(look.tail, access.high_contrast_bullets)
	return look
