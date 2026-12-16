# WI-DEMOS — live demonstration handoff

Author Astra, branch `astra/wi-demos`, lease in `finish_contract.md` at
`869df1c9`. Independent review and platform CI pending.

## Reproduction

Run from the project root after import, using Godot 4.8 stable:

```sh
godot --headless --path . --fixed-fps 60 -s tools/weapon_identity_demonstrations.gd -- --film --skip-intro --metrics=user://demos.json
godot --path . --fixed-fps 60 --write-movie captures/ghost.avi -s tools/weapon_identity_demonstrations.gd -- --film --skip-intro --demo=ghost
```

Create `captures/` before Movie Maker. Omit `--demo` to play all six. JSON
lists exact installed cards, selected families, input changes by 1-based tick,
accepted budget effects, measured HP loss and rail outcome. `submitted` is
requested effect damage, not necessarily actual HP loss. All tapes use the real
Weapon Lab seed **4040404**, `RunController.start_weapon_lab`, both validated
`apply_build` slots, the normal lab intent filter and `GameWorld.step`. Evolved
slots use the Mark layer, registered Movement to Energy transformation and
registered evolution cards. No behavior injection or preloaded charge meters.
The lab has no route choice or boss. Risk schedules an abbreviated real tunnel
through CampaignTunnel; the separate campaign acceptance owns progression.

## Recorded results

- `mirror`: earn 100 energy by grazing, hold charge at 67, parry at 96,
  Overdrive + fire at 100. One perfect charged counter (13.5) actually took
  20.25 HP at 154. First trial at 98 lost the activation input to hit-stop;
  the tape now waits for the first resumed frame.
- `singularity`: Critical Mass, Arc + Shock, advance and charge; fire Arc at
  75 (one shock query), release stage 3 at 103 (75 energy, 80.25 HP), swap at
  123, cast Graviton at 140, collapse at 212 for 3 more HP on the same target.
- `engineer`: Bulwark regular fire and advance build constructs. Seven guard
  intercepts and two strikes; swap to Spectrum, deploy with charge, retreat,
  fire at 201. Two solar rays remove 0.45 HP each from distinct flank targets.
- `ghost`: Dash Edge movement and dash at 39; two crossing-plane hits for 12
  each. Swap to Last Tuesday, release charge at 164 and fire at 175. Two
  generation-one echoes, one accepted echo kill and a 4.5 HP hit.
- `infection`: lab group and a 0.5 HP injury through Health to leave room for
  Nectar. Ordinary hits mark and kill the center target at 105. Two blooms
  kill both neighboring targets at 106. Nectar restores HP from 0.5 to 1.
- `risk`: Thunderclap grazes three actual incoming rounds. At 88 lightning
  and shockwave take 24 and 8 HP. Enter Neon Reef at 120; three native shots
  pass the hull, discharge again at 223, kill one drone for 3 effective HP,
  and return through the production exit.

## Verification

`XDG_DATA_HOME=/tmp/opencode/wi-demo-user` with the pinned binary:

- `tools/run_tests.sh -gselect=test_six_identity_demonstrations.gd`: **6/6,
  92 assertions**, 10.629 s (`/tmp/opencode/wi-demo-focused.log`).
- `tools/run_tests.sh -gdir=res://tests/integration`: **106/106, 976 assertions,
  19 scripts**, 45.33 s (`/tmp/opencode/wi-demo-integration.log`). No skipped
  scripts, parse, compile or script errors. Existing shutdown diagnostics: two
  ObjectDB instances and one resource still in use.
- Standalone headless entry twice: `/tmp/opencode/wi-demos-{1,2}.json`, both
  SHA-256 `b5a8a07c5c3eb3a187b1607d8e6941f709011c176d61628a473fa82ee45f2a97`.

Re-run after the parent's final modifier integration. No runtime blocker found.
Rendered capture, listening and human playtesting have not been verified here.
