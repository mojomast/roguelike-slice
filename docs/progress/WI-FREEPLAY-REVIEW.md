# WI-FREEPLAY independent source review

Author DeepSeek Flash; reviewer GPT-6 Astra. Engine verification awaits the
runtime signature repair. Initial concrete findings within the freeplay lease:

1. `WeaponLabSession` declares `targets` but consistently uses undeclared
   `_targets`. Reconcile the declaration/API before import.
2. `LabIntentFilter.auto_fire` defaults true; a deterministic Pilot without
   auto_fire is silently promoted to autofire. Follow the production convention
   when the wrapped source has no property; tests claiming no shots after editor
   close must actually retain manual fire.
3. Slot replacement installs a fresh WeaponBuild whose identity revision can
   equal the old object. Notify the executor of build object replacement, or
   propose the small authoritative runtime-owner hook. Same-archetype Apply
   must not retain the previous build's captures/evolution state or pending
   owned effects by accidentally matching numeric revisions.
4. Applying a parked slot closes the editor but does not reset charge/owned
   transient state for that replaced slot; define replacement/retirement with
   the same runtime hook and test both active and parked replacement.

The session's reversible input/world ownership and real reflection approach
otherwise follow the intended boundaries. Actual engine tests, configuration
caps, safe-mode failure recovery, rendering and controller persistence isolation
remain required. Do not edit core/runtime files from this lease.
