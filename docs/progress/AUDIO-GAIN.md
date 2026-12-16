# AUDIO-GAIN — music gain restoration

User report: music sometimes gets louder after typing sessions. Branch
`astra/music-gain` follows `f5d34a06` (Weapon Lab PR #578).

## Contract before implementation

The Music bus currently has three independent writers: Settings sets an absolute
slider level, MusicDirector restores a captured level after a death duck, and
AudioDirector adds the delta of its DuckPlanner offset to whatever level is
there. An absolute write during a planner duck can invalidate the latter's
bookkeeping, so releasing the duck adds gain above the configured base.

Done means music always resolves to the configured base plus currently active
attenuation, with no positive accumulated gain. Existing death/stinger timing,
cue selection, slider mute and typing SFX behavior stay compatible. Repeated
typing sessions, overlaps in either release order, setting changes while ducked
and director teardown must restore the current base, not a stale snapshot.

### Parent implementation lease

- New `src/audio/music_gain.gd` and UID: small shared gain compositor, no autoload.
  Own the base and named per-director attenuation; remove a source on teardown.
- `src/audio/audio_director.gd`, `src/audio/music_director.gd`: publish/release
  their own duck offsets instead of modifying or snapshotting the mixed bus.
- `src/core/settings.gd`: apply the Music slider through the same compositor;
  preserve other bus/mute behavior.
- `ARCHITECTURE.md`, `docs/MUSIC.md`, `BACKLOG.md`, this progress note.

### Astra regression worker lease

- New `tests/audio/test_music_gain_restoration.gd` and UID.
- `docs/progress/AUDIO-GAIN-TESTS.md`.

Use existing public director/settings/EventBus APIs. Reproduce at least one
gain-drift failure before the fix. Exercise repeated typing enter/end events,
death/stinger overlap, settings reapply and slider/mute changes during a duck,
and cleanup of one director while another still ducks. Use an isolated Settings
instance and profile; restore global state and do not edit existing tests.
This is test authorship, not independent code review.

## Required verification

Run `tools/run_tests.sh -gselect=test_music_gain_restoration.gd`, then complete
`tests/audio`, `tests/core`, `tests/typing` and the pause-menu settings tests.
Inspect script diagnostics and JUnit counts, not just process status. Platform
CI and independent review remain separate gates. Audio-listening evidence is
not claimed by a headless bus-gain regression.

## Progress

The parent implementation now uses `MusicGain` (a small RefCounted helper, not
an autoload) as the common bus writer. The configured base and director-owned
offsets are composed absolutely. Repeated death ducks replace their existing
contribution; ending a cue or freeing either director releases only its own
offset. Settings reapplication and slider changes update the base while keeping
all current attenuation. The Music mute flag remains owned by Settings.

Parent audio/core/typing and pause-menu/typing-settings checks passed:
**591/591 tests, 44,478 assertions across 109 scripts**, 57.484 s, Godot 4.8
headless using an isolated profile. No script/parse/compile/load, ignored-script
or failing-test diagnostics. The existing shutdown ObjectDB/resource warnings
remain. Log: `/tmp/opencode/music-gain-folders.log`.

The Astra regression worker reproduced the old-code failure in `a29931f1`
(integrated as `ecc2c07d`): 1/10 passed, nine expected failures. At a 50% volume
setting (-6.021 dB), reapplying settings during a stinger caused release to land
at +2.979 dB (9 dB too loud); two death-first overlaps accumulated +18 dB over
the base. Typing cues alone did not change gain. The real PauseMenu typing-speed
slider triggered the settings reapplication case. Full baseline measurements
are in `docs/progress/AUDIO-GAIN-TESTS.md`.

With the fix, the unchanged regression passes **10/10 tests, 128 assertions**
(4.784 s). The final complete audio folder passes **122/122, 5,521 assertions**
across 22 scripts (20.808 s); JUnit confirms zero failures/skips, including all
ten new regressions. No script diagnostics. Logs:
`/tmp/opencode/music-gain-regression.log`,
`/tmp/opencode/music-gain-audio-final.log`.

All named local contract checks pass. Platform CI and independent review remain
pending. These are measured bus-gain and lifecycle checks; no human listening
session is claimed. Existing tests were not modified.
