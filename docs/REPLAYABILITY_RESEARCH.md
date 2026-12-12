# Replayability research (SPP-2)

This note covers what the research on roguelites suggested for Shotty Pew Pew 2, and
how each idea maps to a feature in SPP-2.

## Findings

1. **Moment-to-moment feel comes first.** Progression systems can't rescue a
   core loop that isn't fun on its own. Polish on shooting, hits, explosions and
   sound pays off before any meta layer.
2. **Variety should come from meaningful choices, not only randomness.** Players
   should finish a run knowing what they could have done differently. Deaths
   that feel unavoidable push people away.
3. **Discovery is a long-term goal.** In Vampire Survivors, weapon evolutions
   turn simple guns into goals. Players hunt the remaining evolutions once
   they've seen the first. The best moments are when a combination produces
   visual overload. Evolutions are earned by beating an **elite** and opening its
   chest, which also makes elites exciting.
4. **Opt-in difficulty extends the endgame.** Hades' Pact of Punishment unlocks
   after the first clear. Players stack "conditions" that raise Heat, and they
   choose which combination of pain to take on. One reviewer noted that Hades got
   samey after about ten runs, and the Pact is what kept it going.
5. **Meta progression should give every run meaning** without trivialising
   skill. It should unlock variety and goals, not raw power.
6. **Juice is multi-sensory.** Feedback should hit the eyes and ears together.
   Layered sounds (transient + body + tail) beat a single blip. Every player
   action needs a clear, "full" audio response, and screen shake and hit-stop add
   weight.

## Mapping to SPP-2

| Finding | SPP-2 feature |
|---|---|
| 1, 6 | SFX overhaul: offline layered synthesis for every hook, a voice-managed mixer, pitch variation. Graphics pass: fusion-tinted player fire, chain "fever" edge glow, hit/danger feedback, richer weapon effects. |
| 2, 3 | Elites now actually spawn, and each one drops an **Essence Orb** that infuses a new essence into the Fusion Core. The pick favours essences you don't have yet, so runs reach different recipes. Taking the orb is a positional risk/reward choice. |
| 3 | **Fusion Codex**: a persistent collection of every recipe. Undiscovered ones show their ingredient count and later a hint. "NEW FUSION DISCOVERED" fanfare. |
| 4 | **Pew Pressure**: an 8-step opt-in ladder of named conditions for a score bonus. The next step unlocks by clearing the current one. |
| 5 | **Profile**: personal bests per mode, a **Daily Run** (a shared date seed plus a daily gift card) and run stats. Nothing in the profile adds raw power. |

## Sources

- [Why We Can't Stop Playing These Roguelites (feedme.design)](https://www.feedme.design/why-we-cant-stop-playing-these-roguelites)
- [The Emotions of Rogue-Lites (J. Boger)](https://jboger.substack.com/p/the-emotions-of-rogue-lites)
- [Vampire Survivors weapons and engagement (nowloading.co)](https://nowloading.co/vampire-survivors-weapons)
- [Vampire Survivors weapon evolution guide (BlueStacks)](https://www.bluestacks.com/blog/game-guides/vampire-survivors/vps-weapon-evolution-guide-en.html)
- [Hades meta-progression: Mirror, Pact, Arcana](https://saschb2b.github.io/game-mechanics/games/hades/meta-progression)
- [Hades Ascends the Action Roguelike Throne (Game Wisdom)](https://game-wisdom.com/?p=25324)
- [Squeezing more juice out of your game design (Game Developer)](https://gamedeveloper.com/design/squeezing-more-juice-out-of-your-game-design-)
- [The "Juice" Factor: Designing Game Feel (HackRead)](https://hackread.com/the-juice-factor-designing-game-feel/)
- [Designing Game Feel: A Survey (Pichlmair & Johansen)](https://arxiv.org/pdf/2011.09201)
