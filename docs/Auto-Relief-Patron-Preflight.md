# NPC automatic relief: implementation preflight

2026-11-21. Research snapshot: main 4ae0beb (Speed up patron encounters), after 6ec9667 and 4cd405c. Status: implementation-ready proposal; no gameplay implementation, install, game launch or commit in this preflight.

## Agreed experience

- NPC MME Milk Maids only. Player scheduling, manual requests and half-full reactions stay unchanged.
- Becoming full retains the existing immediate cosmetic reaction and arms the existing fixed delay (default one game hour, configurable 0–24). There is no new immediate patron slider and no random-hour/repeating scheduler.
- NPC full notification: `{actor}'s melons are full! She may seek relief soon.` The template is 52 characters; a 45-character substituted name reaches exactly 90.
- At the deadline, if still full and eligible, roll once: default 50% attempt the existing Offer Patron encounter, otherwise ordinary compatible self-milking.
- MCM “Offer Patron Instead”: 0–100%, steps 5%, default 50%, beside Auto Self-Milking. Tooltip must say chance to *attempt* a patron; absence/failure can make the completed patron share lower than the configured percentage. 0 keeps normal self-milking; 100 always tries a patron first. Existing masters still apply.
- No available patron -> compatible self-milking after safety revalidation. No continuous rerolls, repeated partner hunts or new recurring hour timer.

## Research findings that affect behavior

1. `MMEAlertsController.UpdateCapacityState/ProcessActor` detects a transition into full, not every scan while full. An unseeded first observation records status without a false crossing. `PlayFullnessSelfMilkAnimation` is short presentation, not milk removal. `QueueAutoSelfMilking` stores one actor/deadline and `ArmNextGameTimeUpdate` uses the existing single game-time registration. The minimum actual scheduled zero-delay is 0.01 game hour, retained.
2. Original installed `MilkQUEST.psc` has independent earlier actions: auto-mode milking armor and Milk Slaves can call MilkSelf at >=75%; living/parasite armor has its own random effects. Original MME can therefore pre-empt this delayed feature. Do not suppress or reroute those rules. Its authoritative milking start already calls `ConfirmOrCancelAutoSelfMilking`; extend cleanup to the new automatic offer record.
3. `ResolveDueAutoSelfMilking` currently removes its queue entry before dispatch. `StartCompatible` returning true means dispatch/handled, not confirmed milk removal; living/parasite armor deliberately returns true without ordinary MilkSelf. Preserve this armor policy; do not call the raw spell as a universal fallback.
4. The roster button (`fomod/choices/maid-roster-ui/Source/Scripts/MMEMaidRosterUI.psc`, patron branch) calls `MMEPatronEncounterAPI.RequestPatronFeed(target)` with no explicit patron and mode0. Positive token means queued, not agreement or feeding. Reuse its same authored scene and backend flow, not a second partner finder or reserved SkyrimNet mode1.
5. Patron selection uses a bounded native nearby snapshot and existing filters: adult loaded available non-Milk-Maid NPC, not player/source/hostile, no existing dialogue/scene/reservation, within its normal radius. It can choose eligible NPCs of either sex; do not silently invent male-only selection. Source and patron preparation can stand seated actors and leave basic idles safely. Sitting/drinking alone should not defeat this social route.
6. Coordinator supports two workers and reserves actors against other patron and group-shout work. Per-worker request tokens encode worker parity and expire by runtime epoch. `StateFor` only remembers that worker's current token: polling old tokens alone is not reliable once a worker is reused.
7. Patron controller owns preparation, travel, poses, backend admission, timeout and cleanup. Phase “starting” is not confirmed feeding. Its private backend reports accepted/started/completed/aborted. `Finish` stops only owned scenes/packages, cancels only its feeding request, releases owned holds and clears actor references.
8. Backend already publishes `MMEExtensions_BreastfeedingStarted` with Form source, Form drinker, String backend, Int requestID; completed/aborted have existing explicit contracts. The main controller currently listens to MME milking start but not this breastfeeding start event. A breastfeeding scene must not be mistaken for an ordinary MilkSelf start or depend on it firing the MME event.
9. Basic `MMESelfMilking.GetInvalidReason` checks loaded/alive/registration/fullness/nearby/already-milking, but is not a complete scene/ownership/combat/restraint gate. Add the shared preparation/social safety checks in the new NPC adapter; do not assume this validator alone is sufficient and do not change player/manual behavior incidentally.

## Implementation ownership and smallest safe integration

### MMEAutoRelief.psc — new Hidden/global helper

