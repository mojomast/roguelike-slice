class_name LevelLibrary
extends RefCounted
## Every LevelDef in data/levels/, in play order, and the active one.
## activate() is the single place a level's look is applied: art sets go to
## SkinLibrary, colours to Palette, the VFX tint to the VFX autoload, the
## clear colour to the renderer; then level_changed and skin_changed fire so
## sprites, bullets, backdrop, glow and HUD update themselves.

const DIR := "res://data/levels"

static var _levels: Array[LevelDef] = []
static var _current: LevelDef


static func all() -> Array[LevelDef]:
	if _levels.is_empty():
		for res in ResourceDirectory.load_all(DIR):
			if res is LevelDef:
				_levels.append(res)
		_levels.sort_custom(func(a: LevelDef, b: LevelDef) -> bool:
			return a.order < b.order if a.order != b.order else String(a.id) < String(b.id))
	return _levels


static func by_id(id: StringName) -> LevelDef:
	for level in all():
		if level.id == id:
			return level
	return null


## Level for a 0-based sector: one level per sector in order, the last level
## repeating once they run out. `start_id` (--level=) shifts the start.
static func for_sector(sector: int, start_id: StringName = &"") -> LevelDef:
	var list := all()
	if list.is_empty():
		return null
	var start := 0
	if start_id != &"":
		var found := by_id(start_id)
		start = maxi(0, list.find(found))
	return list[mini(start + maxi(sector, 0), list.size() - 1)]


static func current() -> LevelDef:
	return _current


static func activate(level: LevelDef) -> void:
	_current = level
	SkinLibrary.set_level_art(level.art if level else null, level.protagonist if level else null)
	Palette.apply(level.palette if level else null)
	VfxBus.tint = level.vfx_tint if level else null
	RenderingServer.set_default_clear_color(Palette.BG)
	EventBus.level_changed.emit(level.id if level else &"", level.display_name if level else "")
	EventBus.skin_changed.emit(SkinLibrary.current().id, SkinLibrary.active_name())


## Clears the active level and cached list (tests).
static func reset() -> void:
	_levels.clear()
	activate(null)
