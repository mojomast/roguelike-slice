# WI-ACQUIRE — catalog, opening/recurring policy and offer panel

Status: direct API and integration proposal published early; implementation and
tests are being completed in the WI-ACQUIRE lease. No shared runtime, UI,
RunState/WeaponBuild/Rack/System, existing test or data file is edited by this
package. Parent owns engine/import/GUT verification and WI-ACCESS integration.

## Contract and lease

Implement `docs/integration/weapon_identity/acquisition_contract.md` under the
exact new-file lease in `docs/integration/weapon_identity/QUEUE.md`:

- `src/run/weapon_offer_catalog.gd` (+ UID when the parent's import generates it)
- `src/run/weapon_acquisition.gd` (+ UID)
- `src/ui/weapon_offer_panel.gd` (+ UID)
- `tests/run/test_weapon_acquisition.gd` (+ UID)
- `tests/ui/test_weapon_offer_panel.gd` (+ UID)
- `docs/progress/WI-ACQUIRE.md`

This package builds the live sorted whole `WeaponDef` catalog, the pure seeded
opening/recurring acquisition policy and the real coded UI offer panel. It does
not wire the campaign; `WI-ACCESS` supplies the live opening/draft/equip hooks
after the runtime owner releases those shared files.

## Direct API (stable handoff)

### `WeaponOfferCatalog` (`src/run/weapon_offer_catalog.gd`)

```gdscript
class_name WeaponOfferCatalog
extends RefCounted

const CATEGORY_PRIMARY: StringName = &"primary"
const CATEGORY_SECONDARY: StringName = &"secondary"
const DEFAULT_PRIMARY_ID: StringName = &"shot"

class Entry extends RefCounted:
    var weapon_id: StringName
    var display_name: String
    var category: StringName          # primary or secondary
    var kind: int                     # WeaponDef.Kind
    var role: String                  # e.g. "Primary · Projectile", "Secondary · Missile"
    var description: String
    var source_rule: String           # existing weapon rule for the card/default, or ""
    var source_card_id: StringName    # mapped UpgradeDef card id, or "" when no card exists
    var weapon: WeaponDef
    func is_primary() -> bool
    func is_secondary() -> bool
    func equip_text_for_slot(slot: int = -1) -> String
    func to_dict() -> Dictionary

static func load_live(registry: UpgradeRegistry = null) -> WeaponOfferCatalog
func entries() -> Array[Entry]                 # sorted by String(weapon_id)
func ids() -> Array[StringName]
func primary_entries() -> Array[Entry]
func secondary_entries() -> Array[Entry]
func by_category(category: StringName) -> Array[Entry]
func get_entry(weapon_id: StringName) -> Entry # null for unknown ids
func has(weapon_id: StringName) -> bool
func size() -> int
```

The catalog reads `WeaponLibrary` and, when supplied, the existing
`UpgradeRegistry` card metadata. It covers every shipped `WeaponDef`, including
the seven with no existing card (`shot`, `double`, `laser`, `missile`,
`missile_photon`, `missile_spread`, `missile_two_way`). Missile-slot weapons are
classified as secondary from live data: `WeaponDef.Kind.MISSILE`,
`RuleSet.DEFAULTS["missile_weapon"]`, or an existing card's `missile_weapon`
effect (so `mine_layer` is a secondary even though its firing kind is
`PROJECTILE`). Every other live `WeaponDef` is a primary. Pending
`data/archetypes_pending/` definitions are never catalogued or offered; only
executable live definitions are entries.

### `WeaponAcquisition` (`src/run/weapon_acquisition.gd`)

```gdscript
class_name WeaponAcquisition
extends RefCounted

static func opening_offer(catalog: WeaponOfferCatalog, run_seed: int,
        context: Dictionary = {}) -> Array[WeaponOfferCatalog.Entry]
static func recurring_offer(catalog: WeaponOfferCatalog, run_seed: int,
        sector: int, context: Dictionary = {}) -> WeaponOfferCatalog.Entry
static func is_eligible(catalog: WeaponOfferCatalog, weapon_id: StringName,
        context: Dictionary = {}) -> bool
```

Context is plain data copied by the caller; the policy never accepts or mutates
a `RunState`, `WeaponBuild`, `WeaponRack`, registry or RNG:

- `slot: int` (0 = A, 1 = B; default 0).
- `owned`: weapon ids and/or existing card ids already on the chosen slot.
- `other_owned`: optional ids on the parked slot (deprioritized, not banned).
- `banished`: weapon ids and/or existing card ids banished for this run.
- `exclude`: ids/card ids to skip for this draw (for example the last offer).
- `category`: optional explicit `&"primary"` / `&"secondary"` for recurring
  offers. Without it the category rotates deterministically from
  `(run_seed + sector + slot) % 2` (0 primary, 1 secondary) and falls back to
  the other category only when the chosen category has no eligible entry.

`opening_offer()` returns up to `OPENING_COUNT` (3) distinct primary choices,
excluding the standard `shot` gun because keeping the standard gun is the
panel's explicit keep action. It uses a private salt derived from `run_seed`
only, never the run's draft/sector RNG. `recurring_offer()` returns one
eligible entry or `null` when none remain, using a private salt derived from
`run_seed`, `sector`, `slot` and category. Same inputs always yield the same
preview without consuming caller RNG or mutating run state. Entries already held
by the chosen slot are excluded; entries held only by the parked slot are used
only when no fresh identity remains.

### `WeaponOfferPanel` (`src/ui/weapon_offer_panel.gd`)

```gdscript
class_name WeaponOfferPanel
extends Control

signal selection_changed(weapon_id: StringName)
signal slot_changed(slot: int)
signal equip_requested(weapon_id: StringName, slot: int)
signal keep_requested

func open_opening(entries: Array[WeaponOfferCatalog.Entry], slot: int = 0) -> void
func open_recurring(entry: WeaponOfferCatalog.Entry, slot: int = 0) -> void
func is_open() -> bool
func current_offer() -> Array[WeaponOfferCatalog.Entry]
func selected_entry() -> WeaponOfferCatalog.Entry
func selected_index() -> int
func destination_slot() -> int
func select_weapon(index: int) -> bool
func set_slot(slot: int) -> bool
func toggle_slot() -> bool
func equip_selected() -> bool
func request_keep() -> bool
```

The panel is built in code (no scene file). It shows real weapon names, roles,
descriptions and how Equip applies to slot A/B; opening keep is explicitly
`KEEP STANDARD GUN` and recurring keep is explicitly `SKIP WEAPON OFFER`.
Keyboard: 1/2/3 select, arrows move focus, Tab switches A/B, Enter/Space or
focused Equip/Keep activates, K keeps. Pad: d-pad moves focus, A activates,
L3 switches A/B, B keeps. While visible it swallows keyboard/pad input so
gameplay cannot fire, swap or pause behind it; mouse clicks use normal Button
presses. `equip_requested` fires once with the selected `weapon_id` and current
destination slot, then the panel hides; `keep_requested` fires once and hides.
No purchase step follows Equip; the intent/apply wiring belongs to the parent.

## Saved-equipment and immediate-equip integration proposal

This is the exact minimal schema/consumer proposal for WI-RUNTIME/WI-ACCESS to
implement after lease handoff. It deliberately adds **no generated UpgradeDef
and no new data file**.

### Persisted equipment representation

Add two optional typed fields to `WeaponBuild` (per-slot ownership, so swaps
already exchange them):

```gdscript
var primary_weapon_id: StringName = &""
var secondary_weapon_id: StringName = &""
```

- Validation uses `WeaponOfferCatalog.load_live()`: primary ids must name a
  catalog primary entry; secondary ids a catalog secondary entry; `&""` means
  legacy/stock. Unknown or wrong-category ids are refused on set.
- `WeaponBuild.to_dict()` writes both as strings. `from_dict()` reads them,
  validates against `WeaponLibrary` + the live catalog, and defaults missing or
  invalid ids to `&""`. Old snapshots therefore load as the unchanged legacy
  path. Never append a synthetic `UpgradeDef` id to `upgrade_ids`: every saved
  id remains a real `UpgradeRegistry` card, and equipment restores from
  `WeaponLibrary` directly.
- `RunSnapshot` already stores `weapon_slots` from `rack.to_snapshot()` and
  restores through `WeaponBuild.from_dict()`; `campaign_tunnel.gd` uses the same
  `rack.to_snapshot()` path. No snapshot version/schema change is needed beyond
  the two optional keys.
- Recommended apply API on `WeaponBuild` (or a small run helper owned by
  runtime): `equip_primary(id) -> bool`, `equip_secondary(id) -> bool`, bump
  `revision` on change (and clear `_family_plan` cache as other identity edits
  do). On the active slot, refresh `WorldContext.rules()` rebinding if needed;
  on the parked slot, only the build changes until swap.

### Immediate equip resolution

In `WeaponSystem` (owner: runtime), resolve explicit equipment before the
existing power-bar rules:

- `main_weapon(bar)`: if `rack != null` and
  `rack.current().primary_weapon_id != &""`, return
  `WeaponLibrary.get_weapon(primary_weapon_id)` when it exists and is an
  executable primary; otherwise keep the current
  `bar.weapon_for_group(&"main", "shot_weapon")` path.
- `missile_weapon(bar)`: if the active build has a valid explicit
  `secondary_weapon_id`, return it even when `bar.level(&"missile") <= 0`, so
  explicit Equip needs no MISSILE purchase; otherwise keep the current level
  gate + `missile_weapon` rule path.

Why this shape satisfies the contracts:

- **No extra purchase / immediate output**: with an empty power bar, the
  explicit primary/secondary is already the weapon returned on the next
  `WeaponSystem.update`/rail sync. No rule card, capsule or power purchase is
  required.
- **Power purchases keep their contracts**: the power bar layout, levels,
  capsule cursor, death penalty, options, labels, rank and legacy rule-driven
  weapons remain untouched when no explicit equipment is set. Explicit
  equipment is the authoritative gun for that build; ordinary slot-rewire cards
  remain distinct upgrade cards and keep working on non-equipped builds (or
  parent may choose to clear/translate an explicit override when a card is
  drafted).
- **Swaps / Fusion / tunnel continuity**: `WeaponRack.commit_swap` and
  `WeaponRack.rebind` already swap the active `WeaponBuild`; `RailWeapons._sync_loadout`
  already asks `side.main_weapon(bar)` and `side.missile_weapon(bar)`, so side
  play and rail tunnels share the same resolved equipment without a second
  mechanic. Fusion absorption still reads weapon ids/essences from the active
  `WeaponDef`; no Fusion code changes.
- **Valid saves**: only real `WeaponDef` ids and real `UpgradeDef` card ids are
  referenced; snapshot restore can resolve both through live registries.
- **PowerUpReceiver labels**: optional WI-ACCESS HUD polish can show the
  equipped gun's display name when the override is active; not required for
  firing.

### Live campaign hooks (WI-ACCESS)

1. **Fresh opening**: only on a newly created normal campaign (never on
   `_start_resumed` and not for autoplay/training/daily unless product chooses
   so): build catalog/context, call `WeaponAcquisition.opening_offer(catalog,
   run.run_seed, ctx)`, open `WeaponOfferPanel.open_opening(entries, active_slot)`.
   On `equip_requested(id, slot)` validate via catalog and set the chosen
   build's `primary_weapon_id` (immediate fire; no purchase). On
   `keep_requested` keep the stock gun explicitly. Record an opening-done flag
   on the run/snapshot (recommended optional `weapon_opening_done: bool` in
   `RunState` + `RunSnapshot`, default false) so resuming cannot repeat the
   offer even if the sector is replayed.
2. **Recurring draft**: in `_open_draft()` for sector >= 1, after the existing
   `run.roll_draft()` (and balancing/injections) leaves the ordinary 3-card
   offer and Mirror/Solar proof offers intact, derive context for the current
   target slot (`owned = build.upgrade_ids + explicit equipment + applicable
   slot-rule card ids`, `other_owned = parked slot equivalents`, `banished =
   registry banished card ids + any per-run banished weapon ids`, `exclude =
   ids offered last time`) and call `WeaponAcquisition.recurring_offer()`.
   If non-null, present `WeaponOfferPanel.open_recurring(entry, slot)` as an
   additional draft choice/panel; Equip applies build equipment, Keep/Skip
   leaves the existing draft untouched. Never roll weapon previews from
   `run._draft_rng` or `sector_rng`; the policy uses its own derived seed.
   Preserve existing banish behavior; card banishes exclude the mapped weapon
   via `source_card_id`, and per-run weapon banishes need a small optional
   `RunState`/snapshot list if the parent wants no-card weapons banishable.
3. **Lab**: WI-FREEPLAY should use `WeaponOfferCatalog.load_live()` for its
   primary and missile-secondary lists and the same `primary_weapon_id` /
   `secondary_weapon_id` fields/validation on its temporary config, so lab and
   campaign semantics stay identical.

No data files are proposed by this package. Any shared field/API edits above
belong to the runtime/WI-ACCESS leases, not this worker.

## Done in this lease

- `src/run/weapon_offer_catalog.gd`: live sorted catalog over all 28 shipped
  `WeaponDef`s (22 primary, 6 secondary), with existing card metadata
  (`source_card_id`/`source_rule`) kept separate from the actual weapon entry.
  Covers the seven no-card guns; classifies `mine_layer` as a missile secondary
  from its `missile_weapon` card mapping; excludes pending archetypes; provides
  name, role, description and slot-specific Equip text.
- `src/run/weapon_acquisition.gd`: pure seeded `opening_offer` (three distinct
  non-stock primary choices), `recurring_offer` (one primary/secondary entry or
  null), `is_eligible`; private `SeededRng` salts; no RunState/WeaponBuild/RNG
  mutation; context matching by weapon id or existing card id for owned,
  parked-owned, banished, excluded and explicit category; fresh-over-parked
  preference; unknown ids ignored safely.
- `src/ui/weapon_offer_panel.gd`: coded real offer panel with opening/recurring
  titles, real names/roles/descriptions, explicit A/B destination toggle and
  Equip text, explicit `KEEP STANDARD GUN` / `SKIP WEAPON OFFER`, keyboard focus
  (arrows, 1/2/3, Tab, Enter/Space, K) and pad focus (d-pad, A, L3, B), input
  swallowing while open, one-shot Equip/Keep intents.
- `tests/run/test_weapon_acquisition.gd`: full catalog/category/card coverage,
  seed-reproducible three-choice opening, fixed seed batch variety, deterministic
  rotating primary/secondary recurring offers, explicit category distinction,
  equipped/card-id/banished/excluded/unknown handling, repeated-offer avoidance,
  parked-slot deprioritization, all-owned/all-banished empty cases, and preview
  isolation from caller draft RNG and run snapshot state.
- `tests/ui/test_weapon_offer_panel.gd`: opening/recurring real-name/role/slot
  and explicit keep/skip display, one-shot Equip/Keep intents, keyboard focus
  path, number-key immediate flow, pad d-pad/L3/A keep-skip focus path, input
  swallowing while open, inert hidden state, and empty-offer safe behavior.
- No shared runtime/UI/data/existing test files were edited; no engine, import,
  test runner, Git commit/push or subagent was used in this lease.

## Verification handoff (parent)

No engine/import/shared-cache access was used here, so these checks are written
but **not executed in this lease**.

First parent engine-wrapper run (`/tmp/opencode/wi-acquire-menu-targeted.log`):
- `tests/ui/test_weapon_offer_panel.gd`: **10/10 passed**.
- `tests/run/test_weapon_acquisition.gd`: failed to collect at parse time because
  `assert_eq_deep` was called with a third message argument (GUT 9.7 accepts only
  two). Corrected the fixture assertion to `assert_eq_deep(after, before)`,
  preserving the same full deep-equality check, and checked all other GUT assert
  call signatures used by both new test files against `addons/gut/test.gd`.
  Parent reruns the targeted policy suite.
- The three menu/lab test failures in that log belong to another worker's menu
  suite and are untouched here.

Parent should run:

- `tools/run_tests.sh -gselect=test_weapon_acquisition.gd`
- `tools/run_tests.sh -gselect=test_weapon_offer_panel.gd`
- Parser/static checks and the full CI suite after WI-ACCESS integration.
- Generate and commit `.gd.uid` files for the three new source files and two new
  test files during the parent import pass.

## Left / integration acceptance (not claimed by this package)

- Parent/WI-ACCESS applies the saved-equipment proposal above to `WeaponBuild`,
  `WeaponSystem`, `RunController`, `RunSnapshot`/`RunState` and any HUD label
  polish, then runs the real-campaign proofs:
  - fresh normal campaign -> opening panel -> Equip a non-default gun -> first
    fight fires that gun immediately with no purchase/card;
  - later sector normal draft includes an eligible acquisition while preserving
    the Mirror/Solar proof cards and ordinary three-card draft;
  - save/load round-trip restores both builds' primary/secondary equipment and
    tunnel return keeps the active build's gun firing (same `main_weapon` /
  `missile_weapon` path used by `RailWeapons._sync_loadout`);
  - resume never reopens the opening offer (needs the opening-done persistence
    flag proposed above);
  - banishing a mapped existing card excludes its weapon acquisition, stale
    unknown equipment ids in old saves fall back to the legacy path, and the
    Weapon Lab reads the same catalog/equipment fields.
- Pure policy/panel tests alone are not the integration acceptance; do not mark
  the campaign wiring done until those real-main tests exist and pass.