Own NPC-only probability, job episode/cookie validation, request records, diagnostics, fallback eligibility and cleanup. Reuse original MME membership/storage/calculations and `MMESelfMilking.StartCompatible`. No actor-array edits, native actor scanner, new quest, always-on timer, direct control locks or direct milk writes.

Per queued episode retain actor, episode generation, runtime epoch, chosen route, patron token, whether feeding has been confirmed, and whether fallback has been claimed. A bounded active list contains only this feature's pending requests. Existing auto queue owns game-time delay; helper must not duplicate it. Store/claim the episode before any external dispatch and mark fallback once before its call.

Decision sequence:
1. Revalidate the actual actor, extension/auto masters, current maid membership/current milk-capacity and local availability. Ordinary loss of fullness/unload/death/busy state is a gated cancel or bounded defer, not an alarm.
2. Player -> existing route unchanged. For NPCs, reject children/deleted/unconscious/sleeping/mounted/combat/foreign scene or restraint ownership and honor free-arm checks. Use shared social/preparation checks allowing ordinary furniture/basic idles, not the stricter standing-only animation gate. Do not interrupt quest dialogue, combat, another milking scene or an unrelated reservation.
3. If patron master/resources/capability are off/unavailable or slider0, use the ordinary safe compatible route; do not pay for a patron actor scan. Otherwise choose once, preserving endpoints without pointless RNG; retain that decision for the episode.
4. Patron choice dispatches through the existing worker/search/preparation/scene path. Never start MilkSelf while that request owns source or patron. No second scan in this adapter.
5. A rejected request (token0/no patron) can fall back only if the source is still full and safe and is not reserved by a manual/other request. An accepted request remains tracked until confirmed start or terminal outcome; it is not “milked” on acceptance.
6. Failed/cancelled before feeding -> at most one safe fallback, and only after owned encounter/backend cleanup is confirmed. Reduced fullness, combat, restraint/scene ownership, disabled auto or unavailable source cancels instead of forcing action. If feeding started and later aborts, do not immediately chain a second self-milking scene.

### MMEAlertsController.psc — existing scheduler/event owner

Integrate the helper only at the existing full-NPC scheduled deadline. Preserve player branch, existing due values, game-time registration and queue cancellation. Add/load/unload the typed automatic outcome and confirmed breastfeeding-start listeners through existing initialization/disable paths. Milking via original MME, other breastfeeding or manual routes clears the pending episode; cancel only this feature's still-searching offer if another route takes over. Do not cancel a confirmed owned breastfeeding scene in response to its own start notification.

Use existing `ScheduleNextUpdate` only for a bounded, pending-only recovery deadline if an outcome is lost; no new permanent OnUpdate loop. Service phase timeouts remain the service's authority. One conservative overall lease can detect an orphaned automatic request; it may request cancellation of the exact own token, wait briefly for release, then revalidate or cancel. Never force-clear a foreign actor lock or use timeout as permission to start another scene.

### Patron API/controller — additive correlation contract

Keep current `RequestPatronFeed`, manual/button/dialogue call signatures and authored mode0 unchanged. Add an automatic-only entry (proposed `RequestAutoPatronFeed(Actor maid, Int episode, Int epoch)`) forwarding to the same dispatcher with client context, not a new encounter implementation. Advertise additive API v2 through GetAPIVersion; old callers still work and older/mixed automatic components fall back safely with one useful compatibility alarm if enabled/expected.

The automatic origin stores the episode/epoch before preparation can yield. Emit one typed automatic status event on confirmed feeding and one terminal event after cleanup. Proposed payload: Form maid, Int episode, Int epoch, Int patronToken, String state, Bool feedingObserved, String reason. Emit terminal with saved local actor/token context after references/holds are released. Manual requests carry no automatic client context and do not receive automatic fallback.

The cookie is required because callbacks can arrive before the request call returns and workers can be reused. The adapter validates actor+episode+epoch+token before mutation, reconciles any early callback on return, and never resurrects a completed/cancelled episode. Duplicate/stale/wrong-worker/wrong-actor events are harmless gated skips. Clear automatic origin metadata on every new manual request and cleanup; never carry it into worker reuse. Public state polling can supplement the event, not replace durable callback correlation.

### MCM, notification and packaging

