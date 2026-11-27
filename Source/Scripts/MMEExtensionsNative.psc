Scriptname MMEExtensionsNative Hidden

; Returns the saved path, "missing" when no log exists, or empty on failure.
String Function ExportPapyrusLog() Global Native

String Function Localize(String english) Global Native
Function ReloadLocalization() Global Native
String Function GetLocalizationLanguage() Global Native
String Function GetLocalizationError() Global Native

; Private lock service: queued game-thread work. Result: 0 pending, 1 applied,
; -1 failed, -2 superseded/session changed. None armor releases this actor.
Int Function QueueLockProtection(Actor target, Armor targetArmor) Global Native
Int Function GetLockProtectionResult(Actor target, Int token) Global Native
Function ResetLockProtection() Global Native

; Versioned editor transport: lowercase hex UTF-8 JSON preserves case across VM interning.
; Queues bounded native worker I/O; completion is a generation/view-scoped ModEvent.
Bool Function QueueNarrationEditorRequest(String payload, Int generation, Int view) Global Native
String Function GetGeneralLoreOverride() Global Native
; One atomic snapshot: element 0 is string/pool, remaining elements are templates (max 64).
String[] Function GetNarrationOverrideValues(String entryId) Global Native
Bool Function HasNarrationPoolOverrides(String fileKey) Global Native
String Function GetNarrationRevision() Global Native
String Function GetNarrationEditorFailure() Global Native
Function ReloadNarrationEditor() Global Native
String Function DescribeNarrationEditorReply(String payload) Global Native

; Read-only player movement state; keyboard, controller and auto-move aware.
Bool Function IsPlayerMovingOnFoot() Global Native
; Actor-scoped companion; the original player signature remains unchanged.
Bool Function IsActorMovingOnFoot(Actor target) Global Native

; Session token for rejecting audio instance IDs restored from another load.
Int Function GetMovementSlapSession() Global Native

; -1: unavailable/ambiguous script, 0: modern API, 1: legacy slaUtilScr parent.
Int Function GetArousalFrameworkKind(Quest frameworkQuest) Global Native

; Papyrus declarations for the SKSE/CommonLib native bridge. Keep every name and
; signature synchronized with RegisterPapyrus in src/Plugin.cpp; compiled callers
; depend on this ABI. Morph functions edit only our owned runtime morph key; records are never edited.

; Returns the player followed by loaded actors in the same cell and radius.
Actor[] Function GetNearbyActors(Float radius) Global Native
; Includes caster; other actors are a frozen forward-cone snapshot.
Actor[] Function GetShoutActors(Float radius, Float halfAngle) Global Native

; Resolves a loaded form by its stable EditorID.
Form Function GetFormByEditorID(String editorID) Global Native

; Returns the INFO array Skyrim actually loaded for a DIAL record.
Form[] Function GetTopicInfos(Form topic) Global Native

; Returns an INFO's in-memory PNAM link.
Form Function GetPreviousTopicInfo(Form info) Global Native

; Uses Skyrim's own evaluator for all conditions on an INFO.
Bool Function EvaluateTopicInfo(Form info, Actor subject, Actor target) Global Native

; Uses Skyrim's own evaluator for each CTDA, returned in record order as 1/0.
Int[] Function EvaluateTopicInfoConditions(Form info, Actor subject, Actor target) Global Native

; Describes each live CTDA by function, parameter, run-on object, comparison,
; and OR flag so diagnostics do not have to infer meaning from array position.
String[] Function DescribeTopicInfoConditions(Form info) Global Native

; Returns every plugin contributing the live record, origin first and winner last.
String[] Function GetFormSourceFiles(Form target) Global Native

; Returns the live parent DIAL for an INFO.
Form Function GetParentTopic(Form info) Global Native

; Optional RaceMenu calls are resolved dynamically by the DLL; no NiOverride
; Papyrus dependency. Apply queues ordered clear/set/refresh completion and
; reports its token through MMEExtensions_MaidBodyComplete; no latent save stack.
Bool Function IsBodyMorphAvailable() Global Native
Bool Function ApplyMaidBodyMorphs(Actor target, String[] names, Float[] values, Int token) Global Native

; Actor/token-specific native rejection or readback failure detail.
String Function GetMaidBodyFailureReason(Actor target, Int token) Global Native

