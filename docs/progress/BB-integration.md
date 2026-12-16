# Bullet Ballet — shared integration contract

One gameplay branch. Scope: GameWorld, CombatKit, EventBus, combat helpers,
architecture notes, integrated captures and new tests. Five parallel work
packages own clarity, player controls, patterns, feedback and practice.
`tests/combat/test_pew_overdrive.gd` and `tests/integration/test_ballet_world.gd`
check fixed-step duration, bounded conversions, score, activation, expiry,
source-specific interactions and death. The full set of group tests and
the site catalog must pass together. See sibling BB notes for handoffs.

## Integration

Focus and Overdrive share replay-safe inputs. A full capacitor spends 240
simulation ticks converting up to six eligible forward contacts per tick
(64 total). The active weapon essence selects the closing volley. Fatal
contact resets the meter. The HUD receives the original projectile velocity
and explicit elite defeat events, including runtime promotions.

First combined run exposed a missing controller guard in isolated boss tests,
hidden practice layout children, and a missing graze banner. Fixed all three
without changing existing tests. Ten affected GUT directories: 1,061 passed,
one pending stage chronology check, zero failures. Site: 8/8. Compatibility
autoplay smoke run completed with shutdown resource warnings. Full run after
the launch and rear sequence rebase pending, as is hands-on balance testing.
