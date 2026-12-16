# Weapon Identity queue and file leases

Latest owner direction: resume remaining implementation with Astra subagents and
open a PR when finished; another agent owns merging earlier unmerged work.
WI-FINISH's isolated leases are in `finish_contract.md`. Completed handoffs are
available in progress files. All-Astra verification is not independent
different-model review; that evidence remains separate.

Current WI-FINISH wave: first lifecycle/modifier/rail/audio deliveries and their
producer wiring are integrated. Twelve identities are live at `58aa3a03` after
the combined operation gate. At `869df1c9`, four Astra leases cover final live
seams, P3/P4 acquisition/evolution, six demonstrations and campaign acceptance.
`docs/progress/WI-FINISH.md` is the current evidence index; older dispatch notes
below describe earlier phases. The prior delivery merged separately as #576.

Delivery: WI-CONSOLIDATE's regression fixes and program commits are pushed to
`gameplay/weapon-identity`. Full CI on `0bfdef8f` passed on Ubuntu and Windows:
2,643 tests / 144,755 assertions per platform, four existing pending; site checks
also passed. Exact evidence is in `docs/progress/WI-CONSOLIDATE.md`. Independent
review and the expansion contract's P1–P5 admission/evidence gates remain pending.

Owner routing amendment (2026-12-16): OpenCode Go workers use DeepSeek Flash
only. Never route Claude Sonnet through OpenCode Go. The existing Kimi workers
use Kimi's own provider, within the existing concurrency limit.

## Dispatched first wave

| Ticket | Route | Exclusive files | Done / checks |
|---|---|---|---|
| WI-RUNTIME-AUDIT | high-reasoning equivalent | `docs/integration/weapon_identity/runtime_audit.md`, `docs/progress/WI-RUNTIME-AUDIT.md` | Reconcile all 12 defs/behaviours, live callers, acquisition/slot/save/effect paths and mode adapters; exact implementation contracts for the two-proof campaign milestone. Read-only source audit, report source locations and named existing tests; no engine/code edits. |
| WI-MOD-AUDIT | high-reasoning equivalent | `docs/integration/weapon_identity/modifier_audit.md`, `docs/progress/WI-MOD-AUDIT.md` | Reconcile FamilyComposer/Weave/Fusion/charge/swap damage and compatibility; proposed single shared composition boundary and budget/attribution checks. Read-only source audit; no code/engine edits. |
| WI-AUDIO-AUDIT | implementation/research equivalent | `docs/integration/weapon_identity/audio_audit.md`, `docs/progress/WI-AUDIO-AUDIT.md` | Inventory exact recipes/assets/runtime paths and listening evidence; plan 12-family bounded layered events, loops and reproducible auditions. Read-only source/audio analysis; existing Python audio tests allowed, no asset/code changes. |
| WI-BASELINE | high-reasoning equivalent | `tools/weapon_identity_baseline{,_metrics}.gd` and UIDs; new `tests/sim/test_weapon_identity_baseline.gd` and UID; `docs/integration/weapon_identity/baseline*`; `docs/progress/WI-BASELINE.md` | Capture unchanged production RunController path incl typing/tunnels, preserve defaults, report boss outcomes separately, metrics gaps, fixed known-seed repeatability. Existing campaign tools may inform but cannot silently bypass transitions. New metric tests verify outcome classification/determinism; targeted sim checks. No production gameplay, existing tests or balance edits. |

## Implementation dispatch: WI-AUDIO-PROD · DeepSeek Flash

Audio audit is complete; its report §7 Lease A is now the exact implementation
contract, including the named edits to existing Python tests. Own
`tools/sfx/{weapon_recipes.json,weapon_composer.py,render_weapon_audio.py,
test_weapon_composer.py,test_render_weapon_audio.py,test_weapon_audio_coverage.py}`,
`assets/audio/weapons/` generated WAV/manifest/README files and
`docs/progress/WI-AUDIO-PROD.md`. Parent generates import metadata. No changes to
gameplay, runtime audio, audition_export or its tests.

