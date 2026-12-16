# WI-ACCESS live integration

Owner: Astra. Exact lease and acceptance tests: `docs/progress/WI-ACCESS.md`.

## Equipment authority

Each WeaponBuild stores optional `primary_id` and `secondary_id` production
catalog ids. Empty fields preserve the legacy PowerBar resolver. A selected
primary takes precedence over the global main group until a successful deliberate
main-slot purchase clears that active build's override. Other purchases preserve
both fields. A selected secondary fires immediately, independently of the bar's
missile level; selecting another missile replaces only that build's secondary.
The side WeaponSystem resolver is also used by RailWeapons. Unknown or wrong-role
optional ids fall back to legacy resolution on load.

Opening offers precede the first combat tick. Recurring offers precede ordinary
drafts, then resume that same draft exactly once. Each offer has a private seed
stream and explicit Keep/Skip. Equip stores real ids rather than generated cards.

## Lab lifecycle

The title intent creates a fresh training-isolated run and attaches the existing
WeaponLabSession to production GameWorld/WeaponSystem. Its session owns editor
pause and swaps; RunController suppresses its campaign swap handler during lab.
Pause Edit closes the pause menu before transferring ownership to the editor.
Build replacement uses WeaponSystem.replace_build, including parked slots.

Isolation starts before run-start facts and survives cleanup/title facts. Lab
kills, fusions, pauses and exits never write campaign/profile/history/Continue,
bestiary, hints or replay. A recovery resets the range instead of ending a run.
The lab uses local options and restores the title's selected deck on exit.

Only the executable Mirror Engine/Solar Lance provider rows are advertised.
Authored evolutions are validated against those definitions. Pending archetypes
stay outside the live provider.
