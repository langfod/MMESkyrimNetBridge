# Exhaustion API (version 23)

- Start: `MMEExtensionsAPI.StartExhaustion(target, duration, pose, callerOwner)`.
  - Returns a positive request token, or zero if rejected.
  - Duration defaults to 10 seconds; valid range is above zero through 3600 seconds.
  - Pose: -1 random 50/50, 0 front, 1 back.
- Cancel: `MMEExtensionsAPI.CancelExhaustion(target, request)`.
  - Token must match; stale cancellation cannot stop a newer request.
- Status: `MMEExtensionsAPI.IsExhaustionActive(target)`.
  - Acceptance and active status do not independently prove visible graph playback.
- Standalone: omit callerOwner; service acquires and releases its own animation and movement lock.
- Borrowed: supply the existing MME animation owner; caller retains graph, movement and lock cleanup. Poll status using its existing update, then clean up on completion/interruption.
- Optional resources: Dungeon Surprises module and regenerated actor behaviors are required for playback. Missing module rejects quietly; installed broken IDLE/playback emits a deduplicated alarm.
- Service: at most 32 active actors, existing controller scheduler, no permanent poller. Load, disable, cancellation and unsafe actor state end requests.
- Presentation only: no milk, conversion, notifications, narration or other gameplay effects.
- Traps: existing maids use exhaustion; new maids use their separate reaction exclusively.
