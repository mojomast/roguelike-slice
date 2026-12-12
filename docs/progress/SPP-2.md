# SPP-2 progress: polish, replayability, graphics and sound

## How it was built

The coordinator first committed the shared contracts: the EventBus signals and
the 15 new sound hooks with fallback synths. Then four workers ran in parallel,
each in its own git worktree with a disjoint file list (sound, meta progression,
elites and orbs, graphics). The coordinator merged them, fixed the seams and ran
the full suite.

## Done

- **Meta progression** (docs/META.md):
  - The profile lives at `user://profile.cfg`. When the GUT runner is driving
    the engine it switches to `user://profile_under_test.cfg`.
  - Pew Pressure has 8 cumulative conditions, each worth x1.15 score, and the
    ladder unlocks by clearing it.
  - The Daily Run uses an FNV-1a date seed and grants a deterministic gift card.
  - Personal bests are kept per mode.
  - The Fusion Codex fits 24 recipes and adds hints after 3 discoveries.
  - The end screen shows the mode, NEW BEST and the run's discoveries.
- **Elites and Essence Orbs** (docs/FUSION.md):
  - Rolled elites now spawn. Before this, the flag was dropped on the way to
    the spawner.
  - Each elite drops an orb whose essence is chosen with a deterministic RNG
    child, preferring essences the core lacks.
  - Up to 2 orbs are infused (FIFO).
  - The HUD shows infused chips, an infusion toast and a NEW FUSION DISCOVERED
    line on the ignition banner.
- **Graphics:**
  - Player bullets and the muzzle flash take the recipe colour.
  - A chain fever edge glow and danger/last-life edge feedback (both respect
    reduced motion).
  - Layered muzzle, impact, graze and explosion VFX, and a shield-hit chroma
    pulse.
  - A speed afterimage at Speed 2+.
- **Sound** (docs/AUDIO_SFX.md):
  - All 37 hooks are rendered offline with layered synthesis (numpy/scipy,
    deterministic) to `assets/audio/*.ogg`, about 330 KB in total.
  - The director plays on an SFX bus with per-hook gain, voice caps, minimum
    gaps and pitch jitter.

## Balance notes

- Turning elites on cost the bot seeds 0 and 9 at the original rate
  (0.08 × rank, cap 0.25, about 30 elites a run).
- At 0.04 × rank (cap 0.12) the bot wins seeds 0-23, with 7-21 elites a run.
- Elites only appear from sector 2 on, because the rank at sector start is 0 in
  sector 1.

## Seams fixed during integration

- **Elite spawn signal:** the elites worker first passed elites as an optional
  sixth argument of `spawn_requested`, sent only when true. That is now a
  separate `elite_spawn_requested` signal, so `spawn_requested` keeps its shape.
- **Muzzle tint and afterimage:** these needed files outside the graphics
  worker's list, so the coordinator added them.
- **Profile in other suites:** tests that boot `main.tscn` no longer touch the
  player's profile file.

## Left / follow-ups

- **File size:** `run_controller.gd` (~410 lines), `bullet_field.gd` (~400) and
  `weapon_system.gd` are over the ~300-line guideline. Each needs its own
  refactor ticket.
- **Settings:** a dedicated "flashes" toggle. The overlays key off
  `reduced_motion` for now.
- **Recipe banner:** recipes that flip back and forth as infusions churn can
  re-show the ignition banner. A short cooldown per recipe would help if
  playtests find it noisy.
- **Sound check:** the sounds were checked with spectrograms and loudness
  numbers, not by ear in game. Give them a listen.
- **GPU check:** visuals were checked in software GL renders (gl_compatibility),
  not Forward+ on a GPU.