; Individual artisan Dwemer attachments. Inventory access is queued to the game thread.
String Function GetDwemerItemIdentity(Actor wearer, Armor item) Global Native
Bool Function HasWornDwemerAttachment(Actor wearer, Armor item) Global Native
Bool Function DwemerLabelNeedsUpdate(Actor wearer, Armor item) Global Native
Int Function QueueDwemerAttachment(Actor wearer, Armor item, Int operation, String expectedIdentity, Bool diagnostic = False, Int fittedLevel = 0) Global Native
String Function GetDwemerAttachmentResult(Int request, Bool cancel = False) Global Native

Int Function GetDwemerRefitLevel(Actor wearer, Armor item) Global Native
String Function GetDwemerAttachmentTag(Actor wearer, Armor item) Global Native

Function CancelDwemerRequests() Global Native

; Generic instance class: 0 none, 1 Milking, 2 Living, 3 Tentacle, 4 Dwemer.
Bool Function IsWornAttachmentFromTrap(Actor wearer, Armor item) Global Native
Bool Function IsWornAttachmentTrapEligible(Actor wearer, Armor item) Global Native
Int Function GetWornItemAttachmentClass(Actor wearer, Armor item) Global Native
Int Function QueueItemAttachment(Actor wearer, Armor item, Int operation, String expectedIdentity, Bool diagnostic, Int fittedLevel, Int armorClass) Global Native

; Native actor-owned playback. Configure renews eligibility; it never converts actors.
Function ReportMasterLoggingState(Bool enabled, String reason) Global Native
Bool Function IsBossTrapChest(ObjectReference chest) Global Native
Function ReportBossChestLoggingSetting(String chestIdentity, Bool enabled) Global Native
Function ConfigureMovementAudio(Actor target, Int[] choices, Float[] gains, Float[] sneakGains, Int baseRoute, Bool polling, Bool traceEnabled) Global Native
Function RemoveMovementAudio(Actor target) Global Native
Int Function GetMovementAudioInstance(Actor target) Global Native

; Internal publishers. Public consumers use MMEExtensionsAPI read-only wrappers.
Int Function GetFullnessEpoch() Global Native
Function ResetFullnessState() Global Native
Function SetMilkFullnessIdlesEnabled(Bool enabled) Global Native
Int Function PublishFullnessState(Actor target, Int epoch, Float current, Float maximum, Bool idleSafe, Float lifetime) Global Native
Function BlockFullnessIdle(Actor target, Int epoch, String owner, Bool blocked) Global Native
Int Function GetMilkFullnessState(Actor target) Global Native
Float Function GetMilkFullnessPercent(Actor target) Global Native
Float Function GetMilkFullnessAgeSeconds(Actor target) Global Native
String Function GetMilkFullnessSnapshot(Actor target) Global Native

; Reusable actor preparation. Queued=0, interruption dispatched=1, unknown=-1,
; blocked at execution=-2. Papyrus must separately verify readiness and safety.
Int Function BeginActorPreparation(Actor target, Bool aggressive) Global Native
Int Function GetActorPreparationState(Int requestID) Global Native
Function ForgetActorPreparation(Int requestID) Global Native

; Audited static reference plus runtime alias, script, ownership and quest-item guards.
Bool Function IsOrdinaryMimicChest(ObjectReference chest, Bool tracing = False) Global Native
Function SetMimicPathSprint(Actor maid, Bool enabled) Global Native
Bool Function IsSafeMimicChest(ObjectReference chest, Bool developer = False, Bool tracing = False) Global Native

String Function GetWormChestBlockReason(ObjectReference chest, Bool developer = False, Bool tracing = False) Global Native
Bool Function IsSafeWormChest(ObjectReference chest, Bool developer = False, Bool tracing = False) Global Native

; Movement catalog API v2. IDs remain stable even when menu order changes.
Int Function GetMovementAudioAPIVersion() Global Native
Int[] Function GetMovementSoundIDsForPace(Int pace) Global Native
Int[] Function GetMovementSoundIDs() Global Native
String[] Function GetMovementSoundNames() Global Native
String Function GetMovementSoundName(Int soundID) Global Native
Sound Function GetMovementSoundForm(Int soundID) Global Native

Int Function BeginActorPromptRefresh(Actor target) Global Native
Int Function EndActorPromptRefresh(Actor target, Int token, Bool replay) Global Native
