# Worm alignment and stage narration

Reviewed 2026-11-21 against local TNTR 0.74 by Bakafactory, `scripts/source/BakaTrapDeathWormVore.psc`, `SetCoordinates` and `FireVoreSexTrap`.

The watched Pinemoon run placed the creature at Z -371.69. The actor entered at the same position but reached Z -221.80 at the loop; the creature stayed at -371.69. User confirmed creature below and actor high in the air. This is reference displacement, not proof of a missing model.

TNTR starts `Trigger02` with `DeathWormVoreStart`, waits for `Trans02`, starts `DeathWormVoreLoop`, then executes `self.moveto(lastActivateActorRef)`. MME matched the trigger and actor clips but omitted that last placement. MME now moves only the worm to the actor once at the loop transition. The vehicle marker stays fixed, mimic placement remains unchanged, and no numeric compensation or polling is introduced. Existing gated alignment footprints plus a worm placement footprint identify the transition. Existing start/ownership alarms remain applicable; no new failure-prone prerequisite or integration.

Other differences remain: TNTR uses a linked marker, spline translation, high-heel reset and optional joint-fix toggles. MME uses owned temporary markers and its own lifecycle. These differences do not establish additional bugs. The source-based placement correction needs a visual retest before calling alignment fixed.

Under Traps & Curses > Creature Trap Encounters, Capture Skyrim.Net Narration uses the existing capture setting and defaults On. Release Skyrim.Net Narration uses a separate setting and defaults Off, independently. Both apply to mimic and worm. Disabled stage narration still records one factual persistent event, without a DirectNarration response request. Skyrim.Net global enablement is respected. Story popups, notifications, exhaustion and audio retain their own controls. Existing capture choices are retained; a missing release setting resolves Off without migration or forced settings writes.

Offline regression coverage executes stage dispatch/defaults, silent history failure alarms, and the production worm loop prefix for worm/mimic/rejected/stale cases. No live test or visual acceptance is claimed for this correction.
