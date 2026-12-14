# LIVE-TYPING — reactive typing combat

Contract: `src/typing/{typing_director,typing_carrier}.gd`,
`src/typing/view/{typing_view,typing_flight}.gd`,
`src/ui/typing/{typing_word_tags,typing_ticker}.gd`, `src/ui/{hud,run_arcade_panel,run_meta_panel}.gd`,
`tests/typing/test_typing_flight.gd` and this note (new scripts include UIDs).
Keep the logical dock, fixed-step threat/deflect rules and deterministic approach
paths; show the actual targets inside the iris and follow them with the ship.
Show lock, next key, hit, miss, combo, threat window and boss sequence cues in
the live scene. Restore normal flight on exit and respect reduced motion.

Verify `test_typing_flight.gd` (framing, input feedback, accessibility and
cleanup), `test_typing_ui.gd`, `test_typing_view.gd`, `test_typing_integration.gd`,
`test_typing_sim.gd`, Type Pew, boss and modal tests. Compare gameplay frames.

Live capture exposed collocated Type Pew squads and overlapping HUDs. Fan
coincident wave starts onto free approach spokes without changing radial
distance or consuming RNG. Test that a full squad spreads and that the
incompatible combat widgets return when the segment ends.
