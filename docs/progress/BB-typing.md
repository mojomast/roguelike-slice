# Bullet Ballet — campaign typing contract

Own `src/typing`, combat resources under `data/typing`, stage typing fields,
and `tests/typing/test_campaign_typing_combat.gd`. Check all five campaign
schedules, themed banks, real completion effects and gate behavior alongside
`test_typing_combat_wiring.gd` and the existing typing suite. Preserve each
legacy TIME and boss segment, Type Pew, the modal and start grace.

Flying seconds: 72 / 24 / 24 / 58 / 58. BRANCH sets GameWorld metadata
`typing_branch` true. Tunnel owner consumes it and resets at sector start.

## Implementation and handoff

Campaign stages reference the themed `*_combat.tres` insert through
`metadata/typing_combat_segment`. The director merges it into the sorted TIME
queue after loading authored segments, outside Type Pew. This preserves the
legacy bank, roster and timing contracts and reuses normal modal input,
disabled-segment consumption, stage grace, docking and teardown.

| Stage | Legacy TIME (s) | Combat (s) | Bank |
| --- | --- | --- | --- |
| 1 | 60 | 72 | Neon Reef |
| 2 | 14 | 24 | Iron Lattice |
| 3 | 14 | 24 | Crimson Vein |
| 4 | 35, 120 | 58 | Cel Shock |
| 5 | 35, 125 | 58 | Hive Forge |

Seconds count only while the typing director is idle. Each insert adds
1.5 s grace, 0.6 s docking and 12 s of typing, with four live words max.
Play campaign (e.g. `--level=level_2`); Pause → Settings → “Typing segments
(type instead of flying)” defaults on. Complete the first carrier, a seeded
BRANCH word filtered by difficulty. One typo is forgiven; additional mistakes
trigger RECOVERY. Read `world.get_meta(&"typing_branch", false)` when choosing
the next tunnel passage, then clear the flag on consumption and sector reset.

REFLECT returns nearest inbound glyphs; CHARGE and WEAKPOINT grant bounded
overflow points; PRIORITY delays the next spawn; CHAIN resets linked carrier
fire timers and scores per link; RECOVERY slows approaches and narrows the
next word. `combat_outcome` fires after application. No extra world tick hook.

Static checks passed for resource paths, seven sets per bank, route availability
in all four length bands and `git diff --check`. Parent owns import, test UID,
GUT and integrated balance verification; no runtime test results yet.