- `MMEAlertsMCM.psc`: one new int setting `autoSelfMilkingPatronChance`, default50 using missing-key initialization only; keep existing delay and other settings. Disabled controls follow existing auto/patron masters. Tooltip explains NPC-only attempt, fallback and default. Slider changes affect undecided future/deadline jobs, not active encounters; do not reroll or restart existing work.
- NPC-specific editable short notification avoids replacing the shared player pool or overwriting existing personal messages: proposed `capacity_full_relief` in FlavorNotifications and schema/authoring metadata. Retain generic capacity_half/player routes. Default52 chars; test actual rendered90 limit and a safe compact fallback for unusually long names or overlong configured output, without changing saved actor names or personal files.
- Update notification schema/inventory and exact-count tests to explicitly include the new entry while retaining existing26 contracts. Regenerate narration defaults/catalog, locale outputs and native catalog build through existing tooling; no new native API is needed.
- Add new helper to common compile/staging and isolated optional import/variant coverage. Keep the existing patron ESP/SEQ/bindings; no new record or FOMOD choice is required. Validate base and OStim paths; preserve SexLab/P+ and optional-mod absence behavior. Keep all temporary test helpers out of release archive.
- Update appropriate feature docs/dev changelog during implementation. AGENTS/README unchanged.

## Safety and lifecycle decisions

- One choice and at most one fallback per scheduled episode. No endless patron rerolls; the encounter retains only its existing bounded alternate-patron retry.
- If current milk falls below capacity, cancel pending relief. Do not “top her up” to justify a scene. Original MME remains the only milk/capacity authority.
- Special armor keeps existing compatible behavior. No forced stripping, item replacement, unlocking, or bypassing an active armor-owned sequence. An intentionally suppressed self-milk route is not a failed milk-removal alarm.
- Auto master off cancels this feature's queued/searching/preparing work only. Already-confirmed feeding finishes through its existing backend; no unrelated or manual encounter is cancelled. Existing patron/extension master shutdown still owns its own broader cleanup policy.
- Save/load: normal waiting deadlines preserve existing behavior. Runtime patron tokens are never resumed across epochs. Clear old automatic correlations; let the patron player's alias Recover release its own stale holds/backend. Do not assume controller/alias reload-event ordering. Any one-time recovery/fallback must wait for safe ownership release and must not reroll a consumed decision or duplicate a scene. Conservatively cancel interrupted active attempts rather than resurrect them if their state cannot be verified. No new save/reset required.
- At the deadline, an open menu or UI-owned action must not launch a new scene. Use existing shared menu gates; no new Magelight hard dependency. A bounded defer can retain the decided episode, without re-rolling, until safe; otherwise cancel with a reason.
- No player patron, auto-agreement, new AI dialogue, narration or player-control behavior in this feature. This follows the existing button's NPC-only path. Separate AI-invitation draft is outside scope.

## Papyrus footprints and smoke alarms

New prefix `[MME Auto Relief]`, routed through `MMELog.MasterDiagnostic`, not verbose-only. At sparse boundaries log actor name/reference, episode/epoch, full-crossing and due time, current milk/capacity, configured chance/draw/selected route, API availability, returned patron token, confirmed start, failure reason, fallback claim/result and cleanup. Existing patron traces supply patron search, selected partner, scene/phase and ownership detail. Avoid per-frame/callback spam and duplicate the same skip only once per episode/reason. Logging on/off must never change choices/state.

Ungated, deduplicated alarms: expected-enabled missing core/bindings or incompatible mixed API; impossible current episode transition; invalid authoritative capacity for a confirmed maid; lost current request/cleanup lease; validated compatible dispatch unexpectedly rejected. Include operation/actor/episode/token/epoch/reason. Disabled optional features, no patrons, chance misses, ordinary busy/sitting/unloaded actors, refusals and stale callbacks are not alarms. Original MME handling/suppression is normal. Register/unregister handlers symmetrically and release only our records/ownership.

## Verification before shipping

