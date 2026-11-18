# Trap dependency research — 2026-11-17

## Scope and evidence

- Research only. No gameplay scripts, installed files, profile, package or game changed.
- Reviewed original MME source in `Reference mods/Milk Mod Economy Original/scripts/source`, current Extensions `Source/MMECompatibilityOverrides/MilkQUEST.psc`, TNTR sources in the disabled reference mod, O.S.H.I.T scripts and prior record exports, Dang Its Mimic swap INI and prior placed-record exports, Extensions animation/text helpers.
- Runtime VFS checked through houseCARL: MilkQUEST.pex winner is MME Extensions - Development; MME_Storage.pex winner is Milk-Mod-Economy-Scripts-20220522.7z. TNTR BakaTrapTriggerBox.pex and its FNIS actor list are absent from active VFS.
- Prior record evidence: build/diagnostics/trap-preflight/{tntr-records,tntr-support,oshit-records,bos-placement,worm-placement,sequence-idles}.jsonl. Previous MME storage decompilation remains under storage-decompiled.
- Latest requirement: QTE default OFF. Earlier default-on research notes are superseded.

## Original MME versus Extensions

- Original MilkQUEST Milking and MilkingToContainer both delegate MilkingCycle. Mode 4 is documented for external mods. It skips several animation/faction operations but still performs a full session, dependency checks, stage spells, arousal/expression/resource/progression/inventory work and completion events. It is not a resource-only or ten-second API.
- Original cycle loop runs while milk remains and BeingMilkedPassive exists, subject to pain/other conditions. Milking_Duration controls individual stages, not the entire caller-owned encounter. Default stage duration is five seconds. Emptying all milk within exactly ten seconds is not guaranteed by an ordinary call.
- The cycle uses latent waits and may still have in-flight local state after a stop request. Its cleanup can remove spells, alter equipment or actor state and resume DHLP. An adapter cannot assume removing the passive means all cleanup has finished immediately.
- Existing MMESelfMilking facade dispatches the MilkSelf spell. It does not offer an independent custom-animation resource session. MMEMilkingSource is metadata/diagnostics, not extraction.
- Nonmaid session fallback can simulate a small quantity of milk; this does not establish maid registration or first lactation. Conversion success must be verified separately before selecting first-production text.
- Original AssignSlot (953-989) increments before indexing and can read index20 of a20-entry array. Extensions AssignSlot (1017 onward) already fixes that. Do not replace it with original source.
- Maid registry is20 entries, player reserved at0. Mastery unlocks available NPC slots via Milklvl0fix, but increasing mastery does not resize arrays and also affects progression/economy. Full registry must refuse new registration, not evict existing actors.
- Winning storage decompilation shows setLactacidCurrent clamps negatives, not upper values. Accepting10 is distinct from each actor's reported maximum; do not globally rewrite original maximum calculations.

## TNTR sequence and dependencies

- Mimic paired entry uses TriggerVoreStart plus MimicVoreStart, waits for TransVoreStart, then MimicVoreLoop. Release FailVore uses TransVoreLooptoFail plus MimicVoreEndFail and waits for TransVoreEndFail.
- Worm paired entry uses Trigger02 plus DeathWormVoreStart, waits for Trans02, then DeathWormVoreLoop. Release FailVore uses Trigger02Spit plus DeathWormVoreFail and waits for Trans02Spit.
- Function names alone do not establish visual content. Actual actor/creature synchronization and appearance remain untested.
- Do not use the worm FireVoreTrap branch as a generic entry: it contains an actor.kill call. Other progress branches can change equipment/morphs or advance further stages. Stock FailVore is release, not an application failure.
- Reusing whole original startup functions also inherits controller, marker, heel-transform, joint-fix, audio, package and QTE dependencies. Simply overriding FireQTE cannot address latent waits or startup side effects.
- Stock WaitForAnimationEvent has no timeout parameter. Proposed sequence owner needs bounded event-driven transitions and one cleanup path; a watchdog must not allow an abandoned original latent stack to resume later and reclaim the actor.
- Mimic uses linked positioning/dispense markers and a trigger; worm similarly uses position/exit markers and a trigger. Stock controller has shared marker/state. Own each encounter's references and avoid simultaneous stock controller sessions.
- NPC controller cleanup calls ActorUtil.ClearPackageOverride; this can remove another mod's package override. Remove only the package owned by this feature.
- Actor files and behavior registration are required in addition to creature meshes. The currently installed optional resource module includes only object assets. OAR alone does not register these actor animation events.

