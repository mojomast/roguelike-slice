class_name ProjectileClass
extends RefCounted
## Data-driven bullet interaction classes. Behaviour is keyed by Kind, never
## by bullet id, so renamed or new bullet defs keep their parry rules.


enum Kind { CANCELLABLE, REFLECTABLE, ABSORBABLE, UNREFLECTABLE, SPECIAL }

const ALL_KINDS: Array[int] = [
	Kind.CANCELLABLE,
	Kind.REFLECTABLE,
	Kind.ABSORBABLE,
	Kind.UNREFLECTABLE,
	Kind.SPECIAL,
]


static func can_reflect(kind: int) -> bool:
	return kind == Kind.REFLECTABLE


static func can_cancel(kind: int) -> bool:
	return kind == Kind.CANCELLABLE or kind == Kind.REFLECTABLE or kind == Kind.ABSORBABLE


static func can_absorb(kind: int) -> bool:
	return kind == Kind.REFLECTABLE or kind == Kind.ABSORBABLE


static func label(kind: int) -> String:
	match kind:
		Kind.CANCELLABLE:
			return "cancellable"
		Kind.REFLECTABLE:
			return "reflectable"
		Kind.ABSORBABLE:
			return "absorbable"
		Kind.UNREFLECTABLE:
			return "unreflectable"
		Kind.SPECIAL:
			return "special"
	return "unknown"
