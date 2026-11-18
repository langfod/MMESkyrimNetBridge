# Movement sounds

The scalable catalog and authoring workflow are documented in
[Movement-Sound-Catalog.md](Movement-Sound-Catalog.md).

| Fullness | Walk/sneak | Normal run | Sprint |
|---|---|---|---|
| Below threshold (default 50%) | Slow flops | Fast flops | Faster flops |
| Threshold to below full | Slow slaps | Fast slaps | Faster slaps |
| Full or overflowing | Slow moan slaps | Moan slaps | Faster moan slaps |

Body -> Movement Sounds contains nine configurable routes, with catalog-driven
selectors (Off plus all available sounds). Existing saved choices take precedence.
Each route keeps volume 0-200% in 5% steps. Sneak multiplier defaults to 50%; NPC
controls, combined gain cap and scene/menu/load protections remain unchanged.
Stationary actors are silent. Mining is excluded. This is movement audio only;
existing notification thresholds remain unchanged.

The original six WAVs/record identities are preserved. The moan family adds three
new records and prepared four-second mono 44.1 kHz PCM16 loops. Sound and route IDs
remain stable; presentation order is independent of saved selection identity.
New defaults require no new save; existing custom configurations are not reset.
No new Papyrus polling or actor scans are introduced. Catalog resolution happens
once at startup, and the existing native movement owner plays the selected clip.
