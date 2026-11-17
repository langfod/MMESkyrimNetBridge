# Movement sounds

> Current routing: walking and sneaking use Slow; normal running uses Fast; sprinting uses Faster at 25% above Fast cadence. Six selectors and existing saved IDs remain available.

Player and eligible nearby NPC Milk Maids use the same sound-only fullness threshold. Body → Movement Sounds → Flop Fullness Threshold defaults to 50%, range 0–100%, steps of 5%. At the threshold uses flops; below uses slaps. No hysteresis or new polling loop. Notifications keep their existing above-half-full rules.

| Movement | Below threshold | At/above threshold |
|---|---|---|
| Walking / sneaking | Slow slaps | Slow flops |
| Normal running / jogging | Fast slaps | Fast flops |
| Stamina-consuming sprint | Faster slaps | Faster flops |

Six dropdowns offer Off and all six WAVs. Off retains saved choice 0 (silence); the caption avoids SkyUI's reserved "None" end-of-list marker. Each route retains a 0–200% volume slider in 5% steps; sneak multiplier defaults to 50%. Existing sound masters, NPC multiplier, scene/menu/load guards and combined gain cap remain unchanged. Stationary actors are silent. Mining remains excluded.

Saved route keys 0/1/2/3 retain low walk/low sprint/high walk/high sprint. New low/high jogging routes append 4/5. Explicit saved choices, mute values and volumes are not rewritten. New defaults are slow for walking, fast for jogging, faster for sprinting; a saved customized sprint selection remains selected. Existing sound IDs 1–4 remain stable; 5/6 are Faster slaps/flops. A fresh native session and six-entry cache validation discard old four-entry caches.

Four existing WAVs are byte-preserved. Faster loops interleave an unchanged copy halfway between impacts without resampling, at original gain (no normalization was required). Slaps retain 4.275 seconds and increase from 10 to 20 impacts; flops retain 4.4 seconds and increase from 8 to 16. All are mono 44.1 kHz, 16-bit PCM, with silent seams and no clipping. tools/prepare_faster_movement_audio.py reproduces both files from the verified Fast WAVs; exact sample and measured cadence tests guard pitch and timing.

Original SOUN/SNDR pairs remain unchanged. New pairs 9E2/9E3 (Faster slaps) and 9E4/9E5 (Faster flops) retain existing output/category/loop policy. The source builder rejects record collisions and changes only sound groups and TES4 counts. No new masters or new save required.

MMEMovementSounds owns threshold/settings/cache and Papyrus routing, MovementPlaybackPolicy/MovementSoundPlayback owns native movement routing/playback. Existing controller/NPC owners renew eligibility; they do not add new timers. Master-gated route traces include actor, route, family base, chosen sound and gain. Missing descriptors/playback failures retain deduplicated alarms. Static audio/routing/build checks do not establish perceived loudness or live acceptance.

### Current pace routing

Walking and sneaking use Slow, normal running uses Fast, and sprinting uses Faster by default. Faster has 25% more impacts per second than Fast (80% intervals), preserving impact pitch. Six saved route keys and seven sound IDs remain stable; saved custom selections take precedence over defaults.
