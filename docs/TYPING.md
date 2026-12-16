# Typing mode

A developer guide to typing mode: what it is, which files implement it, and how
to extend it with data. Everything here is read from `src/typing/` and the
resources under `data/typing/`; the code is the source of truth when this page
and the code disagree.

## Overview

A **typing segment** is a planned stretch of a level or boss fight where the
player types instead of flying. The ship keeps its place, glyph shots drift in,
and the keyboard becomes the weapon:

- Typed **letters** are matched against the live targets. A letter that matches
  the locked (or newly locked) target's next character is accepted; a letter
  that also deflected a glyph shot is never punished when it matches nothing.
- **Words** are the unit of score. Finishing one adds chips and a point of
  combo, and the running chips x mult is the segment score.
- **Combos** climb through five tiers. Reaching a tier grants its reward:
  a banner, shield hits, an ability word, or a multiplier boost (the reward
  table later in this page).
- **Phrases** are chains of words. Only the current word in a phrase is
  lockable, and clearing the whole phrase pays a per-word bonus.

**Typing difficulty is separate from Pew Pressure.** Pew Pressure is the run's
rank ladder (`data/pressure/`); typing mode has its own four-stop ladder in
`data/typing/difficulty/`, selected by `Settings.typing_difficulty`. A hard
typing profile does not raise Pew Pressure, and a high-pressure run does not
make words longer. A stage opts into segments with `StageDef.typing_segments`,
and `Settings.typing_segments_enabled` turns the whole feature on or off.

## Grace period

The first level opens with a **typing grace**: `StageDef.typing_grace_time`
(seconds of stage clock) during which no hybrid `TIME` segment or boss typing
phase starts. Inside the window a due `TIME` segment stays pending and begins
once the grace has elapsed; a boss phase that triggers inside it is consumed as
a skip, so the boss plays as a normal shooter fight and is never put into a
typing hold. The grace belongs to the stage clock and resets with a new stage or
sector. `stage_1.tres` sets it to 60 s; other stages leave it at 0, which is
identical to the pre-grace behaviour. Type Pew ignores the grace.

## Module map

One row per script under `src/typing/`.

