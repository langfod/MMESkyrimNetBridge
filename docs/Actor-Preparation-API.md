# Actor preparation API

`MMEActorPreparation` is an opt-in facade for future interactions. Its default
is gentle. The magical breastfeeding shout is the first aggressive caller.

- `Begin(actor, uniqueOwner, aggressive = False)` returns a positive request ID,
  or zero when blocked. Gentle preserves basic activities; aggressive explicitly
  interrupts ordinary furniture, drinking and other basic idles.
- `GetReadiness(actor, owner, request)` returns 0 while pending, 1 when ready,
  or a negative value when blocked/stale. Queuing native work is never success.
- `Handoff(actor, owner)` releases our cooperative animation lock while retaining
  our AI hold through asynchronous scene startup.
- `Release(actor, owner, reason)` cancels pending work and removes only the matching
  preparation's state/hold. Call on every success, failure and cancellation path.
- `Recover()` releases interrupted saved holds on load. Native queued work is also
  invalidated by the SKSE load/new-game lifecycle.

Owners must be unique per operation (include session/cast/slot). Give each caller
its own bounded readiness deadline; this API does not start a permanent timer.

Aggressive preparation does not cancel combat, existing MME/SexLab/OStim scenes,
mounts, restraints, unavailable actors or unknown forced-animation ownership.
Known short MME drink/give animations use MMEMinorAnimations.Cancel for cleanup;
consumed items and gameplay effects are not undone. A late old completion cannot
reset an actor now owned by the new interaction.

Implementation: Source/Scripts/MMEActorPreparation.psc, MMEAnimationSafety.psc,
src/ActorPreparation.cpp, include/ActorPreparation.h and native declarations in
MMEExtensionsNative.psc. New functions leave existing compiled signatures intact.

The native implementation uses actor handles and the game task queue, bounds
requests to 64, checks lifecycle generation, and cancels work before releasing its
hold. Runtime state 1 only means the interrupt was dispatched; the facade still
checks actor state and framework ownership. Normal diagnostics use master logging.

Validation must include a real seated NPC and a real drinking/idle NPC; doubles
cannot prove that an animation graph actually exits furniture.
