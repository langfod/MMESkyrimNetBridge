# Milk Maid patron encounters

Magelight NPC Maid rows offer **Find a thirsty patron**. The selected Maid approaches a random nearby eligible adult NPC, makes an offer, receives explicit acceptance, shares milk using the existing OStim/SexLab/P+ backend, and exchanges closing lines. No follower recruitment, gold, automatic conversion, refill or Elsie/SkyrimNet master. General MCM: Milk Maid Patron Offers, default on.

Authored speech is original, unvoiced Skyrim scene dialogue. Fuz Ro D'oh supplies readable silent-line timing. No acting directions are spoken. The offer uses optional ZaZ hands-at-hips (0221B9) when installed, otherwise vanilla IdleHandsBehindBack (000B240A); the invitation uses hands-behind-back, with actor-owned cleanup before feeding. It is a substitute, not Elsie's custom display poses. No Elsie animation assets are redistributed.

Intent: consensual adult breastfeeding seduction, using playful innuendo.

## API v1

GetAPIVersion() returns 1. MMEPatronEncounterAPI.RequestPatronFeed(maid, patron=None, dialogueMode=0) returns a positive encounter token when queued, zero when rejected. Mode0 authored; mode1 reserved and rejected. Explicit targets receive the same authoritative safety/exclusion checks as random targets. State/failure queries and CancelEncounter accept the token. Only the latest encounter is retained; tokens expire on load. Accepted request does not mean consent or confirmed animation.

States: preparing, approaching, ready_offer, offering, starting, feeding, aftermath, completed, cancelled, unknown. One encounter at a time. No permanent poller: one-second watchdog only during an active encounter. Startup, dialogue, approach and feeding have bounded deadlines. An owned approach scene and travel package bring the Maid to a temporarily held patron; the gate and both movement holds are released before backend handoff and on every exit. Existing breastfeeding service owns milk changes and backend animation; the encounter controller checks that exact service/request, not SexLab faction assumptions.

Routine footprints use MMELog.MasterDiagnostic and [MME Patron Encounter]. Genuine missing bindings, wrong dialogue speakers and stalled phases use deduplicated alarms. Unavailable actors/no patron/insufficient milk are normal skips.

## Future external dialogue adapter (not implemented)

Preserve one encounter API with a dialogue mode. External mode bypasses native dialogue actions, never plays empty INFO lines. Adapter turns carry encounter token, turn token, speaker, listener and purpose. Controller alone owns movement, poses, safety and feeding. Require explicit structured acceptance and separate speech-completion confirmation; reject stale/duplicate callbacks. If provider is absent or expires, cancel. Future YAML syntax/speech callbacks remain unverified; no current SkyrimNet registration, prompt, settings or generated speech.

## Validation

Compile all owners and roster/MCM; round-trip independent quest, aliases, scene/INFO scripts, original text and masters; package ESP/SEQ/PEX/source. Live test NPC source and non-Maid patron, random selection, offer/acceptance/invitation, pose cleanup, backend startup/completion, aftermath, repeat/cancel/disable, no-patron and logging-off behavior. Each backend requires its own runtime coverage; a SexLab/P+ run does not prove OStim or VR.

Live 2026-11-20: Saadia selected from the actual roster button; random eligible female patron Hulda. All five native dialogue lines, both introduction poses, confirmed OStim thread startup/completion, milk consumption, closing scene and alias cleanup passed. Separate male-patron approach/cancellation cleared both aliases; self/player/reserved-mode/duplicate rejection and no-eligible-patron behavior passed. Master-off normal traces absent. Existing save used without saving. SexLab/P+, VR, physical MCM disable during feeding and animal exclusion runtime remain untested. Actors resume normal AI after feeding and can move during closing lines.

The test profile has OStim breastfeeding disabled by preference and no available Standard SexLab breastfeeding scene. OStim was temporarily enabled in memory for testing; disk preferences were preserved. Enable OStim breastfeeding in Milk Drinking or provide compatible registered SexLab scenes before using the button.

## Ordinary activities (2026-11-21)
Patron selection accepts chairs, ordinary idles and known short MME drink/give activity. BeginSocial preserves sleeping, current-scene, player-dialogue, combat, framework, milking, restraint and unknown-owner exclusions. Both actors receive bounded standing preparation before movement holds. Remove preparation AI holds before approach, retaining owner reservations; release all owned preparation state before feeding and on cancellation/load/disable. Preparation timeout is a normal cancellation. Existing strict and shout APIs remain compatible; no new native function or permanent poller.

Local diagnostic helper: tools/development/patron-tests/README.md. It is never compiled by the normal build or attached to a form, and the release verifier rejects its source/PEX anywhere in an archive. No test conversion, refill, settings changes or automatic startup. Live probes require explicit invocation in an unsaved test session.
