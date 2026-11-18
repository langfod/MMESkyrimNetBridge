# Dungeon Surprises

## Current implementation

- Optional paired mimic/worm entry, ten-second base hold, and release. Entry and release add animation time. Missing graph events abort at bounded deadlines instead of waiting indefinitely.
- QTE defaults OFF. When enabled, the player can tap the configurable Escape Button five times for early release. Default key W; MCM supports keyboard/mouse/gamepad binding and conflict warnings. Followers release automatically. VR input remains unverified.
- Early escape stops further milk removal; normal ten-second hold drains remaining current milk through MME storage setters. New milk generated between ticks is included. Neither route adds milk bottles: the creature consumed it.
- Trap Milk Effects defaults ON. After confirmed release, registered Milk Maids receive Lactacid10 through the original storage API. If milk was actually removed, the adapter records personal TimesMilked and calls MME MaidLevelCheck, CurrentSize and PostMilk for scaling/progression/buffs. It does not start a competing MilkingCycle, grant synthetic bottles or rewrite global mastery/economy calculations. This is a bounded custom-animation adapter, not full Mode4 session equivalence.
- New maid creation defaults ON but also requires the existing Milk Maid Curse master, active Extensions and registry capacity. Original AssignSlotMaid owns registration; the authoritative postcondition is checked. Full registry skips creation; no resizing, eviction or automatic mastery increases. Newly registered actors receive Lactacid10 only on confirmed release; no milk quantity is invented for their initial hold.
- Interrupted encounters restore owned controls/marker/animation state and receive no completion effects/text. Partial resource removal and already-completed registration are not rolled back. Disabling encounter toggles stops new starts; an already-started animation can finish. Live milk/creation toggles prevent subsequent effect writes.
- Existing attached MMEDungeonSurprise keeps its ObjectReference base and zero-argument CleanUp entry point for saved/compiled callers.
- One encounter at a time. Own positioning markers and unique per-reference actor ownership; no TNTR shared controller, global package clearing, QTE quest or widget. Save-load and unload abort cleanup included.

## Existing chest rules

- Normal chests retain the shared one-roll category pool, cooldown and per-reference one-shot protection. Armor, Curse, Milk Drink and Worm remain equal eligible families. Boss routing is unchanged.
- Normal mimics keep a separate opening-time chance, restricted to the matching Ruins_LargeChest model. These existing normal-pool encounters remain opening-time animations; generic wooden-chest replacement/distribution is not implemented. Existing first-time bonus and failed-start protections remain.
- Developer + Dungeon Surprises installs a replacement only for Pinemoon reference02B000:Skyrim.esm. Its loot-bearing mimic container handles one direct encounter, then opens its own inventory. It does not route ordinary boss chests through the normal event pool.

## Text and optional narration

- Editable stubs: SKSE/Plugins/StorageUtilData/MMEAlerts/DungeonTraps.json. Six event routes distinguish begin, confirmed new registration and confirmed release for each creature. One conservative stub per route is supplied; five authored variants were not added in this implementation.
- Notifications and Skyrim.Net narration have separate MCM toggles. Narration is optional and generation never controls release. No completion feedback on animation timeout/abort.
- _authoring is reader/Codex metadata only, including a single short willing-participation premise. It is not automatically appended to dialogue. No consent explanation is spoken by the supplied stubs.
- This dedicated stub file is not yet exposed in the Magelight editor or translated as encounter prose. MCM controls are localized in Russian and Chinese. Missing/invalid text falls back safely; malformed configuration reports a deduplicated failure.

## Installation and verification

- Resource option contains two activators and six namespaced actor IDLE records; no TNTR/BOS/OIF runtime master or scripts. FNIS actor list: meshes/actors/character/animations/MMETraps/FNIS_MMETraps_List.txt. Actor event names are isolated from an independently installed TNTR.
- Regenerate actor behaviors using a compatible FNIS-list generator after installation. Merely copying the assets is insufficient; OAR alone does not register these events. Generator and VR compatibility require actual runtime verification.
- Compile/package and mocked production-logic tests are build checks, not evidence of in-game motion. Positioning, synchronization, generated behavior events, follower movement, save/load recovery and Skyrim.Net delivery require a game test.
- Current work is not installed automatically. The earlier installed test mod still has the old creature-only implementation until explicitly updated.


## Developer Alternate Perspective chest

