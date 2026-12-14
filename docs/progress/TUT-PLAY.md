# TUT-PLAY: in-game tutorials

## Done

- Training run on region 1 (`TutorialRange` holds `GameWorld.step_hook`). Each step shows a prompt, a practice drone or a slow shot, and advances only when the player does the real action: move, shoot, dash, parry, charge volley, buy the first weapon-mod slot, buy shield, type PEW, then Q and E for stage select.
- Skip ends the lesson and starts region 1. TRAINING on the title replays it. Finish, skip, or NOT NOW sets `Profile.tutorial_seen`.
- First-time hints for the first nearby enemy shot, the first shield slot, and the first weapon-mod slot. Glyphs follow the keyboard or the pad.
- HOW TO PLAY on the title and the pause menu. Copy is built from `InputSetup` and the power-bar data.

## Tests

- `tests/tutorial/test_tutorial_flow.gd`
- `tests/tutorial/test_tutorial_save.gd`

## Left

- Nothing in this change. Weapon-mod sentences stay on `PowerSlotDef` / `WeaponDef` so a parallel weapon-combination change does not need a tutorial rewrite.
