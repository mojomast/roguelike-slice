class_name StageBriefing
extends RefCounted
## Written region briefings. Every proper name here is a real display name,
## biome, segment, set piece, or boss from that level. Region 5 is withheld
## by StageDossier.presented(); this text is never shown while it is locked.

const TAGLINES := {
	"level_1": "THE CITY THAT SHOOTS BACK",
	"level_2": "GIRDERS, NO MERCY",
	"level_3": "FOLLOW THE PULSE",
	"level_4": "INK ON A LONG CLOCK",
	"level_5": "THE FORGE IS SEALED",
}

const BODIES := {
	"level_1": "Neon Reef is the way in. The run leaves Neon Gate, crosses the foundry stacks, and pushes through the data storm into the Core Arena. Gatekeeper locks the middle of the route. Core Warden waits in the arena with the core behind an armored hull. Splitters break into three when they pop, and a typing stretch opens in lanes.",
	"level_2": "Iron Lattice is a girder field with no long track, flown to the Iron Lattice score. Shieldbearers hold a full front shield and regroup. Carriers release Darts as they cross. Gatekeeper stands the middle. Dreadnought ends the run: break the fore and aft turrets to open the core. Typing arrives as a lattice.",
	"level_3": "Crimson Vein is a blood-vessel run from Vein Gate through the heart chamber, marrow falls, and the clot fields, locking in the Womb Arena. Clot Colossus clogs the middle. Heart of the Vein is the finale, core shut behind the hull. Words come in on veins. Bile Spitters and Marrow Turrets hold the walls.",
	"level_4": "Cel Shock is the long toon route, Ink Gate to the Toon Arena, under Ink & Bounce. The clock runs three minutes. Windup Giant arrives late and kicks into Overdrive. Ink Tyrant finishes in Ink Wash, Brush Burst, and Overpaint. Crayon Sprinters orbit and snipe. Typing opens on panels before the bosses.",
	"level_5": "Hive Forge is bone, sinew, and piston all the way to the Core Arena, under the Marrow Engine score. Hive Guardian blocks the late route. Forge Core is the last door, and it does not open until the other four regions are already ash.",
}


static func tagline(level_id: String) -> String:
	return String(TAGLINES.get(level_id, ""))


static func body(level_id: String) -> String:
	return String(BODIES.get(level_id, ""))
