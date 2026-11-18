# Fixes preflight — 2026-11-18

- Status: planning only. Previous sound implementation is a baseline, not a completed fix.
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
- No README/AGENTS edits. No new MCM options in this fix scope. No gameplay implementation or installation in this preflight.
