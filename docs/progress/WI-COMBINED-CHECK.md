# Combined engine check — first affected pass

Parent snapshot after initial runtime save corrections and rail/audio/freeplay
handoffs; before the later rail-coordinate and build-replacement amendments.
Import had zero script/parse diagnostics. Wrapper checked 303 scripts:
**1,449 / 1,463 tests passed**, 88,726 / 88,749 assertions.
Log: `/tmp/opencode/wi-combined-affected-first.log`.

Failures assigned to their owners, existing tests remain unmodified:

- Runtime: classic modifier JSON compares int to float; main tunnel exit
  fixture does not reach return within its current stepping. Existing
  `test_run_loop_wiring` shop purchase, `test_run_variety` 50-seed card coverage
  and two `test_player_bullet_tint` cases also failed. Diagnose source regression
  or fixture pollution; no permission to relax existing assertions.
- Rail: six first-proof fixture cases have no bound world.weapon_rack, leading
  to nil access cascades. Configure a real RunState/rack like production before
  installing identities; do not mask the errors or initialize fake runtime state.
- Compose: selected-copy differential records side damage 10.8356667 vs expected
  2.8. Isolate intended actual contact/trigger attribution and inspect secondary
  effects before changing assertions; preserve selected one-copy scaling proof.
- Freeplay: A/B Fusion/Weave test loses freeze and retains two homing copies on
  B. This is a live bank/cache regression until diagnosed, not a cosmetic label.

Audio passed 103 tests / 4,204 assertions in its earlier isolated folder pass;
that earlier run still logged the known pre-fix BulletField startup parse error.
The combined run contains no parse/load failure, but rail fixtures have runtime
nil-access errors. All collected failures stay visible in the scorecard.

WI-RUNTIME released core for WI-ACCESS. Subsequent runtime corrections own only
executor/build-replacement APIs/tests and `src/run/run_variety.gd` if needed to
preserve its existing coverage; core/equipment files transfer to WI-ACCESS.
Any newly required shared source change must be coordinated through this note.

## Astra correction lease

The user reassigned remaining work to Astra. This correction pass owns
`src/weapons/layers/weave_presenter.gd`, `src/freeplay/weapon_lab_session.gd`,
`src/run/run_variety.gd`, `src/rearview/rail_weapons.gd`, and the new WI tests
`tests/rearview/{test_archetype_rail,test_family_composition}.gd`,
`tests/integration/test_weapon_identity_campaign.gd`, and
`tests/weapons/archetypes/test_archetype_executor.gd`. Existing regression
assertions remain read-only. Done means the reported failures pass causally,
with isolated and combined runs; source implementation is not independent review.

The latest rail run exposed a runtime factory defect: Solar was constructed
without its authored definition, so valid evolution selections were rejected.
This pass also owns `src/weapons/archetypes/archetype_executor.gd` for that fix
and `src/rearview/rail_archetype_space.gd` for native beam-origin continuity.

## Reconciled

All fourteen original combined failures and later first-proof integration failures
are resolved in `/tmp/opencode/wi-access-affected-second.log`: 1,437 passing tests,
88,782 assertions. Fixture state (`side_damage`), real rack binding, the public
contact API, JSON numeric value checking and full tunnel transition time were
corrected. Catalog rotation keeps its slot; immediate lab refresh handles
hit-stop; immutable plans are replaced on invalidation. Solar factories receive
authored definitions and its native beam keeps hull height. The original shop,
variety, bullet tint and Cel assertions remain present; documented fixture
migrations account for the new acquisition modal and skin isolation.
