# ui_cards — level 1 mutation draft cards and icons

`blender -b -P assets/level1/ui_cards/build.py` from the repo root renders
every row of `AREAS["ui_cards"]`. `card_frame_{common,rare,epic,legendary}`
(256x384) are rounded-corner neon frames with an empty title band, a dark art
window and a bottom band; rarity colours are cyan / violet / magenta / gold,
legendary adds diamond ornaments, a crown chevron and an outer ring.
`card_back` is filled dark stock with a central diamond emblem and circuit
traces. The 16 `mut_*` icons (96x96) are glowing glyphs shaped as their name
(fan of arrows, arrow-through-block, zigzag, homing curve, forked bolt,
battery, hourglass, magnet, shield+plus, two orbs, crosshair, bomb+plus,
thick beam, chevrons, ringed X, cracked cannon).
Tweaking: all area numbers live in the one `STYLE` block at the top of
build.py (`STYLE["cards"]`, `STYLE["icons"]`, palette keys); the shared neon
look is `neon_style.STYLE`. Render time: ~1.5 minutes total on 2 CPU cores.
