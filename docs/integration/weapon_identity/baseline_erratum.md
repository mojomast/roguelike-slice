# WI-BASELINE v1 measurement erratum and v2 correction

Independent parent review rejected three measurement defects. The original v1 JSON artifacts are retained byte-for-byte as evidence; their gameplay outcomes are still valid, but the fields below must not be read as exact measurements. No production file was edited or resynced.

## 1. Campaign completion policy

**v1 defect:** a win required five end-boss kills and zero escapes anywhere. Production permits an earlier-sector escape and requires the final boss to be killed.

**Correction:** `campaign_complete` now requires actual `run_ended(won=true)`, five sector clears and a final end-boss kill. Earlier escapes are allowed and reported separately. `all_end_bosses_killed` and `all_bosses_killed` are separate achievements. A final escape remains a loss; an earlier escape followed by terminal player death remains `player_death`.

**Original runs affected:** none of the four v1 outcomes changes because every v1 run had five end-boss kills and zero escapes. The `boss_kill` outcomes remain valid.

## 2. Rail damage and kills

Production `damage_target` calls `RearViewMode._despawn_entity` on a lethal hit, which erases `target_hp`. Noncombat despawns use the same erasure. Therefore v1's surviving-entry subtraction did not observe lethal remaining HP and could not distinguish lethal from noncombat removal. New targets first seen after the pre-tick snapshot have the same uncertainty.

**v1 field reinterpretation:**

- `damage.rail.accepted_amount`: valid accumulated accepted-damage deltas.
- `damage.rail.effective_hp`: **lower bound only**, not actual effective damage.
- `damage.rail.overkill`: **upper bound only**, not actual overkill.
- `damage.rail.kills`: **invalid as a campaign total**; it was overwritten with each tunnel's current `flight.kills`, leaving only the latest tunnel value.

**v2 correction:** explicit `effective_hp_lower_bound`, `effective_hp_upper_bound`, `overkill_upper_bound`, `complete`, `incomplete_ticks`, `unresolved_removals`, and `untracked_spawns`. Lethal/noncombat removal is not guessed. Kill deltas are summed across all tunnels. Exact overkill is reported only where observation is complete; the aggregate v2 reports retain bounds.

## 3. Boss damage attribution

**v1 defect:** `row.name == enemy_id or enemy_id != ''` was true for every nonempty ID, so boss damage was attached to the latest row during overlap. The v1 per-boss `accepted_damage`, `effective_damage`, and `overkill` fields are therefore not reliable attribution. Boss outcomes and spawn-to-outcome durations are independent of this defect and remain valid.

**v2 correction:** `boss_spawned` maps the actual root boss entity instance ID to its own row. Every descendant `Health` component inherits that root mapping, including boss parts. Damage updates only that stable row; same-name and overlapping bosses do not fall back to the latest row. Raw rows declare `damage_scope=root_and_descendant_health`.

The side aggregate remains an **observed subset**: observer attachment after a world tick can miss a newly spawned entity damaged earlier in that tick. It is not a complete combat ledger.

## Versioned evidence

Parent re-review found an additional endpoint limitation: a target created and
removed wholly within one tick appears in neither HP snapshot. Future captures
mark ticks incomplete when a kill occurred or accepted damage is unaccounted
for, even when dictionary keys match. The preserved v2 aggregate already says
`complete=false`; its 179 incomplete ticks are a detected lower bound. Damage
bounds and total kills remain valid. No additional campaign rerun is claimed.

- Immutable v1: `baseline_seed7.json`, `baseline_seed11.json`, `baseline_seed23.json`, `baseline_seed7_repeat.json`.
- Corrected observer, limited to the two additionally authorized paired runs: `baseline_seed7_v2.json` and `baseline_seed7_repeat_v2.json`.
- Seeds 11/23 were not rerun. Their v1 rail and per-boss attribution fields retain the limitations above.
- Pure regression tests cover earlier-escape victory, final escape, later death, two-tunnel kill aggregation, lethal despawn, noncombat despawn, same-tick spawn, exact surviving-target observation and independent same-name boss attribution: **14/14, 56 assertions**.

Both v2 seed-7 runs illustrate why the labels matter: accepted rail damage is 1214.5267692; effective HP is bounded to [288.90016656, 1214.5267692]; overkill is only known to be at most 925.626602640001. There are 179 incomplete ticks, 120 unresolved removals and 120 untracked same-tick targets. The corrected campaign kill total is **145**, not v1's latest-tunnel 29. No true overkill value is claimed. Their corrected canonical gameplay fingerprints match at `062fb676f65c19a2316269e2bf6b1290d30db243dad1460f7ebcb4e6b6816471`.
