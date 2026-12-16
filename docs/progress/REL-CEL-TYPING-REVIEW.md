# REL-CEL-TYPING independent review

Author: DeepSeek Flash. Reviewer: GPT-6 Astra. Reviewed the runtime change and
new regression file independently on the release-candidate gameplay baseline.

Runtime correction approved: `_begin_sector()` releases the old typing modal
before restoring normal sector simulation. Continue and bonus both set the gate
but their no-prompt return paths did not clear it. Normal modal input ownership,
pause, final-boss policy and seeded combat math keep their existing owners.

Reproduction uses real `main.tscn`, injects the exhausted-lives boundary, accepts
the real continue panel, then steps the normal Cel Shock schedule. Before the
fix, the controller returned to PLAYING with `modal_open=true`; `l4_time`
ran with three carriers while both layer and ticker stayed hidden. A rendered
Compatibility screenshot confirms the missing interface. The identical resumed
path with the fix shows the header, timer, target ticker and readable word tags.

Initial fresh-start checks covered all five Cel typing phases with successful
keyboard-event word completion and pause/resume. Full autoplay campaign entry
also showed all five. Forward+ checked the first three sections. Those checks
did not reproduce the bug because autoplay skips human continue and bonus flows.

Test review required replacing an invalid route-index shortcut with a real
offered route and `EventBus.route_chosen`. The author corrected this with a
narrow combat-node fixture, and extended input coverage to whole-word completion.
Missing tags now fail semantic assertions rather than raising dictionary errors.
The original red check failed both regressions against the old controller;
final green checks, build and CI evidence belong in REL-CEL-TYPING.md.
