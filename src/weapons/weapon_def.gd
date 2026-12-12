class_name WeaponDef
extends Resource
## One player weapon. data/weapons/<id>.tres. The `kind` picks the firing
## behaviour; everything visual is a VFX id so looks change without code.

enum Kind {
	PROJECTILE, ## bullets from a PatternDef (shot, double)
	BEAM, ## continuous ray, damage per second, stops at the first hitbox
	RAIL, ## charged instant line that pierces everything
	CHAIN, ## lightning that hops between nearby enemies
	MISSILE, ## homing missiles with smoke trails
	RIPPLE, ## expanding rings that damage every enemy they cross once
}

@export var id: StringName
@export var display_name: String
@export var kind: Kind = Kind.PROJECTILE
@export var pattern: PatternDef
## Seconds between shots (projectile/rail/chain/missile).
@export var cooldown: float = 0.12
## Per hit for projectile/rail/chain/missile; per second for BEAM.
@export var damage: float = 1.0
@export var max_range: float = 1400.0
@export var width: float = 18.0
@export var chain_hops: int = 4
@export var chain_range: float = 220.0
@export var missile_speed: float = 360.0
@export var missile_turn: float = 5.0
@export var missile_lifetime: float = 2.5
@export var missile_blast_radius: float = 36.0
## Options copy this weapon (classic Gradius behaviour).
@export var options_fire: bool = true
## What this gun adds when it melts into the Fusion Core (an EssenceDef id in
## data/fusion/essences/). See docs/FUSION.md.
@export var essence: StringName = &"kinetic"

@export_group("Ripple")
## Forward speed of a ripple ring, in px/s.
@export var ripple_speed: float = 460.0
## Radius of a ripple ring at the muzzle, in px.
@export var ripple_start_radius: float = 20.0
## Extra radius per px travelled (the ring widens as it advances).
@export var ripple_growth: float = 0.95
## Seconds before a ripple ring expires.
@export var ripple_lifetime: float = 1.6

@export_group("Charge")
## Seconds of held fire needed for a charged shot. 0 = old auto-fire.
@export var charge_time: float = 0.0
## Damage multiplier applied to a full-charge release.
@export var charge_damage_mult: float = 2.0
## Extra pattern volleys fired by a full-charge release.
@export var charge_pattern_mult: int = 2
## Heading spread between charged volleys, in degrees.
@export var charge_spread_deg: float = 8.0

@export_group("VFX ids")
@export var muzzle_vfx: StringName = &""
@export var beam_vfx: StringName = &""
@export var impact_vfx: StringName = &""
@export var trail_vfx: StringName = &""
## Glow played while a charge weapon is held, stopped on release.
@export var charge_vfx: StringName = &""
@export var sound: String = ""
