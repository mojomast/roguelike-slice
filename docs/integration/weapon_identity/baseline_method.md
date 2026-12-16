# WI-BASELINE reproduction and metric definitions

## Environment

- Program base: `3fa0b009`, descendant of merged Bullet Ballet `136fbc7b`, **before the Cel Shock Continue/bonus typing-modal UI fix** (`b2fe7656` on the release base). Later production/runtime/composer changes are not synced into this cache; source revalidation uses Git blobs at `3fa0b009`.
- Engine: Godot `4.8.stable.official.6b1d9928d` at `/tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64`.
- Project used for execution: `/home/mojo/.cache/bb-camera`. Before use, SHA-256 comparison against the program-base worktree found zero mismatches in 1,747 files under `src/`, `data/`, plus `project.godot`.
- Every run uses a new `XDG_DATA_HOME`. Autoplay makes `RunController.profile.read_only=true`; no pressure, daily, Type Pew, level, loadout, skin, weave, training, or seeding cheat flags are supplied.
- The driver runs real `src/core/main.tscn` and `RunController`, including its title timer, actual Autopilot, drafts, first routes, automatic meta stops, typing inserts, campaign tunnels and end screen transition. It does not call `tools/campaign_report*.gd` or `tests/helpers/run_sim.gd`.

## Commands

From the program-base worktree, after copying the leased scripts/test into the cache and importing once:

```bash
XDG_DATA_HOME=/tmp/opencode/wi-baseline-profile-import \
  /tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64 \
  --headless --path /home/mojo/.cache/bb-camera --import \
  --log-file /tmp/opencode/wi-baseline-import.log
```

One production campaign (replace both occurrences of 7 and the profile directory for other seeds):

```bash
XDG_DATA_HOME=/tmp/opencode/wi-baseline-profile-seed7 \
  timeout 600 /tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64 \
  --headless --path /home/mojo/.cache/bb-camera \
  -s res://tools/weapon_identity_baseline.gd \
  --log-file /tmp/opencode/wi-baseline-seed7.log -- \
  --autoplay --seed=7 --max-steps=120000 \
  --output=res://docs/integration/weapon_identity/baseline_seed7.json
```

New metric contract:

```bash
XDG_DATA_HOME=/tmp/opencode/wi-baseline-profile-test \
  /tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64 \
  --headless --path /home/mojo/.cache/bb-camera \
  -s addons/gut/gut_cmdln.gd -gselect=test_weapon_identity_baseline.gd -glog=2 \
  --log-file /tmp/opencode/wi-baseline-test.log
```

Always inspect logs for `SCRIPT ERROR`, parse/collection errors and ignored scripts; an exit code alone is insufficient. The current scene retains known shutdown diagnostics for two ObjectDB instances/one resource.

## Driver timing

The scene is instantiated after normal project autoload initialisation. The observer disables automatic processing on the existing world and RunController, then calls `world.step(1/60)` when running followed by `controller._process(1/60)`. It does not replace any player intent or modal decision. A run ends on the actual `run_ended` signal before the bot's five-second restart. The cap is a timeout, never a win. Two initial scene-tree frames allow normal `_ready`/deferred shell setup, so host title-timer fractions and driver-step indices are not gameplay determinism fields.

## Outcome policy

- `boss_kill` / `campaign_complete`: actual `run_ended(won=true)` plus five sector clears and a final end-boss kill. Earlier-sector escapes are permitted and reported separately. `all_end_bosses_killed` and `all_bosses_killed` are distinct achievements, not completion requirements.
- `boss_escape`: a losing run whose latest end-boss outcome is an observed escape.
- `player_death`: a losing run with zero final lives and observed deaths; this takes precedence over an earlier-sector escape.
- `timeout`: driver cap before actual run end.
- `invalid`: missing or contradictory evidence, including a claimed win without all sector clears or a sector-5 boss kill.

Mid-boss kills are separate from end-boss kills. A final-sector escape cannot produce a campaign win; an earlier-sector escape does not invalidate a later final kill. Raw `world.sector_finished(won=true)` alone is never treated as campaign completion.

## Measurements and gaps

- **Side accepted damage:** the amount delivered to `Health.damage` and emitted by `Health.damaged`, after gameplay multipliers and armament rejection. **Effective HP** is tracked HP removed; **overkill** is `max(0, accepted-effective)`. Observer attachment occurs after world ticks, so damage to a newly spawned entity in that same tick can be missed; this is an observability lower bound, not a complete combat ledger. No weapon/fusion/weave attribution is available from this signal.
- **Rail accepted damage:** deltas of `CampaignFlight.damage_total`, which increments only when `damage_target` accepts damage. Lethal and noncombat despawn both erase `target_hp`, and a newly spawned target may be absent from the pre-tick snapshot. V2 therefore reports **effective-HP lower/upper bounds and overkill upper bound**, plus completeness flags and unresolved removal/spawn counts. It does not claim accepted-minus-lower-bound is actual overkill. Kill deltas are summed across tunnels. Guardian armour rejection is excluded by the production authority. See `baseline_erratum.md` for v1 field limits.
- **Boss attribution:** the observer maps the actual root boss entity instance ID to its row at `boss_spawned`; every descendant Health component uses that root mapping. Same-name or overlapping bosses never fall back to the latest row.
- **Boss duration:** fixed world ticks from `boss_spawned` to kill/escape, divided by 60. It is not a human wall-clock measurement and includes any fixed-step boss typing time.
- **Charge:** side `CombatKit.charge_shots/charge_bullets`; rail is the authored 60-tick charge opportunity reward latch, not a universal staged-charge event count.
- **Reflection:** side `ReflectChain.last_reflect_s` changes and perfect payload hit-stop; rail is the authored reflection opportunity latch. No unambiguous public perfect-reflect EventBus signal exists.
- **Swap:** actual active-rack index changes; requests are recorded separately. A request on cooldown is not a swap.
- **Graze:** actual final RunController/RunState stats (`grazes` in `end_stats`). Overdrive energy, activation/finisher counts, finale archetype and conversions come from the real overdrive signals.
- **Difficulty:** min/last/max of the live `ctx.resolved_difficulty`, sampled every 15 driver steps. Raw `build_power_last` is enemy-HP scale H, not raw offense. Full formulas and consumers are in `baseline_difficulty.md`.
- **Performance:** nearest-rank host milliseconds for `world.step` plus RunController processing, observation excluded, with entity/bullet/pickup maxima. Headless dummy rendering means these are not rendered frame times or cross-machine budgets.
- **Economy:** actual drafts/offers/picks, routes, power activations, shop purchases/prices, wallet and earned reasons, route beats, boons and relics. Bot choices are not human preference evidence.
- **Determinism:** compare gameplay fingerprints, excluding host performance/wall time/output path, driver scheduling indices and runtime instance IDs used only for observation identity. Different seed policies are not paired experiments. The initial batch was four full campaigns: 7, 11, 23 and repeat 7. Review corrections authorized exactly two additional paired seed-7 v2 runs; no new 11/23 sweeps.

Not measured: audio audibility/mix approval, human play, visual quality, per-weapon DPS attribution, every charge stage, generic multi-reflection rates, rendered CPU/GPU frame cost, or a statistically adequate seed sweep. Those remain unknown rather than zero-valued claims.
