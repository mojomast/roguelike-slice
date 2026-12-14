class_name WeaveBarLayout
extends RefCounted
## Places the woven-weapon bar just above the training card, centered on the
## view. That keeps it clear of the tutorial banner, the typing ticker, the
## power bar (default and the art HUDs at y=650), the caption plate and the
## fusion chips.

const BAR_H := 20.0
const MAX_W := 520.0
const CHIP := 22.0
const GAP := 4.0
const PAD := 8.0
const ABOVE_CARD := 6.0
## Art-set HUDs share this bar. It starts higher than the procedural default.
const ART_POWER_BAR := Rect2(340, 650, 600, 50)


static func bar_rect(view: Vector2, chips: int) -> Rect2:
	var n := maxi(chips, 1)
	var w := minf(MAX_W, PAD * 2.0 + float(n) * CHIP + float(maxi(0, n - 1)) * GAP)
	var card := TutorialBanner.card_rect(view)
	var y := card.position.y - ABOVE_CARD - BAR_H
	y = maxf(8.0, y)
	var x := (view.x - w) * 0.5
	return Rect2(x, y, w, BAR_H)


## HUD regions the bar must stay clear of, in 1280x720 space.
static func obstacles(view: Vector2) -> Array[Rect2]:
	var layout := HudLayoutDef.new()
	var out: Array[Rect2] = [
		layout.score_rect,
		layout.chain_rect,
		layout.lives_rect,
		layout.sector_rect,
		layout.progress_rect,
		layout.boss_bar_rect,
		layout.power_bar_rect,
		ART_POWER_BAR,
		Rect2(layout.upgrades_origin, Vector2(520, 40)),
		FusionHud.PANEL,
		TypingTicker.bar_rect(view),
		TutorialBanner.card_rect(view),
		Rect2(view.x - KillFeed.WIDTH - KillFeed.RIGHT_MARGIN, KillFeed.TOP,
			KillFeed.WIDTH, KillFeed.LINE_HEIGHT * float(KillFeed.MAX_ENTRIES)),
		Hud.blood_meter_rect(view.x),
		Hud.feel_readout_rect(layout),
		Rect2(290, 78, 560, 26),
		Rect2(900, 78, 330, 26),
		WeaponRackHud.panel_rect(),
	]
	out.append(CaptionLabel.plate_rect(view, CaptionLabel.MAX_PLATE_WIDTH))
	return out


static func overlaps(a: Rect2, b: Rect2) -> bool:
	if not a.intersects(b, true):
		return false
	var hit := a.intersection(b)
	return hit.size.x > 0.5 and hit.size.y > 0.5


static func clear_of(view: Vector2, chips: int) -> bool:
	var bar := bar_rect(view, chips)
	for block in obstacles(view):
		if overlaps(bar, block):
			return false
	return true
