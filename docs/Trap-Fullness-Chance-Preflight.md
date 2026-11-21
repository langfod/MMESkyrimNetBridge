# Milk fullness trap chance bonus — preflight

2026-11-20. Implemented and source/package verification passed; no deployment. Reviewed main at 4f856db. Existing prompt/generated compatibility work is unrelated and must be preserved.

## Player behavior

One Traps-page slider: **Milk Fullness Chance Bonus**, 0–100%, steps of 5%, default 100%. Zero disables only the bonus. Tooltip: “Milk-rich Milk Maids attract more trap attention. At 100%, a half-full victim receives 1.5 times the normal chance and a full victim receives twice the chance. Set 0% for normal odds. Applies to the selected victim; cooldowns and restrictions still apply.” If mimics are excluded, explicitly state that in this tooltip.

Final chance = clamp(base chance × (1 + clamp(victim milk / victim capacity, 0, 1) × slider / 100), 0, 100).

Only a currently valid original-MME Milk Maid receives a bonus. Non-maids, empty maids and disabled bonus retain base odds. Invalid/missing milk or capacity retains base odds. Overflow caps at full. A zero base remains zero; an already-guaranteed roll remains guaranteed. Read current values once when the actual victim is selected, before trap effects/conversion/drinking change milk. No preference toward maids during victim selection. Existing first-player/developer guarantees remain explicit bypasses.

## Scope and design decision

Recommended: apply once to every ordinary randomized chest-event admission, covering armor/hidden attachments, existing-maid curse surges, milk drink and worm outcomes, plus legacy boss outcome rolls. New-maid conversion targets are non-maids and receive no bonus. This is an encounter-frequency setting, not an effect intensity, conversion probability, escape difficulty, narration or vendor modifier.

Resolved scope (recommended option accepted for implementation): mimic placement is rolled on cell load before there is a victim; once a mimic exists, an eligible opener is attacked without another probability roll. Recommend leaving both placement and activation unchanged in v1. Adding an activation roll would make some already-present mimics decline to attack and would reduce ordinary encounter frequency unless placement is redesigned. Do not silently use player/nearest-maid fullness as a substitute for the eventual victim. Do not add a second roll as an implementation shortcut.

Normal categories remain equally likely before applying their actual victim's bonus; successful encounters can consequently favor categories with fuller victims. This follows the requested attraction behavior. Choose/retain the outcome and actor once; never boost one actor and then retarget another. If the chosen actor becomes ineligible, use existing safe failure cleanup rather than substitute/re-roll.

## Inspected owners and implementation plan

- MMEChestEventPool.psc currently performs one fixed admission roll, then equal category selection; prepares separate target candidates. Move final category/victim selection before that one roll and carry the exact prepared result through dispatch. Preserve shared cooldown, resolved chest state, pending token/session and first bonus.
- MMEArmorTrapPool.psc Dispatch currently selects among seven eligible armor outcomes and independently chooses actors. Separate preparation from application, retaining outcome and wearer for the admission calculation. Do not re-select during dispatch. Keep equal armor outcome selection, region gates, exact-item ownership and resource checks.
- MMEChestArmorTrap.psc legacy regional/general rolls: prepare the actual wearer before computing each existing chance; no additional bonus in pool-selected handoff.
- MMEDungeonChestConversion.psc already selects conversion/surge victim before its boss roll. Add helper only when not pool-selected.
- MMEChestMilkTrap.psc: use its actual drinker for legacy boss chance; pool-selected route must not roll or multiply a second time.
- Worm uses the normal pool victim; no extra roll in StartCreature/Begin.
- MMEMimicPlacement.psc / MMEDungeonSurprise.psc: no edits under recommended scope.
- New MMETrapChance.psc owns bounded calculation and actor-fullness validation only. Reuse MMEArmorScript.IsValidMilkMaid and original MME storage/getter conventions. Avoid the idle-safety cache: combat/scene safety and stale display state must not make a milk amount unavailable to this calculation. No new actor scan, timer, polling, native DLL or persistent per-actor history.
- MMEAlertsMCM.psc owns slider initialization/missing-key migration, draw, help, 0–100 clamp and 5% step. Place near Overall Normal Chest Chance. Single new JSON setting trapMilkFullnessBonusPercent; existing save gets default without resetting settings/arrays/history. No new save required. Existing resolved chests/mimic placements stay resolved.
- Add helper to base package compile/staging lists and any optional self-contained script sets that need it. Localize new labels/help through current inventory/manual language workflow. No ESP record changes expected. Update dev changelog after implementation; README/AGENTS unchanged.

## Regression controls

Master-gated footprint [MME Trap Chance]: route/chest, actual actor, maid membership, milk/capacity, configured strength, base/final chance, roll/result and explicit bypass/fallback. One admission footprint, not per frame. Retain current pool eligibility/selection/result/cleanup traces. No new narration or popups.

Ungated deduplicated alarm: valid maid with unusable milk/capacity, or broken prepared actor/outcome handoff. Include actor, route and reason; fall back to base chance for invalid fullness, fail safely for broken handoff. Non-maid/zero setting/ordinary missed roll are normal, not alarms. No alarms for expected missing optional creature resources beyond existing guards.

Script ownership as above. Native/per-frame controls: NA. Original milk writes/array migration: NA. No deployment during preflight.

## Verification for implementation

Production calculation matrix: fullness 0/25/50/100/overflow; strengths 0/5/50/100; base 0/10/60/100; maids vs non-maids; absent/zero/negative capacity and missing milk. Use floating roll or equivalent precision so 5% strength increments are not prematurely lost to integer rounding.

Production pool/dispatch tests: chosen actor equals bonus actor and final affected actor; heterogeneous allies; category/armor eligibility; only one bonus/roll; pool-to-boss bypass; stale target safe failure; zero slider preserves base probabilities; first bonus/developer fixtures; cooldown/one-shot/pending cleanup. Mimic tests must confirm unchanged placement/activation under recommended scope. Existing category equal selection is before the bonus, not after successful outcomes are counted.

MCM tests: visible caption/help/default/range/step, migration preserves saved values, page has room. Compile helper and all changed consumers, rebuild base/optional variants, validate archive and localization. Later authorized playtest: non-maid/base vs half/full maid with trace, one NPC victim, zero slider, relevant boss/worm/armor routes. No live test/install part of this preflight.

Baseline checks: test_chest_event_pool.py 17 pass; test_mimic_safety.py 10 pass. test_mimic_replacement.py 2 pass/1 harness error: StopMilkingAudio production path references MMETrapMilking absent from the test namespace (NameError). This failure predates any feature edits; update that harness during implementation verification, preserving production behavior.

## Readiness

Implemented ordinary/boss chest bonus with mimics unchanged. 24 production-path calculation, master logging, alarm deduplication, retained victim/pool and slider tests pass. Core/optional compilation, full package/FOMOD/CRC checks and dedicated source/PEX archive matching passed. Baseline stale mimic/shared storage test harnesses were corrected without changing those gameplay owners. No installation or game input.
