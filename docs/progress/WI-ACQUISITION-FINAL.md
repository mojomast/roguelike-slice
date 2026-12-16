# WI-ACQUISITION-FINAL — P3/P4 author handoff

Lease: `finish_contract.md` 869df1c9. Astra author; review pending.

## Policy intent recorded before changes

- Validate the immutable catalog once. Cache no run/slot eligibility across
  draft calls. Stop loading the entire directory per modifier/requirement.
- Empty builds can receive ordinary, identity and modifier cards; equipped
  builds may receive real matching evolution cards subject to selected families.
  Keep Mirror/Solar's first offers, a rotating showcase and classic exclusion.
  Avoid overwriting a showcase by reserving the other slot first. Keep the
  featured rare rotation limited to unconditional cards; separately prove all
  24 conditional rare evolutions with real production builds and seeded drafts.
- Revalidate both slots, including after UI reshaping and on restore; stop
  generic catalog and lab paths bypassing prerequisites. Let the player see
  which families are required. Prefer a compatible transformation opportunity
  when it is the missing requirement. Preserve the live draft RNG stream and
  the existing classic roller. No new resource ids, synthetic pickups or saves.

## Implementation and evidence boundaries

- ArchetypeAdmission validates the admitted definition and operation maps once.
  Upgrade eligibility, family reconstruction and previews reuse those definitions.
  RunVariety now reserves the seeded identity before the rotating showcase and
  checks both slots for conditional cards. The additional transformation choice
  uses a private seed stream. Session balancing cannot replace these choices with
  a context-free evolution or introduce identity content to a classic hand.
  Classic reroll/banish replacements honor the same exclusion. Autoplay targets
  the parked slot if its chosen card cannot install on the active one.
- The lab resolves the provider against real registry evolution ids, rejects
  conflicting/duplicate decisions, and uses dedicated gated fields in the editor.
  Its general upgrade list excludes identity/evolution cards; transformation
  cards check the same compatibility policy as the rack. The registry-backed
  config still supports valid existing card-based configs.
- P3/P4 checks cover every production definition, both draft destinations via
  real DraftPicker swap input and RunController choice callbacks; single/set
  runtime configuration; JSON save and swap; invalid/synthetic ownership and
  selected vs raw eligibility; real editor controls. The seed-6 controller
  fixture uses the opening recipe, Mirror draft, compatible transformation,
  real evolution, shortened live tunnel and returned evolved counter. It advances
  draft sector indices explicitly and supplies accepted reflection rows. The
  separate uninterrupted P5 campaign is not claimed by this fixture.

## Local verification and failures

Godot 4.8 stable `/tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64`,
`XDG_DATA_HOME=/tmp/opencode/wi-lifecycle-user`, `bash tools/run_tests.sh`.

- `-gselect=test_run_variety.gd`: 5/5, 698 assertions, 3.48 s. Fifty seeds
  covered all 128 unconditional cards, all 9 mods, 12 variants, 10 pickups,
  14 combos and 50 ladders. Separate matched-slot matrix covered all 24 real
  evolution offers; empty builds offered none. `wi-acquisition-variety1.log`.
- An early picker test updated only the destination hint, leaving its visual
  preview unchanged. It now drives the actual `weapon_swap` input. The campaign
  fixture initially inverted Mirror's two authored capture caps; corrected
  against the definitions and added a returned-space volley assertion. The
  targeted `-gselect=evolution` run then passed 13/13 (1,009 assertions);
  the final folder check includes the original policy tests plus added checks.
- First folder check passed 1,077/1,077 across 248 scripts, 50,102 assertions
  in 159.378 s (`wi-acquisition-all1.log`). A separate pass covers the final
  controller/reroll safeguards and expanded policy tests.
- **Final `60d1bb3b`: 1,079/1,079, 50,293 assertions, 248 scripts, 195.963 s**
  (`/tmp/opencode/wi-acquisition-all2.log`). Folders: weapons, integration,
  freeplay, run, ui, upgrades, core. JUnit confirms zero failures and all seven
  acquisition files collected, including all seven evolution policy tests.
  No script/parse/compile/load errors or ignored scripts. Four unfreed-child
  warnings in existing UI tests (run options, screens, stage select, title
  sequence), two deprecated wait_frames calls in shop card layout and the
  existing two ObjectDB / one resource shutdown diagnostic remain. `git diff
  --check` passed. Parent integration, platform CI, independent review and
  uninterrupted P5 acceptance remain separate.