- Existing Dev Quick Start installer choice enables this hook; no new installer option or required AP master.
- Requires enabled AlternatePerspective.esp and optional Dungeon Surprises component. Exact placed chest317E7D (base2C1D12), not every chest of its type.
- Opening the chest, then closing its loot window, guarantees a worm entry. Fixed items and AP behavior remain unchanged. Main Extensions and Worm toggles are respected; this developer test bypasses ordinary chance/cooldown/history only for this reference.
- One accepted start per test. For another opening call MMEDevQuickStart.ResetMimicTest(); it refuses while an encounter is active. Native thirty-second opening debounce remains.
- Master Papyrus Logging reports readiness/skips/start/reset with [MME Dev Mimic]. Missing selected resources produce a deduplicated alarm. Entry accepted is not proof of loop/release; check [MME Dungeon Trap] phases.

### Normal Quick Start and Alternate Perspective
- With normal Quick Start enabled and AlternatePerspective.esp loaded, starter chest317E7D uses the normal event pool, including chance, eligibility, once-per-chest and shared cooldown.
- Developer Quick Start takes precedence and keeps its guaranteed worm test. Neither choice requires Alternate Perspective; absence safely skips the integration.

### Updated test targets
- Developer Quick Start: AP starter chest317E7D forces a worm; legacy callable names retained. Separate worm latch allows testing saves that already used the former mimic hook.
- Separate Pinemoon test plugin: actual starting-area boss chest02B000 forces a mimic through an explicit test-only exception. Ordinary boss chests remain unchanged; one-shot/cooldown/toggles remain respected.

## Loot-bearing developer mimic replacement
- Developer + Dungeon Surprises installs the exact Pinemoon02B000 replacement plugin. Its new container copies original boss loot; the placed reference stays the same. The mimic is visible before activation and remains lootable after one encounter. AP developer test remains worm-only.
- Normal mimic rolls now require the matching Ruins_LargeChest model; small wooden chests do not turn into large metal chests. Mimic encounters align to the chest rather than spawning at the actor.
- Owned MMETraps creature meshes use ANIM_STATIC collision, not damaging TRAP collision. Original TNTR meshes/scripts are unchanged. Native crash stability needs runtime verification.
- Worm and mimic holds reuse original MME MilkSound plus the bundled, toggle/volume-controlled vocal pool. No SexLab voice dependency.

## Pinemoon runtime verification — 2026-11-17
- Final saved-game test: visible replacement before opening; direct Search starts one mimic; ten-second hold, original MilkSound and bundled vocal instances accepted, new maid/Lactacid10, owned cleanup.
- Exact inventory snapshot unchanged; normal loot menu opens afterward. Exit position restored near original and movement verified. No Papyrus errors after activation; no gameplay CTD over more than60 seconds after cleanup.
- Shutdown still crashes at SkyrimSE.exe+0199FC3 with skeleton.nif/ActorFF000D2A, matching earlier shutdown logs. Different from the prior gameplay trap-listener crash; global stability is not proven.
- Sound playback was logged, not audibly reviewed. Worm shared audio/collision changes not live-retested in this pass. Existing-producer drain/QTE/followers/interruption remain untested. Original user save was not overwritten.

## Shared mimic heading fix — 2026-11-17
- Bytecode proved local `z` references were compiled as ObjectReference.Z property reads. Thus the original marker offset incorrectly used chest elevation as the trigonometric angle. Renamed to mimicHeadingDegrees in gameplay math and diagnostics; common/OStim disassembly confirms correct local reads. This fixes shared mimic math, not only Pinemoon.
- Removed the experimental180-degree Pinemoon rotation: placed chest keeps original coordinates/heading. Offset remains original0,-60,-10.
- Master-gated snapshots at positioned/entry/loop/mid-hold include chest, marker, actor heading/position/scale, local actor offset, and pelvis/mouth nodes. Four bounded snapshots, no new polling.
- Compiles, bytecode checks and regressions pass. Corrected heading has not yet been visually retested in-game. Prior candidate screenshots must not be treated as proof of this fix.

## Mimic placement and recovery

- Eligible audited large-chest references roll once when their cell loads; developer mode uses 100%.
- Runtime aliases, attached scripts, ownership and quest inventory prevent placement. Keyed chests are excluded; lockpick-only chests retain their lock.
- A temporary empty mimic hides the original chest. Its inventory stays untouched; release or recovery restores the original reference and propagates unlocking.
- Restore Mimic Chests on the Traps page disables new placement and waits for an active encounter to finish before restoring tracked chests.
- First-time bonus reserves one eligible mimic and is consumed only after accepted player entry. Results persist across dungeon resets until a future migration explicitly changes that policy.
- Developer Pinemoon list includes both 02B000 and locked 0C89C5, without an ESP override of either chest. AP remains worm-only.
- Narration, notifications, milking audio and worm rules are unchanged by this pass.
