# VFX-WEAVE — contract

Own `src/vfx/weave/*.gd`, the VFX bus hookup in `src/vfx/vfx_bus.gd`,
`assets/vfx/shaders/weave*.gdshader`, `data/vfx/weave/*`, the VFX gallery
`tools/vfx_weave*`, `tests/vfx/test_weave_fx.gd`, their UIDs and this note.
No changes to loadouts, weapons, simulation, skins, enemy bullets or save formats.

Done when live player fire uses composable shot geometry, motion cues,
element materials and impact signatures, including all named builds and
reactions. Keep the drawing below enemy bullets; support reduced motion,
flash reduction, colour/contrast aids, gore and adjustable FX intensity.
Use bounded pooled bursts, a fixed batch and load shedding. Capture the
gallery and report measured performance separately from the web 60 Hz goal.

Checks: `test_weave_fx.gd` (catalogue coverage and distinct render output,
live events, accessibility, random stack budget stress), `tests/vfx/`,
`test_weave.gd`, Compatibility capture and Web release smoke.

Progress: scoped from WEAVE-1 at eb421f0. Implementation and checks pending.