| File | Purpose |
|---|---|
| `typing_engine.gd` | `TypingEngine`: pure target/lock/mistake/combo/scoring logic behind the `TypingSegmentDef`; no drawing, input or RNG. |
| `typing_difficulty_def.gd` | `TypingDifficultyDef`: the data model for one difficulty (word bands, phrase bands, case/punctuation, approach and shot multipliers, mistake rule, combo tiers, target wpm). |
| `word_bank_def.gd` | `WordBankDef`: one themed bank of words, phrases and ability words, with deterministic banded sampling. |
| `typing_input.gd` | `TypingInput`: a Node that buffers printable typed text from `InputEventKey.unicode` and hands it to gameplay once per tick. |
| `typing_autopilot.gd` | `TypingAutopilot`: the deterministic bot that types a given text at a requested wpm, optionally inserting seeded wrong letters. |
| `typing_settings.gd` | `TypingSettings`: loads a difficulty profile from `Settings.typing_difficulty` and exposes the four ids and display names. |
| `typing_segment_def.gd` | `TypingSegmentDef`: one authored segment (trigger, timing, approach, word bank, roster, live-word cap, glyph rate, optional phase) plus `validate()`. |
| `typing_phase_def.gd` | `TypingPhaseDef`: the boss-phase face of a segment (mechanic, phrases, damage per word, phrase timer, fail pattern, words per phase). |
| `typing_rewards.gd` | `TypingRewards`: loads the tier table and tracks which tiers a segment has already granted. |
| `typing_reward_def.gd` | `TypingRewardDef`: one tier's banner and ordered reward entries (`BANNER`, `SHIELD`, `ABILITY`, `MULT_BOOST`). |
| `typing_director.gd` | `TypingDirector`: owned by `GameWorld`; starts TIME segments from `StageDef.typing_segments`, pauses the wave director, docks the ship, turns keystrokes into engine input and flies word carriers at the ship. |
| `typing_carrier.gd` | `TypingCarrier`: one word-carrying enemy with a swappable approach Callable and a placeholder word tag. |
| `typing_mechanic_rules.gd` | `TypingMechanicRules`: pure table turning a boss `TypingPhaseDef.Mechanic` into rule modifiers (sequential, simultaneous words, speed, bonus words, timer bonus and beat, redaction, passes). |
| `typing_combat_rules.gd` | `TypingCombatRules`: pure Program I typing combat rules (unique-opening word picks, reflect/charge/chain/priority/weakpoint/branch/recovery outcomes, typo grace and build modifier table). |
| `typing_combat_bridge.gd` | `TypingCombatBridge`: metadata-driven opt-in adapter for unique-opening combat picks, per-word timing and typo metrics, build-aware outcome payloads, recovery picks and the director's combat-outcome signal. |
| `typing_boss_phase.gd` | `TypingBossPhase`: pure state of one boss typing phase (timer, damage per word, phrase cycling, done). |
| `glyph_shot_field.gd` | `GlyphShotField`: pure logic for the letter capsules enemies fire at the ship; typing the letter inside the deflect ring reflects the nearest matching shot back at its shooter. |
| `approach/` | `TypingApproach` and its five path styles (`approach_lanes.gd`, `approach_lattice.gd`, `approach_veins.gd`, `approach_panels.gd`, `approach_hex.gd`): pure position-over-time math for enemies converging on the ship, one style per level theme. |
| `view/` | `TypingView` (`typing_view.gd`) and `typing_desaturate.gdshader`: the Lock-On Iris viewport (camera push-in through `CameraRig.base_zoom`, letterbox bars, iris vignette, desaturation, slower parallax). |
| `src/ui/typing/` | `TypingTicker`, `TypingWordTags` and `TypingGlyphLayout`: the word UI (bottom ticker, per-enemy tags, per-letter layout and cue timers). |

## Boss typing phases at runtime

Boss segments (`MID_BOSS_PHASE` and `BOSS_PHASE`) are played by the same
`TypingDirector` as timed segments. It watches the world's boss brains while
idle and opens a boss segment once per boss instance and phase, when the brain
has finished its entrance and reached `segment.phase_index`. The mid boss and
the end boss are tracked independently. If `Settings.typing_segments_enabled`
is off the trigger is consumed as a skip, so the segment never starts late.

- **Hold.** `BossBrain.typing_hold` pins the hull where it is, silences the
  main guns, part guns and beams, and makes the boss invulnerable to everything
  except typing. Releasing the hold resumes the phase's move definition
  untouched. Only enemy bullets are cancelled when a boss segment opens; normal
  enemies stay. The grace period is 0.6 s instead of 1.5 s.
- **Words.** The phrase is split with `TypingMechanicRules.phrase_words` and the
  words appear as bodiless diamond `TypingCarrier`s on a stationary arc above
  the docked ship. Sequential mechanics chain the words as a phrase; simultaneous
  mechanics (for example `OVERRIDE_RING`) spawn independent targets and dim the
  words outside the currently unlocked window. `CLOT_BURST` style bonus words
  come from the segment bank, count as words, chips and combo, and deal no
  damage.
- **Damage.** A finished damage word removes `damage_per_word` of the boss's max
  hp through `GameWorld.damage_boss_typing()`, the normal damage path, so
  health events, salvage thresholds and hp-driven phase changes happen as usual.
  Finishing the required number of words damages the boss to just below the next
  phase's `starts_below` threshold (zero for the last phase) and lets the normal
  hp logic advance the phase or kill the boss. The duration cap only releases
  the hold; it never forces a clear.
- **Failure.** When `phrase_time` runs out the segment's `fail_pattern` is fired
  through the boss's first emitter (every authored burst at its spacing), the
  phrase restarts and the current words respawn. The emitter's normal pattern
  index, bursts and spin are restored around the manual volley.
- **Reset.** Per-stage boss trigger state resets when a new stage or sector is
  configured.

