# EVO-ARCH-1: shared archetype architecture

## Done

- Added the standalone `ArchetypeDef` resource, `ArchetypeBehaviour` callback
  base, `EffectEvent` identity/attribution value, `EffectBudget` admission
  controller, and validated `ArchetypeLibrary` catalog.
- Authored data-only Mirror Engine, Solar Lance, Graviton Well and Chrono
  Fracture proofs. Each has the required design fields, affinities,
  compatibility data and two originally named evolutions.
- Added the four budget contract tests and the four-archetype data contract
  test. No runtime registration, autoload, scene, input or project setting was
  changed.

## Contract

### ArchetypeDef

`data/archetypes/<id>.tres` is an `ArchetypeDef`. `id`, `display_name`, the four
mechanic/positioning/weakness/skill text fields, `element`, `delivery`,
`silhouette_key` and `audio_recipe` are required by `validate()`. Presentation
keys are identities only; their art and audio do not need to exist yet.

`charge_affinity` and `reflect_affinity` use `Affinity.NONE`, `USES` or
`TRANSFORMS`. `compatible_families` accepts only `delivery`, `movement`,
`element`, `trigger` and `transformation`. `incompatible_with` accepts family
names and archetype ids; a pair is incompatible when either definition names
the other id or a family the other accepts. The library rejects invalid or
duplicate definitions and reports unknown incompatibility ids through
`validation_errors()`. Use `are_compatible()` or `compatibility_errors()` when
assembling a pair.

Every archetype has at least two entries in `evolutions`. Each dictionary has:

- `id`: stable `StringName` id, unique within the archetype;
- `name`: player-facing evolution name;
- `requires`: data describing its prerequisite families or other conditions;
- `effect_summary`: the behaviour contract for its implementation ticket;
- `params`: a `Dictionary` of tuning values, with no runtime asset dependency.

### ArchetypeBehaviour

A runtime archetype extends the `RefCounted` base and overrides only the
callbacks it needs: `on_fire(ctx)`, `on_tick(dt, ctx)`, `on_hit(event)`,
`on_kill(event)`, `on_reflect(event)`, `on_charge_stage(stage, ctx)` and
`on_swap(in_or_out)`. `ctx` is a plain `Dictionary` supplied by the eventual
wire layer, never `GameWorld`. `on_swap(true)` means swap in and `false` means
swap out. Events are `EffectEvent` instances.

Mutable behaviour state belongs in the subclass. `snapshot()` returns a
JSON-safe dictionary with `v: 1`; `restore(data)` accepts that dictionary.
Subclasses should preserve this version key and ignore unknown keys. Neither
the base nor its callbacks read wall-clock time, global RNG or engine
singletons.

### EffectEvent and EffectBudget

`EffectEvent` carries `source_id`, `archetype_id`, `effect_id`, `generation`
(`depth` is an alias), `tick` and `sequence`. `target_id`, `damage` and
`damage_kind` provide explicit damage attribution; `attribution()` returns that
portion and `identity()` returns the stable effect identity. `derive()` copies
source attribution and payload, increments generation and appends the parent
pair to `ancestry`. Tick and sequence default to -1, allowing the budget to
stamp them once at submission.

The fixed-step lifecycle is:

1. `begin_tick(tick)` with a strictly increasing simulation tick;
2. `submit(event)` for each new effect;
3. `drain()` and execute the returned accepted events;
4. `release_secondaries(count)` when accepted secondary entities expire.

Defaults are depth 3, 48 accepted events per tick, 64 live secondaries and 128
history rows. The constructor can lower these bounds for tests or balance
probes. Depth 3 is inclusive. Invalid events, excess depth and ancestry cycles
are `REFUSED`. Work beyond a capacity is `DEFERRED`, except cosmetic-only work
that needs a secondary when the secondary cap is full: that work is dropped so
gameplay work can survive. Deferred events retain their original identity and
are retried on the next `begin_tick()` in `(tick, sequence)` order. Draining
accepted work does not release secondary reservations because entities may
outlive the tick.

`counters()` exposes accepted, deferred, refused, dropped-cosmetic, refusal
reason, pending, per-tick, secondary, peak, depth and history counters for the
balance lab. `history()` returns a chronological, bounded snapshot of admission
decisions. All ordering is deterministic and the module allocates no nodes.

### Proof assumptions

- Mirror Engine names `ProjectileClass ABSORBABLE/REFLECTABLE` only as text.
  EVO-REFL-1 owns that future class; this ticket deliberately does not import
  or define it.
- Solar Lance's continuous beam and charge commitment, Graviton Well's
  temporary anomalies, and Chrono Fracture's bounded tick-stamped replay are
  data contracts only. Their behaviours belong to later archetype tickets.
- Evolution `requires` is intentionally data rather than a hard-coded schema
  so evolution tickets can define prerequisite evaluation without changing
  this base resource.

## How to add an archetype

1. Create `data/archetypes/<id>.tres` with `script` set to
   `src/weapons/archetypes/archetype_def.gd` and fill every required field.
2. Declare affinities and compatible/incompatible families. Reference another
   archetype by id only when a combination must be forbidden.
3. Add at least two evolution dictionaries with unique ids, original names,
   prerequisites, effect summaries and tuning params. Do not add behaviour to
   the resource.
4. In the archetype's own implementation ticket, subclass
   `ArchetypeBehaviour`, keep state deterministic and snapshot-safe, and emit
   attributed `EffectEvent` children through `EffectBudget` rather than
   recursively executing effects.
5. Load the catalog with `ArchetypeLibrary.load_dir()`, require an empty
   `validation_errors()`, and test the new content and behaviour in the ticket
   that owns them. Runtime wiring remains a separate coordinator-owned ticket.

## Test results observed

- `timeout 600 tools/run_tests.sh -gselect=test_effect_budget.gd`: 4/4 tests,
  37 assertions passed.
- `timeout 600 tools/run_tests.sh -gselect=test_archetype_defs.gd`: 1/1 test,
  75 assertions passed.
- `timeout 2400 tools/run_tests.sh`: 533 scripts, 2,264 tests, 2,260 passing,
  115,942 assertions, 4 pending/risky and no failures in 1218.021 seconds.
  Pending rows were the three GPU-only Neon Storm checks and the documented
  stage 3 chronology check. Existing unrelated engine cleanup warnings were
  also printed; no archetype test warned or failed.

## Left

- Individual archetype behaviour implementations and their evolution rules.
- EVO-REFL-1 projectile classification, presentation assets/audio recipes and
  the coordinator's runtime WIRE ticket.
- Balance-lab UI consumption of the exposed counters.

No existing test blocked this ticket. No files outside the assigned lease were
changed, and all changes remain uncommitted.
