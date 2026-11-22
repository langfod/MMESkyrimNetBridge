# MME reaction routing

MME DirectNarration event text now contains a reserved `[MME reaction:self]` or
`[MME reaction:observer]` routing tag and factual situation text. Shared output
rules and style are supplied by the MME system-head submodule, gated on the
triggering event's type and data.narration. It never scans history or sets actor
role flags. Concurrent events retain their own routing tags and actor references.

NPC armor, fullness, milk drinking and thought self-reactions explicitly select
the affected NPC. Player observer routes retain automatic NPC selection; private
player callbacks retain their own routing/correlation checks. Feeder/listener
roles remain explicit. Known instruction echoes are suppressed before player TTS.

Common.self_instructions, Common.observer_instructions and Lore.shared_guidance
are editable in the narration editor. Shared instruction storage contains no
actor identity; an edit may apply to an already queued reaction. Personal prompt
overrides remain untouched and may still contain older instructions. Old events
already recorded in SkyrimNet history are not rewritten. Optional SkyrimNet
absence, cooldowns, chances, milk calculations and gameplay behavior are unchanged.

Validated with scoped template previews and executable routing/composition tests.
Actual post-install speech and behavior in third-party prompt overrides require
in-game acceptance. Prompt separation reduces instruction leakage; it is not a
guarantee that every model follows the requested format.

Private player self-comments request the configured SkyrimNet default model (empty API variant). First-time player conversion chooses surprise, curiosity, or amusement and addresses the player herself. Previous wording is available only when the player has a stored prior line in the loaded save. NPC conversion goes directly to SkyrimNet with the affected NPC speaking to the player. Master Papyrus logging records the route and player cue.