Simulation guards: `test_typing_boss_runtime.gd` pins the behaviour above;
`test_typing_boss_sim.gd` plays the mid and end boss typing segment of every
level at all four difficulties with the autopilot; `test_typing_sim.gd` does the
same for the first timed segment.

## Type Pew (typing-only run mode)

Type Pew is a third run mode next to normal and Daily. `RunOptions.MODE_TYPING`
(`"typing"`) is chosen with the TYPE PEW row of the run options panel (press
`T` or click it) or the `--typepew` command line flag. It is mutually
exclusive with Daily, it plays at pressure 0, and its label is "Type Pew".

- **Waves become words.** The level is played entirely in the Lock-On Iris view.
  `GameWorld` points `StageDirector.spawn_interceptor` at
  `TypingDirector.accept_wave_spawn`, so every enemy a `WaveDef` (or a track
  set piece) would spawn becomes a word carrier instead, in the authored
  timeline order. The director copies the level's first `TIME` segment at
  runtime for the word bank, approach style, live-word cap and difficulty
  response and removes its time limit. No second wave table exists. The queue
  survives boss interruptions, and carriers still waiting count as wave
  enemies for the normal end-of-wave grace.
- **Kills.** A word carrier kill counts as a kill and adds score, and follows the
  normal kill path where it can without a live enemy body: kill events,
  bullet cancel, formation clears, drop-table rolls (a `typing_drops` child
  stream, so no existing seeded stream shifts) and elite essence orbs. Death
  bullets and death-spawned children need a live body and are not reproduced.
- **Bosses.** Every boss hp phase is a typing phase, even when
  `Settings.typing_segments_enabled` is off. Authored boss segments stay
  authoritative; phases without one get a runtime copy of typing data, with a
  word-bank derived fallback. Boss segments do not expire back into piloting,
  wave typing resumes after an incomplete phase, and the sector result ends
  the continuous state. The pilot or autopilot intent is saved once at the
  outermost entry and restored when Type Pew really ends.
- **Drafts.** A Type Pew run drafts only from `data/typing/cards`. Normal and
  Daily runs never see typing cards.
- **Best scores.** Each typing difficulty keeps its own best, keyed by
  `Profile.typing_mode_key()` (for example `typing_hard`); other modes' keys and
  the save format are unchanged. The end screen is labelled "Type Pew".
- **Signals.** The existing two-argument `run_options_changed` signal is pinned
  by tests, so the Type Pew flag travels on a runtime user signal named by
  `RunOptions.TYPE_PEW_OPTIONS_SIGNAL`.
- **Not done.** Daily Type Pew (the same seed system) is a later ticket.

`test_type_pew_mode.gd` holds the contract, including a whole-level seed 7
autopilot clear of level 1.

## Content folders

| Path | Contents |
|---|---|
| `data/typing/difficulty/` | One `.tres` per difficulty: `super_easy`, `easy`, `medium`, `hard`. |
| `data/typing/words/` | The word/phrase banks: `common`, `neon_reef`, `iron_lattice`, `crimson_vein`, `cel_shock`, `hive_forge`, and the `abilities` command bank. |
| `data/typing/rewards/` | Five `TypingRewardDef` tiers: `tier_1` through `tier_5` (combo tiers 1-5). |
| `assets/ui/typing/` | The typing UI art kit (also `levels/` per-level frames and path decals, `plates/` boss word plates and lock slots, `abilities/` ability icons and the Type Pew badge): `ticker_frame`, `caret`, `glyph_shot`, `deflect_ring`, `lock_reticle`, `letterbox_bar`, `iris_vignette`, `combo_badge_1`..`combo_badge_5`, plus the `build_typing_ui.py` generator and a contact sheet. Code reads art through keys, never by hard-coded PNG path. |

## Difficulty table

Copied from the four `.tres` files. Word and phrase lengths are inclusive
ranges; "approach" and "glyph" multiply the segment's base speed and glyph-shot
rate.