Done: twelve distinguishable authored sound families, named modifier/element
mapping, charge/reflection/evolution/synergy/Overdrive coverage, bounded
variations and repeatable loudness/headroom/seam validation. Keep stable
existing asset names for current production hooks. Named checks are the three
Python suites and six coverage regressions in audio_audit §7 Lease A. Listening
remains explicitly pending; numerical metrics cannot assert perceived quality.

Production bank independently reviewed; parent rerun passed 14 Python checks
and generated 374 import sidecars. **WI-AUDIO-AUDITION** is dispatched to
DeepSeek Flash under `docs/progress/WI-AUDIO-AUDITION.md`, exclusively owning
the Python exporter/test subset removed from the future runtime-audio lease.
Its current all-event summation and v0..v3 selection must be corrected before
the reference reels can be accepted. Runtime audio remains a separate gate.

WI-AUDIO-AUDITION handed off corrected Python mixes; parent verification is
running. **WI-AUDIO-RUNTIME** is dispatched for the pinned first-proof semantic
hooks under `docs/progress/WI-AUDIO-RUNTIME.md`, with its own audio-only lease.

The release-blocking Cel Shock typing report is handled in the release worktree
under REL-CEL-TYPING. Its source fix must be carried into this program before
integration acceptance; the frozen pre-fix baseline remains labeled as such.

Parent owns PROGRAM.md, QUEUE.md, SCORECARD.md and subsequent BACKLOG/shared
architecture integration. The baseline worker exclusively uses the imported
`/home/mojo/.cache/bb-camera` engine cache; snapshot source must be checked
against the program base before execution. All other workers avoid engine
imports. Report files hand off evidence; do not rely on chat history.

## Next dependency-gated implementation packages

### Player-requested access packages · dispatched · DeepSeek Flash

- **WI-FREEPLAY**: exact new-file lease, acceptance and named checks in
  `freeplay_contract.md`; build the live Weapon Lab components and UI using the
  production combat systems. Parent owns title/controller/persistence wiring.
- **WI-ACQUIRE**: exact catalog/policy/panel lease in `acquisition_contract.md`;
  regular visible weapon acquisition, opening choice and immediate-equip
  integration contract. Do not edit WI-RUNTIME's shared files concurrently.
- **WI-ACCESS**: parent-coordinated live integration after runtime handoff,
  entry/save isolation and actual campaign proof. Completed directly by Astra
  after WI-RUNTIME released core. It was never dispatched to a Kimi worker.
  Exact lease and evidence: `docs/progress/WI-ACCESS.md`.

`access_integration_notes.md` records inspected lifecycle/input/persistence
constraints for that owner. The core file remains exclusively WI-RUNTIME's.

**WI-ACCESS-UI** is dispatched to DeepSeek Flash under its exact contract in
`docs/progress/WI-ACCESS-UI.md`. It owns the title/pause menu additions and three
lab EventBus declarations, not controller consumers or MetaShell.

UI handoff escalation: source/unit focus checks passed after a fixture retry,
but rendered actual gamepad acceptance failed. Kimi now owns the same bounded
title/pause/menu-test lease; see the progress note's parent verification section.

### WI-COMPOSE · dispatched · Kimi 3.1 Pro (Kimi provider)

Own the exact source/new-test lease in modifier_audit.md §399–425, excluding
modifier-family data until the runtime event contract is pinned. Also own
`docs/progress/WI-COMPOSE.md` and
`docs/integration/weapon_identity/composition_contract.md`. Existing tests stay
read-only; report any obsolete assertion for an explicit contract decision.

Implement one FamilyComposer-backed live WeaveVolley resolution path, immutable
in-flight stack ownership, cached presentation and identical side/rail use.
Preserve raw saved inventories, authored per-layer effects, Fusion separation,
pool/depth/damage budgets and the single 1.65 swap-bonus handoff. The selected
delivery/movement must be visible in the existing summary; never silently let
alphabetical sorting choose a player's active mechanic. Publish the optional
resolved-plan API and parent hooks before touching shared consumers. WI-RUNTIME
owns WeaponBuild/Rack/System; do not edit those files or invent another clock.

