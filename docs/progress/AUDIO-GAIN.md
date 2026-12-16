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

Investigation found competing gain writers; reproduction and fix pending.