| Difficulty | Word length | Phrase words | Approach speed | Glyph rate | Mistake rule | Case / punctuation | Target wpm |
|---|---|---|---|---|---|---|---|
| Super Easy | 3-5 | 2-3 | 0.5x | 0.4x | `NONE` (and any key counts) | case-insensitive, punctuation stripped | 10 |
| Easy | 3-6 | 2-4 | 0.75x | 0.7x | `STEP_AFTER_N` (3 consecutive mistakes) | case-insensitive, punctuation stripped | 20 |
| Medium | 4-9 | 3-5 | 1.0x | 1.0x | `STEP` (every mistake) | case-insensitive, punctuation stripped | 35 |
| Hard | 5-12 | 4-8 | 1.3x | 1.3x | `RESET` (and the word resets) | case-sensitive, punctuation required | 55 |

All four share the combo tier starts `[5, 10, 20, 35, 50]`. `Settings` defaults to
index 2 (Medium); index 0 is Super Easy and index 3 is Hard.

`TypingDifficultyDef.MistakeRule` in full: `NONE` ignores mistakes, `STEP`
drops one tier on every mistake, `STEP_AFTER_N` drops a tier after
`mistakes_before_step` consecutive mistakes, and `RESET` clears the combo.
`mistake_resets_word` additionally sends the current word back to its first
letter and releases the lock.

## Word banks

A `WordBankDef` (`.tres` under `data/typing/words/`) has:

- `id` (a `StringName`) and `theme` (a display string).
- `words`: lowercase a-z tokens only. Each themed bank carries at least 140
  words, spread across at least 18 first letters and every difficulty band.
- `phrases`: full sentences written with normal capitals and punctuation. The
  engine normalises them for the lower difficulties.
- `ability_words`: lowercase command words. Only the `abilities` bank fills
  this; the six themed banks leave it empty.

Adding a word or a whole bank is data-only:

1. Add `data/typing/words/<id>.tres` with `script = word_bank_def.gd`, a unique
   lowercase `id`, a `theme`, and the lists. Give every word a unique spelling.
2. Keep words inside the difficulty bands so every profile has candidates:
   short 3-5, medium 4-9, long 5-12. Include enough 8+ letter words for Hard.
3. Write phrases of two to eight words, with capitals and punctuation, so the
   case-sensitive Hard profile has matching material.
4. Write all text specifically for this repo. Do not import third-party word
   lists or quoted prose.
5. Run `tools/run_tests.sh -gselect=test_word_banks.gd`.

`WordBankDef.pick()` samples uniformly from the requested length band while
excluding first letters already on screen; `pick_phrase()` samples by word
count. Both are deterministic given a `SeededRng`.

## Scoring

The engine (`TypingEngine`) is the truth:

- **Word chips** = `10 * length + 5 * max(0, length - 6)`. A six-letter word is
  worth 60, a ten-letter word is worth 120. The constants are
  `WORD_CHIP_BASE`, `WORD_CHIP_BONUS_PER_LETTER` and `WORD_CHIP_BONUS_AFTER`.
- **Phrase bonus** = `25 * word count`, paid once when the last word of the
  phrase completes.
- **Multiplier** = `1 + 0.5 * tier + 0.02 * combo` (`MULT_PER_TIER`,
  `MULT_PER_COMBO`).
- **Segment score** = `floor(chips * mult)` over the running chip total.
- **Accuracy** = accepted letters / (accepted letters + mistakes), and is 1.0
  before any input.

Tiers begin at combo 5, 10, 20, 35 and 50 (see the difficulty table).

## Combo reward table

From `data/typing/rewards/`. `SHIELD` adds shield hits, `ABILITY` unlocks or
triggers the named ability word, and `MULT_BOOST` adds percent to the mult.

| Tier | Combo | Banner | Rewards |
|---|---|---|---|
| 1 | 5 | WARM | Banner only. |
| 2 | 10 | HOT | 1 shield hit; ability `mend`. |
| 3 | 20 | BLAZING | Ability `purge`; ability `slow`. |
| 4 | 35 | INFERNO | Ability `lance`; 1 shield hit. |
| 5 | 50 | TRANSCENDENT | Ability `surge`; ability `echo`; +25% mult. |

