# WIRE-RUN-ARCADE: continues, extends, bonus stage, side objectives

## Done

`RunArcade` (`src/run/run_arcade.gd`) is the glue `RunController` calls for one
run. The four rule modules stay pure.

- **Continues.** A life-loss (lives at 0, and the finish was not a boss escape)
  opens `ContinueRules` for a human. Enter accepts: 3 lives, the score resets
  to the continue digit, and the sector replays. Esc or the 10s countdown ends
  the run. At most 3 continues. Any accept marks the run unranked: the profile
  best is not raised (the play and a win still count) and `MetaShell` does not
  submit the score to the leaderboard. The results screen says so.
  `--autoplay` still ends on death in the same call, so headless sims do not
  stall on the countdown.
- **D-1.** A boss escape never opens a continue. A final-sector escape is still
  a loss, does not enter endless, and does not mark the campaign cleared. An
  earlier escape still clears the sector. The final boss has to be killed to win.
- **Extends.** `score_changed` asks `ExtendRules` and adds the lives it returns,
  capped by the module. The HUD banners `EXTEND`.
- **Bonus stage.** After a sector that actually simulated and that
  `BonusStageRules.eligible` accepts (no hits, or enough medals), a human gets
  one 15s medal rush before the draft. Eight medals spawn, the ship is
  invulnerable for the rush, Enter cashes out, and the payout is added to the
  score. Autoplay and a clear that never ticked stay on the old draft path.
  The rush is once per run.
- **Side objectives.** Each sector draws two objectives from a fixed pool with
  the run seed. Kills, medals, hits and the boss feed them. Claimed rewards are
  added to the score once and listed on the results screen as
  `Side objectives`.

## Tests

`tests/run/test_run_arcade_wiring.gd` covers the continue accept, decline and
expiry, the autoplay death, the final-boss escape with no lives left, an
earlier escape, the extend ladder, the bonus payout and its once-per-run cap,
skipped bonuses, objective rewards on the results screen, and the unranked board.

`tests/run/` (111), the end-screen, meta-shell, profile, module-doc and screen
tests also passed. The full suite (`tools/run_tests.sh`) finished with exit 0:
474 scripts, 1954 passing, 4 pending (the existing Neon Storm GPU skips and the
stage-3 chronological skip), 95855 asserts.

Rebased onto main after the loadout, grade, achievement, and boss-trail landings.
`tests/run` (119) and `tests/ui` (180) passed again on that base. Rebased once more
after the combat kit, per-level HUD layouts, and README landed. `tests/run` (119)
and the modules-doc guard passed on that base. A later merge of main brought in
the balance-report detail. Loadout drafts, the best-run ghost, and the combat
kit stay in place beside the arcade loop. After that merge, the arcade wiring
tests (11), `test_meta_group_wire` (3), `test_combat_kit_wire` (10), and
`tests/run` (119) passed.

## Left

Nothing for this wiring. The bot does not spend continues.
