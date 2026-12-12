class_name EssenceDef
extends Resource
## The "flavour" a weapon adds when it melts into the Fusion Core.
## data/fusion/essences/<id>.tres. Every WeaponDef names one essence; when the
## weapon is absorbed, its essence rides along on every hit of the active gun
## as an on-hit payload. Numbers live here so balance is a data change.

enum Payload {
	RICOCHET, ## a tracer bounces from the hit to the nearest other enemy
	SHRAPNEL, ## a fan of hitscan shards sprays forward from the hit
	LANCE, ## a piercing ray continues forward through the hit
	OVERCHARGE, ## every Nth proc crits the struck enemy for bonus damage
	ARC, ## lightning hops from the hit to nearby enemies
	BLAST, ## an explosion splashes everything around the hit
	RING, ## a shockwave ring rolls forward, hitting each enemy once
}

@export var id: StringName
@export var display_name: String
## Two letters drawn on HUD chips.
@export var glyph: String = "??"
@export var color: Color = Color(1, 1, 1)
## One-line "on hit" text for the HUD and docs.
@export var blurb: String = ""
@export var payload: Payload = Payload.RICOCHET
## Payload damage as a fraction of the triggering hit's damage.
@export var damage_scale: float = 0.5
## Shards, hops, bounces or rings. Each extra copy of the essence adds one.
@export var count: int = 1
## Reach in px: shard/lance/ricochet length, arc hop range, blast radius,
## ring max radius.
@export var reach: float = 180.0
## Hitscan thickness in px for shards and lances.
@export var width: float = 10.0
## Fan of shards, in degrees.
@export var spread_deg: float = 70.0
## OVERCHARGE: crit every Nth proc.
@export var every: int = 3

@export_group("VFX ids")
## Played for each payload (a shard, a hop, a blast...).
@export var vfx: StringName = &""
## Accent played at the muzzle while this essence is fused in.
@export var muzzle_vfx: StringName = &""
