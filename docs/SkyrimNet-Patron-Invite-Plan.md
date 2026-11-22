# SkyrimNet patron invitation: investigation draft

Scope assumption: replace the SkyrimNet breastfeeding action behavior with AI dialogue; keep the Magelight authored encounter available. No implementation, installation, AI request or game launch during this investigation.

## Verified current state
- Two action names normalize direction: StartBreastfeedingMilkShare (speaker source) and StartBreastfeedingDrinkFromTarget (speaker drinker). Both call MMEAlertsController wrappers into MMESkyrimNetVoiceControls. Legacy/active Beta25 content copies must move together, with only one installed action per name.
- Current source explicitly retires the Yes/No UI: ConfirmPlayerBreastfeeding only validates eligibility. docs/SkyrimNet-Breastfeeding-Confirmation.md is stale. Restoring player-only confirmation is required, not merely preserving the documentation.
- Patron API mode1 is reserved/rejected; its current eligibility excludes player participants, requires a Milk Maid source with >=1 milk and excludes milk-role patrons. Existing YAML OStim actions are broader and permit non-Maid sources. Do not silently apply the roster restrictions to every existing AI action.
- Installed SkyrimNet API/DLL winner is skyrimnet-beta28.zip. Its API offers targeted DirectNarration, custom generation/decision callbacks and package ownership. Our narrow SDK does not declare the whole installed API. Generation success is not speech completion; RegisterDialogueToListener is not established as a play-this-text API.
- OStim integration already uses NoPlayerControl for player-containing scenes, with configured20s default clamped5..60s, owned thread cancellation and watchdogs. No new global DisablePlayerControls/SetPlayerAIDriven calls are necessary for the proposed flow.

## Proposed flow
1. Keep both existing YAML identities/directions and route them to an optional SkyrimNet adapter. Use the selected conversation partner, not a new random patron. The NPC source invites; patron accepts/declines; source gives a brief invitation to proceed. If the initial invitation already came from the action-selecting dialogue, acknowledge it instead of generating it twice.
2. Reuse encounter mechanical ownership/preparation and enable the reserved external-dialogue mode deliberately. Native INFO scenes must not speak in this mode. A small new MMEPatronSkyrimNet adapter owns SkyrimNet requests, per-turn context and callbacks; the encounter controller owns actors, preparation, poses and backend handoff. Define the player/broader-source branch explicitly before changing the API.
3. Generate NPC replies through SkyrimNet's normal actor-context dialogue. Keep one brief spoken line per turn; no directions in event-history text. Reuse existing lore/decorators. Record NPC agreement as an explicit phase-bound result, not a substring search for yes. Decline/timeout cancels without starting feeding.
4. For player participation, use the player-only Yes/No message as the response. Never generate agreement on the player's behalf. Wait for the prompt to close, then revalidate actors/backend/settings. No player movement/control hold during AI/network or consent waits; allow walking away to cancel.
5. Wait for final invitation playback completion, release only our preparation/pose holds, then hand off to the current breastfeeding backend. After confirmed completion, request brief patron/maid closing reactions. Skip generated player lines unless separately requested/opted into.
6. Retain the feature's disable/cancel/load cleanup. One active encounter, bounded deadlines, epoch/token/turn/speaker/listener checks. Reject stale/duplicate callbacks and block old direct-action bypasses during the chain. Normal traces under master Papyrus toggle; deduplicated alarms for broken prerequisites, not refusal or ordinary busy actors.

## Player controls recommendation
Use the current breastfeeding backend after explicit approval. OStim/SexLab own the actual scene controls and restore them. Keep framework timers and emergency stop/owned cancellation. Do not layer an extra global control lock over the invitation, nor call EnablePlayerControls indiscriminately on cleanup. Verify player-feeding and player-drinking, normal end, early stop, startup failure and load interruption independently. NPC-only live success does not prove player control restoration.

## Remaining proof before implementation
SkyrimNet issue470 documents AudioStarted/AudioEnded events for normal AI speech, and a separate silent-INFO issue later marked fixed. This supports an event-driven design; it does not verify Beta28 event payload/correlation. Probe this installed build with the event monitor: actual actor sender, line/request identity, generation vs playback order, end/cancel events, outbound-events setting and an unrelated overlapping line. Do not use global queue length or fixed delays as proof of a particular line ending. Also verify how NPC acceptance can be delivered as a structured phase-bound decision alongside normal spoken dialogue. YAML parsing alone cannot prove either behavior.

If the installed interface cannot safely correlate normal replies and completion, keep the existing YAML/backend behavior available until a narrow integration is verified; do not silently substitute animation for a failed invitation. Broader AI eligibility versus strict Milk Maid/non-Maid patron eligibility is a remaining scope choice; recommended default is preserve existing AI compatibility.

## Sources
- https://github.com/MinLL/SkyrimNet-GamePlugin/blob/main/Source/Scripts/SkyrimNetApi.psc
- https://github.com/MinLL/SkyrimNet-GamePlugin/blob/main/docs/modding/WORKFLOW_ACTIONS.md
- https://github.com/MinLL/SkyrimNet-GamePlugin/issues/470
- Local Source/Scripts/MMESkyrimNetVoiceControls.psc, MMEOStimIntegration.psc, MMEDebug.psc, MMEPatronEncounterController.psc; installed Beta28 SkyrimNetApi.psc and OStim Standalone OThreadBuilder.psc.