## QTE correction and design

- TNTR has TWO systems. BakaTrapTriggerBox's bar mode listens to mapped Forward or DPAD_UP, advances through key events and checks once per second.
- Text mode uses TNTRControllerScript.StartQTEText and BakaTrapQTE; that script registers four custom MCM direction keys plus gamepad keys. Earlier claims that all TNTR QTE input was fixed were incomplete.
- Text mode uses a shared quest/widget and a0.01-second latent wait loop during the challenge. Do not reproduce this polling loop for a simple single-button escape.
- Both original QTE outcomes call trap functions: successful escape calls FailVore; failure calls SuccessVore and progresses. Original Abort resets trigger only; its trap cleanup is explicitly unfinished.
- Recommended feature setting: one configurable Escape Button, QTE OFF by default, read once per encounter. Bind only during the active player challenge; release registrations on every exit. NPCs use timed release. Missing mapping/widget falls back to timed release. VR delivery and visibility require runtime testing.
- Latest ten-second base is HOLD time; entry/release add duration. Define QTE success as early release and no success as ordinary timed completion, with no implicit original failure escalation.

## Reference mods

- Dang Its Mimic is a BOS placement reference. Its INI swaps selected references to TNTR0008E0 with rotation and50percent chance. Pinemoon reference is0C89C5:Skyrim.esm. Its ESP supplies the linked position/dispense/trigger assembly. It supplies no separate QTE script.
- BOS swaps are initialization-time distribution, not a substitute for an opening-time MCM roll. Keep the original container authoritative for loot in our opening-time design.
- O.S.H.I.T supplies TNTR-based record overrides and extensive world placement. Its included scripts are NudeSpellScript.pex and TrapRollingStoneScriptlyMove.pex/source, not a separate mimic/worm QTE controller.
- Earlier record comparison found its mimic override missing three newer TNTR idle properties. Treat it as a placement/reference example, not an authoritative current sequence template. Avoid importing its broad world edits.
- Existing Pinemoon test plugin is an opening-time guarantee for one reference; it is not a permanent BOS replacement or proof of paired capture.

## Text and ownership

- Existing MMEFlavorText/MMETextPool handle notification pools; MMENarrationText and generated defaults handle narration templates. SkyrimNet calls belong in the optional integration facade.
- Supplied combined JSON is a draft schema, not a drop-in runtime format: existing narration uses dedicated files/routes and notification pools have their own loader. New routes also need generator/presentation/editor registration and localization work.
- _authoring remains descriptive metadata unless explicitly wired. Do not append it automatically to runtime prompts. Keep agreed adult willing-participation premise one short metadata line; ordinary dialogue need not explain it.
- Beginning/completion text must reflect confirmed outcomes. Never emit first-production or successful completion on failed registration/aborted animation. Narration must not gate release or change gameplay state.
- Candidate owner MMETNTRSequence.psc handles bounded lifecycle; MMETNTRTimedTrigger.psc is only needed if retaining compatible original trigger handoff. MMEAlertsMCM owns settings. A dedicated MME trap integration facade would isolate MME session lifecycle if required; exact API must be decided after isolation review, not invented.
- Preserve cooperative MMEAnimationSafety ownership; existing helper uses StorageUtil write/read and is not a proven atomic cross-stack mutex. Also serialize dispatch and revalidate ownership before every transition.

## Regression controls and remaining gates

- Gated traces: actor, category, eligibility, session token, animation phase, QTE mode/result, MME dispatch/completion, release and cleanup skips.
- Ungated rate-limited alarms: missing required records/behavior, failed registration/dispatch, animation deadline, lost ownership and cleanup failure.
- No global polling. Use event-driven phases and single-update deadlines. Serialize encounters initially because reference controller/widget state is shared.
- Implementation gates: choose isolated MME lifecycle, verify actor behavior registration and linked assembly, compile against real framework source, test save/load/unload, test follower cleanup and input unregister. Preserve original chest loot and existing pool/cooldown/one-shot protections.
- Research confirms feasibility, not runtime success. No animation, VR or recovery test performed. No new runtime APIs or records were authored.
