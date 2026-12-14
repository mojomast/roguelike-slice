# LIVE-TYPING — reactive typing combat

Contract: `src/typing/{typing_director,typing_carrier}.gd`,
`src/typing/view/{typing_view,typing_flight}.gd`,
`src/ui/typing/{typing_word_tags,typing_ticker}.gd`, `src/ui/hud.gd` if needed,
`tests/typing/test_typing_flight.gd` and this note (new scripts include UIDs).
Keep the logical dock, fixed-step threat/deflect rules and deterministic approach
paths; show the actual targets inside the iris and follow them with the ship.
Show lock, next key, hit, miss, combo, threat window and boss sequence cues in
the live scene. Restore normal flight on exit and respect reduced motion.

Verify `test_typing_flight.gd` (framing, input feedback, accessibility and
cleanup), `test_typing_ui.gd`, `test_typing_view.gd`, `test_typing_integration.gd`,
`test_typing_sim.gd`, Type Pew, boss and modal tests. Compare gameplay frames.
