class_name HudLayoutDef
extends Resource
## Where the HUD and the draft cards draw each widget and which art keys they
## use, so a level's UI art and the live widgets line up. LevelDef.hud points at one
## (data/ui/hud_<style>.tres); null means these defaults, which match the
## plain procedural HUD. Rects are in the 1280x720 logical view. Keys are
## looked up in the level's art set; a missing key draws the procedural
## version of that widget instead.

## Full-screen overlay drawn under the widgets ("" = none).
@export var frame_key: String = ""
@export var frame_tint: Color = Color.WHITE
@export var score_font_key: String = "font_score"
@export var mult_font_key: String = "font_multiplier"
@export var life_icon_key: String = "hud_life_icon"
@export var power_bar_key: String = "hud_power_bar"
@export var power_slot_lit_key: String = "hud_power_slot_lit"
## Slots painted on the power bar art; other bar lengths draw boxes instead.
@export var power_bar_art_slots: int = 6
@export var boss_bar_frame_key: String = "hud_boss_bar_frame"
@export var boss_bar_fill_key: String = "hud_boss_bar_fill"
## Fill area inside the boss bar frame art, as fractions of the frame.
@export var boss_fill_area: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)
## Power slot icons are "<prefix><slot id>" (icon_speed, icon_laser...).
@export var slot_icon_prefix: String = "icon_"
## Upgrade chips and draft cards use "<prefix><upgrade id>" icons.
@export var upgrade_icon_prefix: String = "card_icon_"
## Draft card frames are "<prefix><rarity>" (card_common, card_uncommon, card_rare).
@export var card_frame_prefix: String = "card_"
## Shown face down, then flipped, when the cards are dealt ("" = no flip).
@export var card_back_key: String = "card_back"
@export var card_size: Vector2 = Vector2(240, 360)
## Card regions as fractions of the frame art.
@export var card_title_area: Rect2 = Rect2(0.12, 0.115, 0.76, 0.085)
@export var card_icon_area: Rect2 = Rect2(0.3, 0.245, 0.4, 0.21)
@export var card_desc_area: Rect2 = Rect2(0.14, 0.47, 0.72, 0.23)
@export var card_tag_area: Rect2 = Rect2(0.14, 0.8, 0.72, 0.09)
@export var card_index_area: Rect2 = Rect2(0.0, 0.935, 1.0, 0.06)

@export var score_rect: Rect2 = Rect2(28, 18, 320, 30)
@export var score_align_right: bool = false
@export var chain_rect: Rect2 = Rect2(28, 58, 320, 20)
@export var chain_align_right: bool = false
@export var lives_rect: Rect2 = Rect2(1000, 22, 255, 24)
@export var lives_align_right: bool = true
@export var sector_rect: Rect2 = Rect2(1020, 58, 230, 18)
@export var sector_align_right: bool = true
@export var progress_rect: Rect2 = Rect2(480, 26, 320, 6)
@export var boss_bar_rect: Rect2 = Rect2(340, 52, 600, 12)
@export var power_bar_rect: Rect2 = Rect2(271, 662, 738, 34)
## Dark plate behind the power bar art (alpha 0 = none), hiding frame detail.
@export var power_bar_plate: Color = Color(0, 0, 0, 0)
@export var upgrades_origin: Vector2 = Vector2(28, 92)