Execute production functions with engine doubles (not just string-presence checks):
- Players and half-full crossings unchanged; no first-observation false episode. NPC full -> one deadline. Delay0 minimum and24 bound retained.
- Chances0/5/50/95/100, exact endpoints and boundary draws; absent/invalid config bounded; feature off or unavailable avoids RNG/search. One roll despite repeated due/update callbacks, save/recovery or slider changes.
- Patron available -> same automatic partner selection and authored mode0 as button; current actor retained. Two workers, simultaneous NPC jobs, workers busy/reused, manual/group-shout reservation collision.
- Queued is not started. Failure before return, early/duplicate/out-of-order callback, wrong actor/token/parity/episode/epoch and old-save callback cannot start fallback or clear another episode.
- Confirmed MME/self/breastfeeding start, completion and abort; milk drops below full; success already occurred before outcome arrives. No self-milk while seeking/approaching/feeding/cleanup. One fallback only, no fallback after confirmed feeding or while backend cancellation still owns actor.
- Combat, sleep, mount, restraints, quest dialogue/other scene, unloaded/deleted/dead source; existing seated/drinking preparation retained; ordinary no-patron safe fallback; special armor delegates without stripping or false success claims.
- Auto/patron/extension toggles mid-delay and mid-encounter; only own jobs cancelled. Menu deferral and bounded expiry. Load before due, load mid-offer, load after start, service-recovery order and unknown old token all end safely with no persistent actor-list leak.
- Actual MMELog gate: master off -> zero normal new traces; master on/verbose off -> all required boundaries; repeated genuine failure -> one alarm; enabling logs never consumes random draws or changes state.
- MCM default50/range0–100/step5 and migration preserves settings/deadlines; new notification default52/expanded90, long-name fallback, locale/token integrity, explicit personal overrides and original player pool retained.

Compile all changed scripts/consumers and base/optional variants, regenerate catalog/native defaults/locales, rebuild full package, and verify exact source/PEX/DLL/notification payload matching, FOMOD source existence and CRC. Preserve concurrent unrelated source/generated changes when staging.

Authorized later live acceptance: start from a verified existing save, install correct winning files before launching, use native nearby lookup to resolve/validate actual NPC references (never guess), preinstall guarded helper before startup, and snapshot settings/personal data/original save hashes. Test 0% self,100% patron with eligible partner,100% with no patron, default50 logged choice, one interruption, original-MME pre-emption, disabled setting and master logging off. Observe approach/feeding/cleanup and no duplicate action; confirm controlled source is the NPC, not player. Check MCM slider physically. Retain useful logs/screens and remove probes; close game and restore settings/no-save changes. If live controls or startup are blocked, report exact missing coverage instead of treating automated checks as a live pass.

## Baseline evidence and concurrency

Read original installed MilkQUEST and storage conventions, current MMEAlertsController/MMESelfMilking/VoiceControls/ReactionAnimation, Patron API/coordinator/controller/feeding alias, roster button, shared actor preparation/animation safety, breastfeeding publication, MCM, notification/schema/catalog generator and installer/build boundaries. Offline Papyrus reference verifies ModEvent typed payloads, registration and RNG signatures; new automatic API/event names above are proposed additions, not claims that they exist today.

Baseline run:15 auto-self-milking contracts passed;17 patron-preparation tests passed;1 deliberate helper-exclusion test passed;11-page MCM ownership/buffer checks passed (Milk Drinking52 slots, so one added slider has room). These are baseline contracts/harnesses, not proof of the unimplemented feature or runtime performance.

Concurrent MCM/shout/movement/armor-introduction/localization edits and the separate SkyrimNet patron-invitation draft already exist. Re-read HEAD/diffs before implementation; do not overwrite or absorb them. Patron controller is clean at this snapshot but its area has recent agent work. Add only the small origin/outcome hooks; keep scene timings, player travel, dialogue lines, mode1 policy and AI work untouched.

**Verdict:** feasible with a small NPC adapter and narrow scheduler/patron hooks. Important design facts are original-MME pre-emption and attempt-versus-success odds; neither requires overriding original MME. No gameplay change made by this document.


## Implementation and live verification — 2026-11-21

Implemented `MMEAutoRelief.psc`, the one MCM slider, additive patron API v2 origin/outcome hooks, existing controller scheduling and editable NPC full message. Original MME scripts and player relief behavior are unchanged. The helper has no independent update registration.

13 routing/integration checks and 17 patron preparation checks pass. Live test used the existing Bannered Mare save, verified Hulda and Sinmir references, chance100 and the normal one-hour delay advanced through Skyrim’s Wait menu. Hulda approached Sinmir, completed authored dialogue and OStim feeding; milk4->0. Confirmed start was18:43:36; terminal/cleanup18:44:11. Final due0, phase0, token0; no second relief scene or new relief alarms.

The first successful feeding exposed a missing existing-save outcome registration. Added listener recovery to native load in both standard/generated OStim-only controllers, compiled both, restarted and repeated successfully. An earlier independent Skyrim.Net feeding correctly cancelled a pending delay; temporarily disabled full narration for isolation.

Skyrim closed, original settings restored byte-for-byte, temporary helper removed. All220 original save files retain their hashes. Other installed-mod startup warnings remain; no new feature failure in the passing run. Live SexLab and forced-failure routes were not exercised; failure routing was covered by the production-function harness. The100% setting was set through the guarded test API, not by interacting with the slider.