`TypingRewards.on_tier_changed(old, new)` grants each tier in that range once per
segment. Dropping or holding a tier grants nothing, so re-climbing does not
re-award a tier already taken this segment. Every ability word must exist in the
`abilities` bank.

## Authoring a segment

A segment is a `TypingSegmentDef` listed in `StageDef.typing_segments`.

| Field | Meaning |
|---|---|
| `id` | Stable `StringName` for the segment. |
| `trigger` | `TIME`, `MID_BOSS_PHASE` or `BOSS_PHASE`. |
| `at_time` | Seconds after the owner starts; `TIME` only. |
| `phase_index` | Boss phase that opens the segment; boss triggers only. |
| `duration` | Segment length in seconds. |
| `approach` | Layout of incoming text: `LANES`, `LATTICE`, `VEINS`, `PANELS`, `HEX`. |
| `word_bank` | The `WordBankDef` to sample. |
| `roster` | Enemies that appear during a `TIME` segment. |
| `max_live_words` | Untyped words allowed on screen at once, 1-6. |
| `glyph_shot_rate` | Glyph shots per second while the segment runs. |
| `phase` | Optional `TypingPhaseDef` for boss segments. |

`validate()` returns a `PackedStringArray` of human-readable problems; empty
means valid. It checks:

- `duration > 0`;
- `word_bank` is set;
- `max_live_words` is in `MIN_LIVE_WORDS..MAX_LIVE_WORDS` (1-6);
- `TIME` needs `at_time >= 0` and a non-empty `roster`;
- `MID_BOSS_PHASE` and `BOSS_PHASE` need `phase_index >= 0` and a `phase` whose
  `mechanic` is not `NONE` (the roster may be empty).

A `TypingPhaseDef` carries `mechanic` (one of `PASSCODE`, `OVERRIDE_RING`,
`CIPHER`, `BROADSIDE`, `CLOT_BURST`, `HEARTBEAT`, `WIND_DOWN`, `REDACTION`,
`PISTON`, `CORE_CIPHER`), `phrases`, `damage_per_word` (fraction of boss max
hp), `phrase_time` (seconds per phrase), `fail_pattern` (the `PatternDef` fired
when the timer expires; null means no volley) and `words_per_phase`. Boss
segments should set a mechanic and at least one phrase.

## Testing

Run the whole suite with `tools/run_tests.sh`, or one file while iterating:

```text
tools/run_tests.sh -gselect=test_typing_engine.gd
tools/run_tests.sh -gselect=test_typing_input.gd
tools/run_tests.sh -gselect=test_word_banks.gd
tools/run_tests.sh -gselect=test_typing_rewards.gd
tools/run_tests.sh -gselect=test_typing_segments.gd
tools/run_tests.sh -gselect=test_typing_settings.gd
tools/run_tests.sh -gselect=test_typing_docs.gd
tools/run_tests.sh -gselect=test_typing_boss_runtime.gd
tools/run_tests.sh -gselect=test_typing_sim.gd
tools/run_tests.sh -gselect=test_typing_boss_sim.gd
```

- `test_typing_engine.gd` locks the scoring, combo, mistake and phrase rules.
- `test_word_banks.gd` is the content contract: lowercase a-z words, 140+ per
  themed bank, band coverage, and 30+ original phrases per bank.
- `test_typing_rewards.gd` checks the five tiers, banners and ability words.
- `test_typing_segments.gd` checks the segment/phase data model and `validate()`.
- `test_typing_input.gd` drives the input buffer and the seeded autopilot. The
  seeded tests protect determinism: the same `SeededRng` seed must produce the
  same typed text and wrong letters, a different seed must diverge, and a zero
  mistake rate must never make one. That is what keeps whole-run and autoplay
  typing reproducible.
- `test_typing_docs.gd` is this page's contract: it must exist, name every
  module and content folder, list the four difficulties, and contain no
  absolute paths or hosts.
