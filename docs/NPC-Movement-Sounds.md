# NPC movement sounds

NPCs share the player's nine sound-route selections and catalog. Defaults use
flops below the adjustable 50% boundary, slaps from the boundary to below full,
and moan slaps at full capacity or above. Walking/sneaking selects Slow, normal
running Fast and sprinting Faster. Custom selections remain authoritative.

Body -> Movement Sounds keeps NPC Movement Sounds (default on) and NPC Volume
Multiplier (default 100%, 0-200% in 5% steps). The multiplier applies before the
combined cap. Sneak volume defaults to 50%. Actors own independent sound handles;
NPC cleanup cannot revoke the player controller's sound.

Only established, loaded MME Milk Maids within 2000 units in the player's cell
qualify. Each actor uses her own milk capacity, movement and scene state. Existing
cached discovery and scheduler ownership remain unchanged; the catalog adds no
Papyrus polling or actor scans. Stationary, swimming, mounted, furniture, unloaded,
out-of-range and scene/milking actors stop playback. No conversions or milk-value
changes are introduced. Notification rules remain above half full.

See [Movement-Sound-Catalog.md](Movement-Sound-Catalog.md) for adding new sounds,
stable save IDs, startup loading, native API and build/test requirements.
