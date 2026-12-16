# AUDIO-GAIN — regression evidence before the fix

Test-only work on `ab626d9b`: `tests/audio/test_music_gain_restoration.gd`
and its generated UID. Reproduce with the added tests on the old production
code, then run the same commands with the fix:

```sh
export GODOT=/tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64
export XDG_DATA_HOME=/tmp/opencode/music-gain-tests-user
tools/run_tests.sh -gselect=test_music_gain_restoration.gd
tools/run_tests.sh -gdir=res://tests/audio
```

Godot 4.8 stable `6b1d9928d`, GUT 9.7.1. Targeted run exited 1: **1 passed,
9 failed** (102/128 assertions passed). Audio folder: **113 passed, 9 failed**
across 22 scripts. `test_results/junit.xml` confirmed the same nine failing
tests, all in the new file, with 26 failed assertions. No script errors.
At shutdown Godot reported two leaked ObjectDB instances and one retained
resource. A verbose run identified `src/bullets/projectile_class_style.gd`;
the existing `test_audio_director_ducking.gd` alone also reported that resource
and both instances while passing 3/3.

## Measurements

The fixture drives both directors from `audio.tscn` at 60 Hz, reads the Music
bus directly and checks `linear_to_db(music_volume)` plus active offsets
(-9 dB stinger, -12 dB death, tolerance 0.001 dB). Each test starts at 50%.
It frees the scene before restoring the Settings instance and the original
bus levels, mute flags and bus presence.

| Checkpoint | Old actual dB | Expected after fix dB |
| --- | ---: | ---: |
| Three typing start/cue/end cycles alone | -6.021 | -6.021 |
| PauseMenu typing speed change during `boss_phase` | -6.021 | -15.021 |
| End typing and let stinger release | +2.979 | -6.021 |
| Death expires first, stinger still active | -6.021 | -15.021 |
| Both released after first / second death-first overlap | +2.979 / +11.979 | -6.021 / -6.021 |
| Stinger expires first, then death releases | -15.021 | -6.021 |
| Lower to 25% and reapply during overlap | -12.041 | -33.041 |
| Raise to 75% during overlap / after release | -2.499 / +2.979 | -23.499 / -2.499 |
| Unmute to 25% while stinger remains | -12.041 | -21.041 |
| Refresh death twice during stinger | -18.021 | -27.021 |
| Free MusicDirector / AudioDirector separately during overlap | -27.021 / -27.021 | -15.021 / -18.021 |
| Free whole audio scene during overlap | -27.021 | -6.021 |

Typing events alone admitted all five cue types without drift. With a stinger
active, moving the real PauseMenu typing speed slider from 1.0 to 1.25 reapplied
audio despite unchanged music volume. The old absolute write removed the duck;
its later release added 9 dB. Separately, emitting `player_died` 0.8 s before
`boss_phase` let the death snapshot overwrite another active duck, adding 9 dB
per cycle. Reversing release order restored a stale attenuation. Mute stayed
set through both releases; unmuting mid-cue exposed missing attenuation.

These are EventBus lifecycle and bus-gain checks, not a gameplay run or
listening test. Post-fix verification remains with the parent: expect 10/10
here and no audio-suite failures, then the other AUDIO-GAIN contract checks.
