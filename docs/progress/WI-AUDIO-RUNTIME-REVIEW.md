# WI-AUDIO-RUNTIME independent review

Author DeepSeek Flash; reviewer GPT-6 Astra. First-proof profile mapping and
admission-only sequence advancement are sound in source. Engine execution is
pending the runtime dependency repair. Required corrections before acceptance:

- `weapon_rack_changed` is a display announcement, not a swap fact. It is also
  emitted by `_on_weave_changed` and draft/install refreshes without changing
  slot. Retiring every profile voice on every such event cuts valid audio.
  Track the active slot and retire on actual slot transition; direct Apply/
  close consumers can call the published retire API. Add a same-slot refresh
  regression plus a real changed-slot retirement check.
- `tunnel_camera_changed` emits repeatedly while the blend changes. Treat
  lifecycle boundaries idempotently rather than every intermediate camera
  frame as another cancellation. Preserve new accepted cues after the
  perspective owner has switched; test repeated same-phase updates.
- `WeaponAudioProfile` advertises immutable cached dictionaries but returns
  mutable nested plans. Freeze nested dictionaries/arrays or return an isolated
  value; include a meaningful ownership test rather than equality-only checks.

Preserve the six pinned hooks, no sustain loops yet, exact perfect pitch,
legacy hooks, no rejected-request RNG and bounded cache/voices. Parent runs
audio suites after correction; live side/rail audition and listening remain
separate gates.

## Correction review

Reviewed the author's slot-transition tracker, idempotent tunnel-phase boundary,
and deeply isolated cache return values. These address all three source findings;
new regressions distinguish a display refresh from a true swap and mutate nested
copies to verify ownership. Parent audio-suite execution is now running. The
cache still has the known runtime-owned BulletField subclass parse break, so
suite results must report that dependency diagnostic separately until corrected.
