class_name TypingRewardDef
extends Resource
## One typing-mode combo tier reward. Lives as a .tres file under
## res://data/typing/rewards/. Pure data: TypingRewards grants these, and a later
## ticket applies them to the world, so a new reward is a new entry rather than
## a code branch.

## What a reward entry does when its tier is reached.
## BANNER only shows the banner text, SHIELD grants hits of shield, ABILITY
## unlocks or triggers the ability word, MULT_BOOST adds percent to the mult.
enum Kind {
	BANNER,
	SHIELD,
	ABILITY,
	MULT_BOOST,
}

## The combo tier this reward belongs to. Tiers are 1-based and match
## TypingEngine.tier().
@export var tier: int = 0
## Banner text shown when the tier is reached, for example "HOT".
@export var banner: String = ""
## Ordered reward entries. Each Dictionary is:
## {"kind": Kind, "amount": int, "ability": StringName}
## `amount` is shield hits for SHIELD and percent for MULT_BOOST; `ability` is
## only read for ABILITY.
@export var rewards: Array[Dictionary] = []
