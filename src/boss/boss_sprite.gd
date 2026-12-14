class_name BossSprite
extends SkinnedSprite
## Boss art is drawn well above its authored size, so it must stay crisp.
## SkinnedSprite resets texture_filter from the art set on every refresh
## (including live skin changes); re-apply nearest afterwards so the setting
## survives, whatever the art set asks for.


func refresh() -> void:
	super.refresh()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
