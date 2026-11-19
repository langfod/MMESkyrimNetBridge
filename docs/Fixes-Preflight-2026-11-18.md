# Fixes preflight — 2026-11-18

- Status: implemented and focused live-tested. Native/package builds, migration and lifecycle regressions pass. Runtime evidence and limits below.
- Evidence: trap-pending/live/result.json and MovementCatalog/package-build.log in the shared workspace; prior production-source sound migration reproduction.

## Sound settings

- Confirmed: saved high-tier Off/zero-volume settings are bypassed by absent full-capacity keys, which default to audible sounds.
- Owner: MMEMovementSounds.psc; MMEAlertsMCM.psc displays stable sound IDs.
- Fix: migrate customized legacy walk/run/sprint routes 2/5/3 into missing full routes 6/7/8. Preserve explicit new-tier settings. Distinguish missing keys from zero; keep intended defaults for fresh settings.
- Footprints: master-Papyrus gated, once per migration; route, inherited key and reason. No new script or poller.
- Alarms: invalid catalog/playback prerequisites only; ungated and deduplicated. Normal missing legacy keys are not errors.
- Verify: old mute, zero volume, custom IDs, explicit full-tier choices, fresh defaults and repeated reloads; player/NPC transitions. Listening and live MCM acceptance remain outstanding.
- Trap sound: three random voice handles were logged per ten-second hold. Audible cadence and volume still need listening; do not rewrite working cadence without evidence.

## AP worm test chest

- Confirmed: shared ownership guard rejects the exact Alternate Perspective fixture before its QuickStart/developer exception.
- Owner: include/MimicSafety.h and MMEChestEventPool.psc. No new script.
- Fix: narrowly allow intended fixture ownership/location exceptions when its test hook is enabled. Preserve missing/deleted/type/script/quest/alias/key/actor safety checks. Missing AP remains optional.
- Footprints: master-Papyrus gated exact eligibility reason, actor and reference; expose useful native rejection reasons to Papyrus.
- Alarms: genuine broken prerequisites only, ungated/deduplicated. Ordinary safety rejection is not an error.
- Verify: exact fixture with hook on/off; ordinary owned chest still rejected; missing AP; remaining safety exclusions; one worm encounter and cleanup.

## Exhaustion behavior and reusable API

- Confirmed: IDLE records resolve, but the winning generated MMETraps behavior lacks exhaustion events. Clip discovery alone does not establish event registration; cache corruption is not proven.
- Fix: trace FNIS input through generated custom graph and MO2 winner. Repair only the owned module pipeline; verify all eight events while preserving existing trap events.
- New script: Source/Scripts/MMEExhaustion.psc. Presentation-only service; public wrappers in MMEExtensionsAPI.psc; reuse MMEAlertsController scheduling, no permanent poller.
- Contract: start/cancel/status, default ten seconds, random front/back 50/50 or explicit pose. Standalone owns its lock; caller-owned mode never releases another owner's lock or movement controls.
- Safety: per-actor request tokens, bounded active state, stale cancellation and load/interruption cleanup. Missing optional resources reject safely.
- Trap integration: existing maids exhaust; new maids use their separate reaction, never both. Do not change milk calculations, slots or conversion.
- Footprints: master-Papyrus gated actor/request, event/IDLE, PlayIdle result, owner, deadline and cleanup reason.
- Alarms: separate missing record from rejected playback, ungated and deduplicated.
- Verify: both poses, ten-second release, concurrent actors, cancellation, stale requests, load/death interruption, borrowed ownership and missing assets; then mimic and worm acceptance.

## Boundaries and acceptance

- Build affected native/Papyrus variants, focused production-path regressions and package validation before installation.
- Install a coherent DLL/scripts/catalog/plugin set only when requested; current installed test overlay predates movement catalog work.
- Existing quit-time skeleton crash remains separate: no demonstrated trap cause, no speculative fix.
- No README/AGENTS edits. No new MCM options in this fix scope. Implementation and test results follow below.

## Implementation and runtime result

- Sound migration: live legacy Off/zero values inherited by all three full routes; reload preserved values. Fresh/default and explicit-new-key behavior covered by production-path regressions.
- Behavior cause: the authored actor module had not been refreshed for the two new events. FNIS authoring regenerated all eight; Nemesis master now references FNIS_MMETraps_Behavior.hkx. The old unused Nemesis_MMETraps file is not the active module.
- Standalone exhaustion: both IDLEs accepted; bounded holds and ownership cleanup confirmed. Nominal ten-second requests took roughly 12–14 seconds to finish in the busy live Papyrus scheduler; this is not a frame-exact timer. Camera framing did not support a detailed floor-pose alignment assessment.
- Live handoff race found and fixed: trap update must wait until ExhaustionRequest is published before treating inactive service state as completed. Two production-path regressions added; fresh-process worm repeat passed.
- Mimic new maid: paired capture/ten-second hold/release, Lactacid 10, repeated voices, exclusive new-maid reaction and clean ownership release confirmed.
- Worm existing maid: exact AP fixture accepted on completed-start save; capture/release, 4 milk drained, Lactacid 10, three voice handles, borrowed exhaustion request and subsequent ownership/API cleanup confirmed.
- AP limitation: active runtime quest aliases remain protected. A fresh AP save with that chest aliased is deliberately rejected; this fix does not promise every AP quest state is eligible.
- Audio: valid repeated playback handles and packaged audio verified; listening quality remains unverified.
- Runtime limits: followers, broad locations, detailed pose alignment and live OStim playback not covered. OStim compiled/source manifests passed.
- No gameplay crash observed. Pre-existing +0199FC3 / read 0x1F8 / skeleton.nif shutdown crash recurred; no new trap attribution established.
- Original 202 save files and settings verified unchanged; game closed, temporary unattached helper removed. Installed in existing test overlay, retaining standard MME backend.
- Evidence: shared workspace fixes-20261118/Papyrus-first-pass.log, Papyrus-final.log, MMEExtensions.log, package.log, native.log, ostim-check.log and cleanup.json.
