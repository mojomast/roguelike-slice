# Reef launch — title and menus

The cinematic cuts from the fusion blast to a four-second rear-camera pass
through Neon Reef. The title reuses this projection at idle speed. The
logo lands on four accents at 0.30, 0.59, 0.79 and 1.32 seconds. Regenerate
the stereo sting with `python3 tools/sfx/title_drop.py`; it plays through
the SFX bus and stops when the title hides. Reduced motion replaces the
fly-through and impact movement with still artwork and fades.

Run setup and the pilot deck flank the launch controls. The shared theme
also carries the new action treatment through pause, draft and results.
Stage selection uses the unlocked region's art behind the dossier panels.

Godot 4.8 Compatibility previews checked at 16:9. The first layout moved
Credits out of the path used by the screen contract; keeping it in the
original container fixed that failure. UI/audio GUT: 292 passing, including
`tests/ui/test_reef_launch.gd`. Physical controller and speaker checks remain.
