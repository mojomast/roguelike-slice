class_name ProjectileClassStyle
extends Resource
## Shape-first visual cue for a projectile interaction class (Program C).
## Each entry describes one ProjectileClass.Kind; colour is a secondary cue so
## classes stay distinguishable without colour vision or under reduced motion.
## Pure data plus static helpers; BulletField drawing hooks in via a WIRE ticket.

## One entry per kind, each an entry resource with its own cue fields.
@export var entries: Array[ProjectileClassStyle] = []
## Which ProjectileClass.Kind this entry describes (root lists only).
@export var kind: int = ProjectileClass.Kind.CANCELLABLE
## Silhouette key, e.g. &"ring", &"diamond", &"hex", &"spike", &"star".
@export var shape_key: StringName = &"hex"
## Outline thickness in logical pixels.
@export var outline_px: float = 1.5
## Dashed outline instead of solid, readable in monochrome.
@export var outline_dash: bool = false
## Pulse animation frequency in Hz; 0 disables pulsing.
@export var pulse_hz: float = 0.0
## Spin animation in degrees per second; 0 disables spinning.
@export var spin_deg_per_s: float = 0.0
## Secondary accessibility tint layered under the primary bullet colour.
@export var secondary_tint: Color = Color.WHITE

const KEY_KIND := "kind"
const KEY_SHAPE := "shape_key"
const KEY_OUTLINE_PX := "outline_px"
const KEY_OUTLINE_DASH := "outline_dash"
const KEY_PULSE_HZ := "pulse_hz"
const KEY_SPIN := "spin_deg_per_s"
const KEY_SECONDARY_TINT := "secondary_tint"

const FALLBACK_STYLE := {
	KEY_KIND: ProjectileClass.Kind.CANCELLABLE,
	KEY_SHAPE: &"hex",
	KEY_OUTLINE_PX: 1.5,
	KEY_OUTLINE_DASH: false,
	KEY_PULSE_HZ: 0.0,
	KEY_SPIN: 0.0,
	KEY_SECONDARY_TINT: Color(0.75, 0.95, 1.0, 1.0),
}


static func style_for(styles: ProjectileClassStyle, p_kind: int) -> Dictionary:
	var want := _known_kind(p_kind)
	if styles != null:
		var found := _find_entry(styles, want)
		if not found.is_empty():
			return found
	if want != ProjectileClass.Kind.CANCELLABLE and styles != null:
		var fallback := _find_entry(styles, ProjectileClass.Kind.CANCELLABLE)
		if not fallback.is_empty():
			return fallback
	return FALLBACK_STYLE.duplicate(true)


static func presented(styles: ProjectileClassStyle, p_kind: int, reduced_motion: bool) -> Dictionary:
	var out := style_for(styles, p_kind)
	if reduced_motion:
		out[KEY_PULSE_HZ] = 0.0
		out[KEY_SPIN] = 0.0
	return out


static func _known_kind(p_kind: int) -> int:
	for k: int in ProjectileClass.ALL_KINDS:
		if k == p_kind:
			return k
	return ProjectileClass.Kind.CANCELLABLE


static func _find_entry(styles: ProjectileClassStyle, want: int) -> Dictionary:
	for entry: ProjectileClassStyle in styles.entries:
		if entry != null and entry.kind == want:
			return _to_dict(entry)
	return {}


static func _to_dict(entry: ProjectileClassStyle) -> Dictionary:
	return {
		KEY_KIND: entry.kind,
		KEY_SHAPE: entry.shape_key,
		KEY_OUTLINE_PX: entry.outline_px,
		KEY_OUTLINE_DASH: entry.outline_dash,
		KEY_PULSE_HZ: entry.pulse_hz,
		KEY_SPIN: entry.spin_deg_per_s,
		KEY_SECONDARY_TINT: entry.secondary_tint,
	}
