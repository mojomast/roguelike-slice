class_name TypingPhaseDef
extends Resource
## One typing-mode phase attached to a TypingSegmentDef. The mechanic names the
## rule the phase plays by; the tuning lives in the exported fields so levels and
## bosses can share the same data model without new code.

## How the phase presents itself and what finishing it does.
enum Mechanic {
	NONE,
	PASSCODE,
	OVERRIDE_RING,
	CIPHER,
	BROADSIDE,
	CLOT_BURST,
	HEARTBEAT,
	WIND_DOWN,
	REDACTION,
	PISTON,
	CORE_CIPHER,
}

@export var mechanic: Mechanic = Mechanic.NONE
## Full phrases the player types to clear the phase.
@export var phrases: PackedStringArray = PackedStringArray()
## Fraction of the boss's max hp removed per finished word.
@export var damage_per_word: float = 0.1
## Seconds the player has to finish the current phrase.
@export var phrase_time: float = 20.0
## Boss attack fired when the timer runs out. Null = no punishment volley.
@export var fail_pattern: PatternDef
## Words needed to clear the phase.
@export var words_per_phase: int = 3
