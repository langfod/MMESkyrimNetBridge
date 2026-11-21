# Milk Maid patron encounters

Magelight NPC Maid rows offer **Find a thirsty patron**. The selected Maid approaches a random nearby eligible adult NPC, makes an offer, receives explicit acceptance, shares milk using the existing OStim/SexLab/P+ backend, and exchanges closing lines. No follower recruitment, gold, automatic conversion, refill or Elsie/SkyrimNet master. General MCM: Milk Maid Patron Offers, default on.

**Hey there!** offers eligible player Milk Maids a self-offer and lists up to four nearby NPC Milk Maids by name. Choosing a maid sends her to the patron you spoke to. The NPC exchange has three turns: the maid offers, the patron laughs and accepts, and the maid replies. The player self-offer keeps its shorter acceptance. Fuz Ro D'oh supplies timing for the original, unvoiced dialogue. The NPC presentation requests the Elsie hands-behind and closing poses with a vanilla fallback.

Intent: consensual adult breastfeeding seduction, using playful innuendo.

## Patron approach speed (planned)

- **Goal.** A ready pair starts the offer promptly. A distant NPC visibly runs to the partner. Measure from the player's choice or Magelight click through the first line, including menu close, search or explicit selection, preparation, travel and pose handoff.
- **Baseline.** Saadia started about 995 units from Sinmir. The run was assigned 4.66 seconds into the encounter timer. The first line began at 17.78 seconds, about 22 seconds after the player's choice. Only 0.20 seconds elapsed from confirmed standing holds to the first line. The largest unmeasured interval was between run assignment and the request for presentation holds.
- **Master Papyrus footprints.** Use the existing active encounter updates. Include encounter ID, runner, partner and elapsed real time. Keep the two workers' measurements independent.
  - Stamp request entry, selection complete, both actors ready and run assignment. For a standing pair already in range, mark the direct handoff. For a seated actor, record when they stand.
  - At assignment, record requested package, current package and starting distance. Record the first observed switch to the run package, any takeover, and first displacement from the starting position. Use a small movement threshold to filter idle jitter. Mark an unobserved transition as unknown.
  - Record first entry within 180 units and line of sight in each direction. If sight is blocking the offer, record when both directions first clear. Stamp the arrival decision before requesting the presentation holds.
  - Emit one approach summary for arrival, teleport or cancellation. Include closest distance, longest observed stationary interval, largest gap between updates, and time from arrival decision to first line when available. Emit changes once per transition. Ordinary travel and a successful fallback use the master toggle. A failed owned handoff with no recovery uses the existing deduplicated alarm.
- **Speed changes after measurement.** If standing preparation dominates, remove redundant hold or package requests. If the run package becomes active late, fix the package handoff. If actors arrive early but wait, advance on the first eligible update. If sight or pathing blocks arrival, retain the bounded fallback. Reuse the existing controller and preparation scripts.
- **Behavior to preserve.** Start the ten-second deadline at run assignment. On the first update at or after the deadline, check normal arrival first, then move only the NPC beside the waiting partner if safety, cell and ownership still pass. Keep the player stationary, both scene workers independent, and the authored exchange and cleanup intact.
- **Short acceptance test.** Replay a close standing pair and a distant or obstructed pair in the Bannered Mare. Compare the same route before and after using Papyrus and runtime data. Record click-to-first-line, prep time, time to first movement, approach outcome and arrival-to-line. As a proposed target, a standing pair with confirmed holds should begin its first line within one second. Report observed update delay separately. Check one two-pair run for cross-talk and one master-off run for quiet logs. Visual timing is player-reviewed.

## API v1

GetAPIVersion() returns 1. MMEPatronEncounterAPI.RequestPatronFeed(maid, patron=None, dialogueMode=0) returns a positive encounter token when queued, zero when rejected. Mode 0 starts the normal search or explicit pair. Mode 2 accepts the chosen dialogue pair. Mode 1 is reserved. Explicit targets receive the same authoritative safety/exclusion checks as random targets. State/failure queries and CancelEncounter accept the token. Each worker retains its most recent encounter. Tokens expire on load. Accepted request does not mean consent or confirmed animation.

States: preparing, approaching, ready_offer, offering, starting, feeding, aftermath, completed, cancelled, unknown. Up to two disjoint pairs can run together when the animation backend accepts them. Each pair owns its actors, travel packages, scene callbacks and cleanup. No permanent poller: one-second watchdog only during an active encounter. Startup, dialogue, approach and feeding have bounded deadlines. The assigned NPC runs toward the waiting partner. After ten seconds, a same-cell fallback places the NPC beside the partner if both reservations are still valid. The player stays in place. During the handoff, the gate and both movement holds are released before backend handoff and on every exit. Existing breastfeeding service owns milk changes and backend animation; the encounter controller checks that exact service/request, not SexLab faction assumptions.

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
