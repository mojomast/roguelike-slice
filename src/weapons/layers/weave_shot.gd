class_name WeaveShot
extends RefCounted
## One pooled woven projectile. LayerSim resets these; it never allocates
## another once the pool is full.

var alive := false
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var dir := Vector2.RIGHT
var origin := Vector2.ZERO
var speed := 480.0
var damage := 1.0
var radius := 12.0
var life := 0.8
var age := 0.0
var travel := 0.0
var depth := 0
var pierce := 0
var bounces := 0
var homing := 0.0
var split := 0
var chain := 0
var helix := 0.0
var orbit := 0.0
var orbit_arm := 0.0
var orbit_angle := 0.0
var returning := false
var phase := false
var phased := false
var mine := false
var elements: Array[StringName] = []
## 1 unless this volley is the swap-in bonus, which boosts element damage.
var element_scale := 1.0
var triggers: Array[StringName] = []
## Immutable launch-build plan; children inherit it instead of the latest stack.
var composition: Dictionary = {}
var hit: Dictionary = {}
