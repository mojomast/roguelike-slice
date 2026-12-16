# WI-BASELINE independent review

Author: Kimi K3.1 Pro. Reviewer: GPT-6 Astra. Review covers the observer,
metric policy, tests and report against frozen `3fa0b009` production code.

The production-path harness and explicit stock-bot coverage limits are useful.
The four recorded campaigns show actual five-boss kills and five tunnel returns;
these outcomes do not establish charge/reflection/swap/Overdrive balance.

Measurement approval is pending correction of three findings:

1. **Outcome policy differs from production.** Earlier-sector boss escapes can
   precede a legitimate campaign win; only the final boss must be killed. The
   classifier currently labels every such win invalid. Separate campaign
   completion/terminal outcome from an all-boss-kills achievement.
2. **Rail damage completeness and kill aggregation.** Killed targets are removed
   from `target_hp`, so retained-key HP differences omit the lethal remainder.
   The current derived overkill is therefore not actual overkill. Use honest
   lower/upper bounds or authoritative contact evidence. Also accumulate kill
   deltas across tunnels rather than overwriting the campaign count with the
   latest tunnel's count.
3. **Boss attribution predicate.** `name == enemy_id or enemy_id != ""` accepts
   every nonempty id and assigns it to the latest row. Bind stable boss identity
   and test overlapping observations independently.

The author owns remediation and named regression additions under the existing
lease. Preserve the original raw artifacts with an explicit erratum; at most two
additional paired seed-7 runs are authorized if new observation data is needed.
No production gameplay changes or tuning are authorized by this review.

## V2 re-review

The outcome policy, cross-tunnel kill aggregation and root-entity damage binding
now address the three findings. V1 artifacts are preserved with an explicit
erratum, and two corrected seed-7 runs match.

One endpoint-observation edge case remains: a target spawned and killed wholly
inside a tick appears in neither HP dictionary. `rail_tick({}, {}, 8, 1)` must
not report complete. Parent takes the narrow metrics/test amendment for this
case: completeness also requires no kills and all accepted damage accounted for
by retained-key HP loss. Existing bounds are unchanged. The amended code needs
independent review by the baseline worker and the named wrapper test; no further
campaign sweep or frozen production edit is required. V2's aggregate already
reports incomplete; its incomplete-tick count is only a detected lower bound.

The parent-authored endpoint amendment passed independent Kimi review with no
findings and the repository-wrapper check: **15 tests, 62 assertions**. Log:
`/tmp/opencode/wi-baseline-endpoint-review.log`. No parse/load/collection/ignored
script errors. Baseline source/measurement review is accepted with its explicit
bounds and stock-bot coverage limits; full integration CI remains outstanding.