Named checks: modifier_audit's first two differential/ownership tests in
`tests/weapons/modifiers/test_live_family_composition.gd` and
`tests/rearview/test_family_composition.gd`, plus the existing modifier/weave,
Fusion, rack and rail regression suites. Cross-archetype trigger tests wait on
actual accepted-fact inputs; no fake integration claims from injected VFX.

### WI-RUNTIME · dispatched · Kimi 3.1 Pro (Kimi provider)

Exact lease and named tests: runtime_audit.md §9 WI-RUNTIME. Add its progress
note `docs/progress/WI-RUNTIME.md` and the shared direct API handoff
`docs/integration/weapon_identity/runtime_contract.md`. Parent retains
ARCHITECTURE/BACKLOG/SCORECARD and merges the release fix. Runtime owner must
preserve `_begin_sector` clearing the typing modal, mirrored from reviewed fix
`b2fe7656` / PR #575. This does not retune combat; baseline measurement stays on
its frozen pre-fix revision.

Done for this package: Mirror and Solar are acquired from real drafts into
independent builds and executed by one shared bounded executor in horizontal
play, with actual charge/reflection inputs and attributed damage. Supply the
stable adapter contract promptly for the rail owner, then complete actual
integration and named tests. Hold campaign acceptance until the same executor
also runs through the rail adapter and audible profile integration. Do not
mark the full twelve-archetype program complete from this proof pair.

This owner may request a small added file lease when source inspection proves
the audit's proposed path wrong; all other workers keep the listed shared
runtime files read-only. No new EventBus signal is approved by this package.

- WI-RUNTIME: one owner for WeaponBuild/Rack/System, RunController/GameWorld,
  shared facts and save lifecycle, plus one behaviour executor contract.
- WI-COMPOSE: integrate FamilyComposer once for horizontal and rail consumers;
  exact edits coordinated with runtime owner rather than concurrent shared edits.
- WI-AUDIO: profiles/voices/loop lifecycle and semantic events; sound-production
  recipes can run independently after the audio event/profile contract is pinned.
- WI-RAIL: existing space adapter implementation, snapshot/lifecycle tests and
  purposeful perspective equivalents, sharing mechanics with WI-RUNTIME.

WI-RAIL is now dispatched to Kimi under `docs/progress/WI-RAIL.md` against the
pinned runtime_contract.md. WI-COMPOSE is in source-review remediation per
`docs/progress/WI-COMPOSE-REVIEW.md`, including its narrow rail FX counts lease.
- WI-CONTENT: admit eight pending definitions, acquisition/evolutions and early
  seeded opportunities after catalog/save contracts settle.
- WI-ENCOUNTERS: measured director/enemy/boss work after the unchanged baseline.

These are queued packages, not claims of dispatch or completed wiring. Each
gets an exact lease and named tests before implementation begins.

Combined first affected pass and correction ownership:
`docs/progress/WI-COMBINED-CHECK.md`. WI-ACCESS exclusively owns the named
core/equipment files now; runtime retains executor/test corrections, rail retains
adapter/test corrections, composition retains its new differential test, and
freeplay retains its session/config/tests until those regressions pass.

Earlier WI-ACCESS status: Astra completed the bounded corrections and live
access integration. The affected run passed 1,437 tests / 88,782 assertions;
actual keyboard/pad lab entry subsequently passed 5 tests / 79 assertions.
Rendered opening/editor/range evidence is recorded in WI-ACCESS. Astra now owns
the P1 effect-authority lease in `docs/progress/WI-EFFECT-AUTHORITY.md`. The
superseding WI-FINISH leases above now cover P2–P5 and modifier/audio completion;
new implementation remains independent-review pending.
