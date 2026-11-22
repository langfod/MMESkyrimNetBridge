# Dungeon equipment and Narrator opening — 2026-11-21

Scope: implement/install only. Gameplay testing and worm visual investigation are deferred by the user. Speech is unrestricted for victims and witnesses.

## Verified prerequisites

- Installed SkyrimNet Beta28 API and shipped response-format template: DirectNarration is a factual event/reaction request, not a direct Narrator TTS command. Narrator audio is supported through narration segments wrapped in asterisks. A scoped user-final-instructions module follows the normal response format and requests one third-person opening about the actual named victim, then free character speech. The user's narration-enabled setting remains authoritative. This is a requested generation format, not a verified playback-order guarantee; no game launch is authorized in this step.
- SexLab IsStrippable is the established MME armor gate. The OStim-only build already replaces that adapter with MMEFrameworkBackend.IsStrippable. No new SexLab dependency is introduced into the standalone equipment ledger.
- houseCARL verified OStim.esp:000DB1 is OStimNoStrip. Installed OActor Redress explicitly tracks items from the current scene. Creature captures do not own an OStim thread; Undress/Redress must not be borrowed.
- DD's installed source exposes zad_Lockable and zad_InventoryDevice; the DD keyword family also identifies rendered devices. All zad_ keyword items are conservatively protected. No unlock calls are used.
- MME's per-wearer special-armor classifier and timed-lock check protect the existing living/parasite/Dwemer and Milk Cuirass paths. Armor policy remains in MMEArmorScript; the equipment ledger remains backend-neutral.

## Ownership and lifecycle

MMEDungeonTrapEquipment owns a per-actor removed-item ledger and encounter owner/epoch. The existing MMEDungeonSurprise owner strips after successful preparation and before paired entry. It restores after exhaustion finishes, on failed entry, interruption, unload and load recovery. Existing shared recovery and the existing cell-ready event invoke ledger recovery, including deferred unloaded actors returning to a cell. No new poll/timer or framework scene is added.

Only confirmed removed items are restored. Multi-slot pieces are deduplicated. Ambiguous duplicate-base inventory items are skipped, because base-form Papyrus equip calls cannot guarantee the exact enchanted/tempered copy. An item becoming ambiguous later stays pending and raises an alarm. A dead actor closes the ledger and leaves clothes in the corpse inventory. Missing items and newly occupied slots are respected; no inventory transfers, item copies or forced displacement. A newer animation owner, active SexLab/OStim scene or observed MME milking defers restoration rather than fighting it; pending failures can retry through load recovery.

The toggle is default On under Creature Trap Encounters. Turning it off affects future stripping, never prevents restoring an existing ledger. All framework dependencies remain optional.

## Narration and presentation

One event per confirmed capture/release stage, with the victim's name, actual target Actor reference and visible enjoyment. Speaker selection stays automatic; the named target may speak. Immutable stage tags select scoped directions; no writing directions are appended to historical fact text. Nonempty DirectNarration already persists the fact; failure uses silent persistent history. No forced observer, blacklist or speech purge. Protected items may remain; narration never claims automatic nudity. Both creatures remain partially swallowed in descriptions.

## Regression controls

Footprints: master-gated actor/owner/removed item/protected reason/restore/conflict/deferred/pending counts, plus scene stage, named victim and API result.
Alarms: deduplicated genuine missing protection prerequisites, ambiguous restoration or refused restoration, and failed reaction/history dispatch. Expected protected-item skips are footprints.
New gameplay owner: MMEDungeonTrapEquipment.psc. Narration owner: existing MMEDungeonTrapReactions.psc. No new plugin records/native functions, AI muting or animation assets: NA.
Build checks cover standard and OStim-only compile, desktop/VR native editor catalog, MCM layout, source/PEX manifests, scoped prompt/payload contracts and archive CRC. Runtime equipment order, exact visual stripping, narrator playback order and word choice remain explicitly untested.

Sources: SkyrimNet Beta28 shipped SkyrimNetApi.psc and response-format module; official https://github.com/MinLL/SkyrimNet-GamePlugin/releases/tag/vbeta28 ; official trigger workflow https://github.com/MinLL/SkyrimNet-GamePlugin/blob/main/docs/modding/WORKFLOW_TRIGGERS.md ; installed OStim OActor.psc, MME SexLab adapter, DD zadLibs.psc, and houseCARL keyword read.
