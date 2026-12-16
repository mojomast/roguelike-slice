# WeaveVolley max-merge convergence (D6)

Status: analysis for EVO-MOD-2 (Program B, contract C4). Current code as of main `788ed88`.

## How the live merge works today

`WeaveVolley.plan` walks the stack's patterns and behaviors and keeps an upper
envelope instead of composing named slots:

- **Patterns** (`src/weapons/layers/weave_volley.gd:22-34`):
  - `motion |= def.motion` (`:25`) ORs every pattern's motion bits together.
  - `count = maxi(count, def.count + maxi(0, copies - 1))` (`:26`) takes the
    largest count and adds only that pattern's own extra copies.
  - `speed = maxf(speed, def.speed)` (`:27`), `life = maxf(life, def.duration)`
    (`:28`), `radius = maxf(radius, def.radius)` (`:29`) and
    `spread = maxf(spread, def.spread_deg * (1.0 + 0.12 * copies_extra))`
    (`:30`) each pick the largest value independently. There is no record of
    which pattern supplied which number, so the result is a Frankenstein
    profile that may match no layer in the stack.
  - Helix is fixed at `18.0` (`:31-32`) and return is a boolean (`:33-34`), so
    extra sources of the same bit disappear.
- **Behaviors** (`src/weapons/layers/weave_volley.gd:35-55`): copies are
  multiplied by `def.count` (`:37-38`) and added for pierce/bounce/split/chain
  (`:40-49`) and fork (`:54-55`), but homing is another `maxf` (`:44-45`) that
  ignores copies, and return/phase are booleans (`:50-53`).
- **Clamps** (`:56`, `:60-61`): count is clamped to `LayerBalance.MAX_VOLLEY`
  (5), split to 3 and chain to `LayerBalance.MAX_CHAIN` (4). Anything over a
  clamp is erased, so adding a layer can leave the plan identical.
- **Stack caps** (`src/weapons/layers/layer_stack.gd:43-64`): at most two
  patterns (`LayerBalance.PATTERN_CAP`, `layer_balance.gd:17`); a third
  replaces the second (`layer_stack.gd:56-59`). Other kinds drop their oldest
  layer when over cap (`:60-61`). Elements/triggers are unique ids, and
  `WeaveVolley.arm` (`weave_volley.gd:98-107`) copies those unique ids without
  any copy count, so stacking copies has no volley effect for them.
- **Motion in `arm`** (`weave_volley.gd:65-110`): the radial bit chooses an
  even ring and skips spread entirely (`:68-69`); spread is only read in the
  non-radial fan branch (`:70-73`); mine and orbit are derived from OR-ed bits
  (`:94-97`); helix is a fixed constant (`:90`).

## Worked example 1: wave and wave + fork are the same volley

Baseline in `plan` (`weave_volley.gd:8-18`): count 1, speed 480, life 0.75,
radius `LayerSim.SHOT_RADIUS` = 12, spread 0, motion 0.

`wave` (`data/layers/patterns/wave.tres`): count 8, speed 240, life 0.85,
radius 12, spread 0, motion `MOTION_RADIAL` (2). `fork`
(`data/layers/behaviors/fork.tres`): mode FORK, count 1.

| Field | `wave` | `wave + fork` | Why |
|---|---|---|---|
| count | `min(max(1, 8), 5) = 5` | `min(max(1, 8) + 1, 5) = 5` | `:26` maxes the pattern, `:54-55` adds fork, `:56` clamps both to 5 |
| speed | `max(480, 240) = 480` | `max(480, 240) = 480` | `:27` keeps the base speed because 240 is below it |
| life | `max(0.75, 0.85) = 0.85` | `0.85` | `:28` |
| radius | `max(12, 12) = 12` | `12` | `:29` |
| spread | `0` | `0` | `:30` |
| motion | `2` | `2` | `:25` OR with 0 |

The plans are identical, so `arm` produces the same shots. The fork layer is
completely invisible. The same happens with `spread` (count 5) plus `fork`:
`5 + 1 = 6` is clamped back to 5 at `:56`.

## Worked example 2: wave + spread copies look different in the plan but fire the same

`spread` (`data/layers/patterns/spread.tres`): count 5, speed 620, life 0.9,
radius 12, spread 36, motion 0. A third copy raises spread through
`weave_volley.gd:30`: `36 * (1 + 0.12 * 2) = 44.64` and raises its own count
to `5 + 2 = 7`.

