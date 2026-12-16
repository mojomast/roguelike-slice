# LAB-RANDOMIZER — draft randomization

Base `5d08adf3`, branch `astra/lab-randomizer`. Contract: [LAB-TOOLS](LAB-TOOLS.md).

`WeaponLabRandomizer.roll(source, locked_fields, rng)` returns a fresh
`WeaponLabConfig.BuildConfig`. Pass the edited draft, a dictionary of editor
row names to booleans, and the editor's private `SeededRng`. Only true values
lock a row. Compare `to_dict()` to detect an unchanged roll. The caller owns
the draft, per-slot lock state, RNG lifetime and Apply.

The search tries up to five drafts, then single edits over shuffled catalog
entries on a valid source. It preserves locked array order and repeated ids,
retains capacity cards for a locked fusion bank, and gives locked evolution
families priority when selecting layers and modifiers. A nonempty locked
evolution pins its owning identity. New evolutions go through the prepared
build's install gate; every changed result passes production validation.
If no valid edit is found the copy is unchanged, including any invalid locked
values that still need manual correction.

## Verification

Foreground, serial, Godot 4.8-stable and GUT 9.7.1 with
`XDG_DATA_HOME=/tmp/opencode/lab-random-user` and
`GODOT=/tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64`:

- `tools/run_tests.sh -gselect=test_weapon_lab_randomizer.gd`: 10/10 passed,
  448 assertions, zero skipped. Covers seeded replay and installability, every
  lock, deep-copy isolation, prerequisite and cap conflicts, missing provider
  and impossible invalid locks.
- `tools/run_tests.sh -gdir=res://tests/freeplay`: 45/45 passed across five
  scripts, 7,555 assertions, zero skipped.

The first targeted run failed to infer a boolean from a dictionary lookup;
an explicit type fixed it. Final logs had no script or parse errors. JUnit
confirmed counts and skips. Both runs reported two ObjectDB instances and
one resource still in use at shutdown. The folder run also reported orphan
controls in the existing editor/panel/session tests.

Parent handoff: wire the API into the pending draft UI and verify Apply and
slot isolation in integration. CI and independent review remain pending.
