# BB-campaign — campaign evolution wiring

## Play and verification

Normal campaign flight seconds, counting only the unpaused side director:
Neon Reef 72/73, Iron Lattice and Crimson Vein 24/25, Cel Shock and Hive
Forge 58/59 (typing/tunnel). The first number opens the 12-second insert
after its grace/dock; the tunnel waits for active typing or Overdrive to end.
Disabling typing leaves tunnel entry intact. Fly with the usual movement and
fire controls. The sight leads the hull, opposite lanes select different
passages, and a typed BRANCH selects the open route when staying centered.
The Neon Reef side fork also sets a center preference. New encounters use the
48-second Neon Reef timing scaffold with regional formations and scenery.

Godot 4.8 seed 7: each normal level start reached its legacy TIME segment,
then combat, completed the rail section and returned alive. Early trials
exposed a blind side-view bot; the rail bot now predicts crossing threats.
The final nine-directory run passed 1,337 tests, one existing stage chronology
pending, zero failures. Linux export smoke: Iron Lattice, seed 7, 8,000 ticks.
Compatibility capture confirmed opening attackers and the zoom transition.
See companion notes for component details; this supersedes earlier pending
local test notes. Shutdown resource warnings remain. CI and human feel review
are separate. No new balance defaults for side waves: EncounterDirector would
change pacing and safety limits, and extra route waves/rewards would stack on
the campaign schedule. Those remain out, along with unapproved loadout changes.

Own GameWorld, RunController, src/rearview, route presentation, campaign
content and ARCHITECTURE.md. Contract: `tests/rearview/test_campaign_tunnels.gd`
must exercise the actual campaign path, fixed-step entry and exit, all five
art selections, input, fork choice, score and damage carry, shutdown/retry,
and preservation of the side simulation. Validate with the rearview, core,
stage and integration suites and a Compatibility render. Keep the standalone
mode available. See BB-typing, BB-blood and BB-audio for companion contracts.

Transition contract: campaign tunnel + presenter, EventBus and HUD. Frame the
side ship, scale HUD elements into flight depth and restore them on exit or
abort. Reduced motion uses the short crossfade. Check test_campaign_tunnels,
test_rear_transition, UI suite and same-seed Compatibility recordings.

Regression: tests/core/test_no_static_node_refs.gd caught a deferred title
focus request running during track teardown. Guard title_screen.gd's request
against hidden/detached controls and recheck the core/UI suites.

Flight follow-up owns campaign_flight, rear_view_mode, rear_view_presenter,
reef scenery and campaign.json. Test reticle lead and hit ray, active enemy
fire, opening visibility, and flight time in test_campaign_tunnels. Verify a
rendered attack run and scenery from the live campaign before sharing.
