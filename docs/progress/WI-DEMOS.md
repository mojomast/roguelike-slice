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

## Post-seams results and rendered evidence (supersedes capture status above)

At `958cf9a1` including `56972f9c`, targeted GUT passed **6/6, 92 assertions,
17.47 s**, no skipped scripts or script diagnostics. The first movie attempt
needed updated class imports for IdentityLaunch; the test runner imported this
tree and resolved it. New headless `live.json` exactly matches both previous
SHA-256 runs. The separately rendered Risk report matches the last JSON row.

Local gitignored evidence root: `/home/mojo/projects/pew-wi-rail/build/wi-demo-captures/`.
Files and SHA-256:

```
six.mp4        e711274932ae4de23f8a4df8daa6a30c729892e4f418a4d6140cd4c93839f3a7
six-proof.png  f661495b3e285f65517d45aa3de9c8f5ba095eb5cb7081fa7ae10288fda5f72f
live.json      b5a8a07c5c3eb3a187b1607d8e6941f709011c176d61628a473fa82ee45f2a97
risk.mp4       3cec08404321100aa57d930c3c32024e63327bc6144d6e5d4b78fdf07a1b7b6f
```

Godot 4.8 Compatibility, Xvfb/Mesa llvmpipe. First all-six capture exceeded
the 1,100-second process limit during the final tunnel. The first five full
tapes were decodable. Re-recorded the entire sixth independently and joined
at the scenario boundary (first five lengths + 2 frames each). Movie Maker
used the project's 1600x900 override despite --resolution; scaled to exact
1280x720 with Lanczos. Raw AVIs removed after successful encode and checks.
Commands from worktree root (`$GODOT` = pinned binary):

```sh
export XDG_DATA_HOME=/tmp/opencode/wi-demo-user LP_NUM_THREADS=8
export TMPDIR="$PWD/build/wi-demo-captures"
xvfb-run -a -s '-screen 0 1280x720x24' "$GODOT" --path . --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 60 --write-movie "$TMPDIR/identity.avi" -s tools/weapon_identity_demonstrations.gd -- --film --skip-intro --metrics="$TMPDIR/render.json"
xvfb-run -a -s '-screen 0 1280x720x24' "$GODOT" --path . --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 60 --write-movie "$TMPDIR/risk.avi" -s tools/weapon_identity_demonstrations.gd -- --film --skip-intro --demo=risk --metrics="$TMPDIR/risk.json"
cd "$TMPDIR"
ffmpeg -i identity.avi -i risk.avi -filter_complex '[0:v]trim=end_frame=1158,setpts=PTS-STARTPTS[v0];[0:a]atrim=end_sample=926400,asetpts=PTS-STARTPTS[a0];[v0][a0][1:v][1:a]concat=n=2:v=1:a=1[vid][outa];[vid]scale=1280:720:flags=lanczos[outv]' -map '[outv]' -map '[outa]' -r 60 -c:v libx264 -threads 6 -preset fast -crf 16 -pix_fmt yuv420p -c:a aac -b:a 256k -movflags +faststart six.mp4
```

`ffprobe -count_frames`: H.264 **1,495 decoded frames, 60/1, 24.916667 s**;
AAC stereo 48 kHz **24.916 s**, 1,168 decoded frames. Decoded float samples
peak −0.13 dBFS, RMS −23.08 dBFS, zero full-scale clips. Raw Risk PCM hit
+32767 twice, isolated one-sample peaks; little headroom. Numerical QA only,
no human listening or playtesting. Logs `post-seams.log`, `record.log`,
`risk.log`, `six-encode.log` are in the evidence root.

Inspected the decoded 20-frame `six-proof.png` sheet. Representative zero-based
frames: 50 Mirror incoming curtains, 103 bright circular counter flash; 318
compression hit and 383 gravity field; 553 clustered Foundry impacts, 662
prism ring and 677 Choir fire; 771 Phase dash and 905–915 echo/impact; 1076
three Bloom explosions; 1252 side near miss/discharge, 1379–1390 rail incoming
and drone explosion, 1489 side return. The range, ship and targets are clearly
visible; the repeated sector/style banners overlap some early action. The side
discharge, compression and prism hits are much less distinctive than their
measured outcomes. `ArchetypeWeaponView.present` handles only Solar charge and
Mirror capture; `_draw` uses the same thin circles/lines for constructs.
`HorizontalArchetypeSpace.apply_region_damage` delegates geometry/damage to
operations without distinct split-ray or shockwave art. This is a presentation
gap for the runtime owner. No added labels, invented effects or altered inputs.