| Field | `wave + spread x1` | `wave + spread x3` |
|---|---|---|
| count (before clamp) | `max(8, 5) = 8` | `max(8, 7) = 8` |
| count (plan) | 5 | 5 |
| speed | `max(480, 240, 620) = 620` | 620 |
| life | `max(0.75, 0.85, 0.9) = 0.9` | 0.9 |
| radius | 12 | 12 |
| spread (plan) | `max(0, 36) = 36` | `max(0, 44.64) = 44.64` |
| motion | `2 \| 0 = 2` | `2 \| 0 = 2` |

Both stacks have the radial bit, so `arm` takes the radial branch at
`weave_volley.gd:68-69` and never reads `plan.spread`; the non-radial branch
that uses spread is at `:70-73`. Every other plan field is identical, so the
two builds fire the same 5-shot ring even though the stored `spread` numbers
differ. Extra `spread` copies bought nothing.

## Worked example 3: extra sources of the same behavior are erased

- `boomerang` (`data/layers/patterns/boomerang.tres`, motion `MOTION_RETURN`
  16) sets `returning = true` from the pattern loop (`weave_volley.gd:33-34`).
  Adding the `return` behavior sets the same boolean again at `:50-51`, adds
  no motion bit, and changes no other field. `boomerang` and
  `boomerang + return` have byte-identical plans and shots.
- `homing` has stack cap 3 (`data/layers/behaviors/homing.tres`), but
  `weave_volley.gd:44-45` uses `def.speed` and ignores `copies`/`n` from
  `:37-38`. One copy and three copies both yield `homing = 8.0`.
- `split` (`count = 2`) is clamped at 3 by `:60`: two copies sum to 4 and
  three copies sum to 6, and both clamp to 3. `chain` behaves the same way
  against `LayerBalance.MAX_CHAIN` (4): two copies already sum to 4 and a
  third is erased.

In every case the merge is a join (`max`/OR/boolean) on a small set of scalars,
so the mapping from layer sets to plans is many-to-one: builds converge on "the
biggest of everything" and the identity of the parts is lost.

## What a family-slot composer changes

`src/weapons/modifiers/family_composer.gd` (`class_name FamilyComposer`) replaces
the scalar envelope with five family slots (contract C4):

| Family | Slot rule |
|---|---|
| `delivery` | exactly one; replaces the base profile's count/speed/life/radius/spread instead of max-merging with the old or base numbers |
| `movement` | exactly one; replaces motion bits, pierce, bounces, chain, homing and speed multiplier; bits are never OR-ed |
| `element` | up to 3 distinct ids with stack counts up to 3; numerical params add across picks and clamp to per-key caps; reactions are derived from the bounded element list |
| `trigger` | up to 3 distinct ids with stack counts up to 3; numerical params add across picks with per-key caps |
| `transformation` | at most one; its params multiply the composed stats with per-key caps |

`FamilyComposer.compose(base, picks)` returns the composed profile plus:

- `elements`, `triggers`, `reactions` (bounded lists), and `element_stacks` /
  `trigger_stacks` / `element_params` / `trigger_params` so the choice of
  parts stays visible;
- `delivery`, `movement` and `transformation` ids;
- `signature`: a sorted `family:id` list (duplicates preserved) built from the
  canonical pick ordering. Two builds that picked different ids therefore have
  different signatures even when the clamped numbers coincide.

Single-slot families resolve deterministically: the highest `priority` param
wins and ties break on the canonical `family|id|params` key. All picks are
sorted before any work, additive sums are accumulated in canonical order and
clamped only at the end, so reversing or shuffling the pick list produces the
same dictionary. There is no RNG, clock or engine-order dependency.

### Composer worked example

Base: `{count: 9, speed: 900, life: 1.5, radius: 20, spread: 50, damage: 1.2,
pierce: 4, motion: 6, ...}`. Picks: delivery `spread` `{count: 5, speed: 620,
life: 0.9, radius: 12, spread: 36}`, movement `homing` `{homing: 8, pierce: 0,
motion: 0}`, elements `burn` `{damage_scale: 0.8, duration: 1.2}` and `poison`
`{damage_scale: 0.45, duration: 2.0}`, trigger `explode` `{radius: 56,
damage_scale: 0.7}`.

- The delivery slot **replaces** the base: count 5, speed 620, life 0.9,
  radius 12, spread 36 (the base 9/900/50 are gone, not maxed).
- The movement slot **replaces** the base movement: pierce 0, motion 0,
  homing 8.
- Elements combine into `[burn, poison]` with summed params damage_scale 1.25
  and duration 3.2 and the derived reaction `[combust]`.
- The trigger slot yields `[explode]` with radius 56 and damage_scale 0.7.
- Signature: `delivery:spread|element:burn|element:poison|movement:homing|trigger:explode`.

Changing `spread` to `beam` or swapping `homing` for `orbit` changes the
signature and the composed fields even if every slot is filled to its caps,
which is the property the old max/OR merge could not preserve.
