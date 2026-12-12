# Gore system (blood VFX)

GORE-1 adds the core blood layer used by the blood level. Everything here is
purely visual: no gameplay, collision, timing or gameplay-RNG changes, so
seeded autopilot runs and headless sims are unaffected.

## Files

| File | Role |
|---|---|
| `src/vfx/gore/gore_system.gd` | `GoreSystem` node + shared gate, event listeners |
| `src/vfx/gore/gore_particles.gd` | `GoreParticles` pooled CPU store, one MultiMesh draw |
| `src/core/settings.gd` | `gore_intensity` (0..3, default 3) |
| `src/vfx/debug/vfx_overlay.gd` | F9 `Gore` line and particle totals |
| `tests/vfx/test_gore_system.gd` | Contract tests |

## The shared gore gate

Every gore ticket must use the same rule:

```gdscript
GoreSystem.active()  # true only on a level whose tint carries &"blood"
GoreSystem.scale()   # 0.0 off, 0.25 low, 0.6 medium, 1.0 high
```

`active()` is true only when **both** hold:

1. `Settings.instance().gore_intensity > 0` (0 = off, 1 low, 2 medium, 3 high);
2. the active level's `VfxTintProfile.color_roles` has the `&"blood"` key.
   `GoreSystem` checks `LevelLibrary.current().vfx_tint` first and falls back to
   the synced `VfxBus.tint`, so tests and tools can preview a tint directly.

Only `level_3`'s tint should define `&"blood"` (and `&"blood_dark"` for chunks).
Levels 1 and 2 have no blood role, so they never fire gore. The data ticket that
creates the level_3 tint owns those two colour entries; until that data lands the
gate is closed everywhere.

Never fire gore directly on a level. Ask the gate:

```gdscript
if not GoreSystem.active():
    return
var count := maxi(1, int(round(BASE_COUNT * GoreSystem.scale())))
```

Do not consume the gameplay `SeededRng`; gore code owns cosmetic RNG only
(`GoreSystem` and `GoreParticles` each keep a `RandomNumberGenerator`).

## Budgets

`GoreParticles` is a fixed pool drawn as one MultiMesh batch.

| Budget | Full intensity (scale 1.0) | Scaled by |
|---|---|---|
| Droplets / blood particles | 1500 live | `GoreSystem.scale()` |
| Gibs / chunk debris | 48 live | `GoreSystem.scale()` |

When a budget is full the oldest live entry dies first and the new one takes its
slot, so a burst can never grow the pool. At 25% and 60% the caps are 375/12 and
900/28. The F9 overlay counts gore droplets and gibs in its `Particles` total and
prints a separate `Gore` line with both counts against their current budgets.

## Event hooks

`GoreSystem` listens to existing `EventBus` signals; gameplay emits nothing new.

| Signal | Effect |
|---|---|
| `enemy_damaged(id, position)` | small droplet spray away from the hit axis |
| `enemy_destroyed(id, position, points)` | larger spray plus 3-8 gibs |
| `shield_hit(position)` | short burst at the ship |
| `player_died(position, lives_left)` | short burst at the ship |
| `level_changed(...)` | clears the pool when the level changes |

Counts and speed/life/size ranges are `const`s at the top of
`gore_system.gd`, not scattered magic numbers.

## Wiring

The node is deliberately not hard-wired from other systems. Add one
`GoreSystem` node under `Main` (or under the `VFX` autoload) at integration
time:

```gdscript
var gore := GoreSystem.new()
add_child(gore)
```

`src/core/main.tscn` and `src/vfx/vfx_bus.gd` are outside GORE-1's file lease,
so the hookup is left for the integration ticket; the contract tests add the
node themselves. `GoreSystem.instance()` / `GoreSystem.stats()` are null-safe
when no node exists, so the overlay degrades to `Gore: n/a`.

## How later gore tickets plug in

- **Decals / blood pools**: read `GoreSystem.active()` and `scale()` before
  spawning; place a floor-aligned decal at the position from `enemy_destroyed`,
  use `GoreSystem`'s tint roles for colour, and keep the oldest-first policy for
  your own capped pool.
- **Drips**: spawn from the same death/hit positions, scale droplet count with
  `GoreSystem.scale()`, and let `GoreParticles` own the moving droplets.
- **Vignette / screen blood**: gate on the same calls, drive a CanvasLayer or
  post layer from `player_died` / `shield_hit`, and scale strength with
  `GoreSystem.scale()`; no new gameplay signals.
- **Fluid shader**: treat the shader as presentation only; feed it from the
  existing event positions and the tint's `blood` / `blood_dark` roles. Keep its
  particle/step budget in the shader or a capped CPU driver, never a new
  gameplay dependency.

All of them share the same rule: no `&"blood"` role (levels 1 and 2) means no
gore, and `gore_intensity == 0` always means off.
