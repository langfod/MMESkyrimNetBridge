# Milk fullness trap chance bonus

Traps > Normal Chest Event Pool > **Milk Fullness Chance Bonus** adjusts how strongly a selected Milk Maid’s fullness increases chest-trap odds. Range 0–100%, steps 5%, default 100%. Zero disables the bonus, not traps.

| Victim fullness | Strength 0% | Strength 50% | Strength 100% |
| --- | --- | --- | --- |
| Empty / not a Milk Maid | ×1 | ×1 | ×1 |
| Half full | ×1 | ×1.25 | ×1.5 |
| Full / overflowing | ×1 | ×1.5 | ×2 |

A base 10% chance becomes 15% for a half-full maid or 20% for a full maid at maximum strength. Final chance caps at 100%; zero base remains zero. Uses original MME milk/current capacity, before effects change either. NPCs use their own fullness. It does not change targeting preference, trap effects, conversion rules, escape difficulty, narration, vendor odds or cooldowns. Existing saves require no reset; already-resolved chests remain resolved.

Normal chest categories and armor outcomes are selected equally before the bonus. The exact victim and armor outcome are retained through admission and dispatch. Successful encounters can consequently favor outcomes whose selected victim is fuller. Legacy boss armor/curse/drink rolls use the same helper; pool-selected routes do not apply it twice. First-player/developer guarantees retain their explicit bypasses.

**Mimics are unchanged:** their placement roll happens before an opener exists, and an already-placed mimic retains its ordinary activation behavior.

## Footprints and smoke alarms

Enable the existing master Papyrus logging switch (`enablePapyrusTrace`). Verbose logging is not required. The `[MME Trap Chance] roll` footprint includes route, chest, actor, Milk Maid membership, original milk/capacity, configured bonus strength, base/final chance, draw, bypass and result. A draw of -1 means a deterministic endpoint or explicit bypass; no random draw was needed. Expected missing data with zero strength/non-maids is not an error.

Ordinary footprints disappear when the master switch is off. A valid maid with invalid milk/capacity produces an ungated alarm and falls back to the base chance. That alarm is deduplicated until valid data is observed again. Impossible prepared-outcome shapes fail safely and alarm once per reason per runtime session. Changed eligibility is an ordinary gated skip; a different actor is never substituted after calculating the bonus.

## Verification boundary

Automated tests execute the production Papyrus calculation, roll and logging functions with engine doubles, including the real MMELog master gate. They check fractional odds, off/half/full strength, actor retention, no double bonus, zero/guaranteed endpoints, invalid data alarms, default migration/menu bounds, existing cooldown/one-shot behavior and unchanged mimic source. These are source/package tests, not observations from a running Skyrim Papyrus log. Live testing remains separate.
