class_name LayerDef
extends Resource
## One orthogonal piece of a woven weapon. data/layers/<kind>/<id>.tres.
## Patterns, behaviors, elements and triggers all use this resource so a new
## layer is a new file. `mode` and `motion` select the sim branch; the numbers
## are what balance tunes. `blurb` is the one-line description a tutorial reads.

enum Kind { PATTERN, BEHAVIOR, ELEMENT, TRIGGER }

## BEHAVIOR modes.
const PIERCE := 0
const BOUNCE := 1
const HOMING := 2
const SPLIT := 3
const CHAIN := 4
const RETURN := 5
const PHASE := 6
const FORK := 7

## ELEMENT modes.
const DOT := 0
const BURST := 1
const AMP := 2

## TRIGGER modes.
const EXPLODE := 0
const SPAWN := 1
const LIGHTNING := 2
const LEECH := 3
const MARK := 4
const NOVA := 5

## PATTERN motion bits. Composing patterns ORs these together.
const MOTION_RADIAL := 2
const MOTION_ORBIT := 4
const MOTION_HELIX := 8
const MOTION_RETURN := 16
const MOTION_MINE := 32

@export var id: StringName
@export var display_name: String = ""
@export var kind: Kind = Kind.PATTERN
## Two letters drawn on the weave bar.
@export var glyph: String = "??"
@export var color: Color = Color.WHITE
## One sentence a tutorial can show without reading the sim.
@export_multiline var blurb: String = ""
## See the constants above. Ignored for patterns (use `motion`).
@export var mode: int = 0
@export var motion: int = 0
## How many copies of this layer a stack keeps.
@export var stack_cap: int = 1
## Shots, hops, fork extras or spawned children, depending on kind.
@export var count: int = 1
@export var speed: float = 0.0
@export var duration: float = 0.0
@export var radius: float = 0.0
@export var spread_deg: float = 0.0
## Fraction of the triggering hit. DoT uses it as damage per second.
@export var damage_scale: float = 0.0
@export var on_kill: bool = false
## Optional cosmetic id. Played only when the def exists.
@export var vfx: StringName = &""
