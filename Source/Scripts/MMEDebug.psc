Scriptname MMEDebug extends Quest

; Persistent shared OStim breastfeeding service. Dialogue INFO fragments and
; Skyrim.Net both call this one quest-owned session implementation.
; One public request at a time; keep its terminal report until replaced.
; IDs occupy a separate range from backend IDs and are never backend handles.
Int BFSequence = 1000000
Int BFRequest = 0
Int BFEpoch = -1
Int BFThread = -1
Actor BFSource
Actor BFDrinker
String BFState = "unknown"
String BFBackend = ""
String BFFailure = ""
String BFCaller = ""
Float BFDeadline = 0.0
Bool BFStarting = False
Bool BFCancelled = False
Bool BFMMEStarted = False
Bool BFEnding = False
Bool BFStopRequested = False
Actor BFAbortedSource
Actor BFAbortedDrinker
Int BFAbortedThread = -1
String BFAbortedBackend = ""
Float BFAbortedAt = -100.0
; Generation replies carry this exact request/load token. A late old callback
; must not consume or speak a newer request's pending line.
Int BFFeederReactionState = 0 ; 0 waiting,1 claimed,2 accepted,3 skipped/failed
Float BFFeederReactionDeadline = 0.0
String BFPlayerReplyTag = ""
Int BFPlayerReplyState = 0 ; 0 not queued, 1 pending, 2 played, 3 discarded
Bool BFPlayerReplyAfterScene = False
Float BFPlayerReplyExpiresAt = 0.0

String SettingsFile = "/MMEAlerts/Settings"

; ---------------------------------------------------------------------------
; OStim breastfeeding session ownership
; ---------------------------------------------------------------------------
; This persistent quest script is the complete OStim lane. It intentionally does not
; replace, override, or call through MME's original SexLab dialogue INFOs.
; One script instance owns at most one manual OStim thread and one matching MME
; Mode 4 milking request. The fields below are a small transaction record used
; to prove ownership before stopping a scene or removing MME's passive state.
Int ActiveThreadID = -1
String ActiveSceneID = ""
Actor ActiveMilkSource = None
Actor ActiveDrinker = None
Spell ActivePassiveSpell = None
Bool ActiveSession = False
Bool ActiveEndHandling = False
Bool ActiveCleanupRunning = False
Float ActiveEndGraceUntil = 0.0
Bool ActiveOwnsThread = False
Bool ActiveMMERequested = False
Bool ActiveMMEStarted = False
Bool ActiveMMECompleted = False
Bool ActiveLaunching = False
Bool ActiveDiagnostic = False
Bool ActiveIncludesPlayer = False
Bool ActiveStartupConfirmed = False
Bool ActiveStartupConfirming = False
Float ActiveStartupDeadline = 0.0
Int AttemptSequence = 0
Int ActiveSessionID = 0
String ActiveCaller = ""
String ActiveSemanticIntent = ""
Bool ActiveAPIAcceptedPublished = False
Bool ActiveAPIStartedPublished = False
Bool ActiveAPITerminalPublished = False

; SexLab uses short-lived, actor-scoped startup locks. SexLab's own active
; state becomes authoritative as soon as StartThread succeeds.
String SexLabLockKey = "MME.Extensions.SexLabBreastfeeding.Lock"
String SexLabLockTimeKey = "MME.Extensions.SexLabBreastfeeding.LockTime"
String SexLabRoleKey = "MME.Extensions.SexLabBreastfeeding.Role"
String SexLabThreadKey = "MME.Extensions.SexLabBreastfeeding.Thread"
Int SexLabAttemptSequence = 0

; A special SexLab request carries a persistent, exact transaction identity.
; Ordinary breastfeeding never populates these fields and therefore cannot
; reach the Milk Maid conversion callback.
Int ActiveSexLabIntentThreadID = -1
Actor ActiveSexLabIntentSource = None
Actor ActiveSexLabIntentDrinker = None
String ActiveSexLabSemanticIntent = ""
Bool ActiveSexLabMMEStarted = False
Int ActiveSexLabIntentRequestID = 0
Float SexLabIntentClaimTimeout = 30.0

; Short duplicate window shared by SexLab and OStim completion callbacks. A
; backend may reuse a thread number later, so identity is never persisted as a
; permanent consumed-ID set.
Actor LastBreastfeedingCompletionDrinker = None
String LastBreastfeedingCompletionBackend = ""
Int LastBreastfeedingCompletionThreadID = -1
Float LastBreastfeedingCompletionTime = -10.0

; SexLab exposes ordered actors at AnimationEnding but remains in control until
; AnimationEnd. Retain one verified handoff so the vanilla drink idle can begin
; only after SexLab has released the actor. A second concurrent completion
; fails closed instead of overwriting the first actor's cleanup identity.
Actor PendingSexLabBreastfeedingAnimationDrinker = None
Int PendingSexLabBreastfeedingAnimationThreadID = -1
String PendingSexLabBreastfeedingAnimationIntent = ""
String BreastfeedingAnimationEvent = "MMEExtensionsBreastfeedingDrinkAnimation"

; Persistent route report. Unlike transient notifications, these fields survive
; long scenes and can be read from Troubleshoot after the animation finishes.
Int LastNewMilkMaidSexLabBusStop = 0
String LastNewMilkMaidSexLabBusState = "IDLE"
String LastNewMilkMaidSexLabBusMessage = "No SexLab New Milk Maid test has run"
String LastNewMilkMaidSexLabBusFailure = "none"
Int LastNewMilkMaidSexLabBusThreadID = -1

; Persistent Blacksmith dialogue route report. The manual Troubleshoot audit
; reaches the safe preflight boundary; the live trace advances through opening
; state publication and the final visible-INFO snapshot.
Int LastBlacksmithDialogueBusStop = 0
String LastBlacksmithDialogueBusState = "IDLE"
String LastBlacksmithDialogueBusMessage = "No Blacksmith dialogue test has run"
String LastBlacksmithDialogueBusFailure = "none"

Int LastAlchemistDialogueBusStop = 0
String LastAlchemistDialogueBusState = "IDLE"
String LastAlchemistDialogueBusMessage = "No Alchemist dialogue test has run"
String LastAlchemistDialogueBusFailure = "none"

Int LastMageDialogueBusStop = 0
String LastMageDialogueBusState = "IDLE"
String LastMageDialogueBusMessage = "No Mage dialogue test has run"
String LastMageDialogueBusFailure = "none"

; Vendor animation bus. Service INFO fragments publish here while Dialogue Menu
; is open; this persistent quest waits for the menu-close event before touching
; the vendor's animation graph.
Actor PendingVendorAnimationActor = None
String PendingVendorAnimationRoute = ""
Int VendorAnimationSequence = 0
Int PendingVendorAnimationRequestID = 0
Bool VendorAnimationPending = False
Actor VendorAnimationMovementLockActor = None
Bool VendorAnimationStartedEarly = False

; "Would you like to drink some milk?" starts its visual-only player Give at
; INFO OnBegin. OnEnd completes that owned idle and performs the established
; transaction; the queue remains as a safe fallback if early playback failed.
Actor PendingDialogueMilkGiver = None
Actor PendingDialogueMilkDrinker = None
Bool DialogueMilkAnimationPending = False
Float PendingDialogueMilkQueuedAt = 0.0
Actor ActiveDialogueMilkGiver = None
; Retained for upgrade-safe recovery of an older paired-animation save.
Actor ActiveDialogueMilkDrinker = None
Bool ActiveDialogueMilkGiveStarted = False
Bool ActiveDialogueMilkDrinkStarted = False
Actor CompletedEarlyDialogueMilkGiver = None
Actor CompletedEarlyDialogueMilkDrinker = None

; Quest startup delegates normal scheduling to the controller.
Event OnInit()
    RegisterForModEvent("MMEExtensionsBFLaunch", "OnBFLaunch")
    EnsureNewMilkMaidSexLabListeners()
    EnsureBreastfeedingAnimationListener()
    UpdateDebugLoop()
EndEvent

; MMEAlertsController already schedules OnUpdate on this shared quest form.
; This event adds no registration or polling loop; it only recovers a rare
; pending Give if the registered Dialogue Menu close event was missed.
Event OnUpdate()
    CheckDialogueMilkAnimationWatchdog()
EndEvent

Function UpdateDebugLoop()
    MMEAlertsController controller = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEAlertsController
    If controller != None
        controller.UpdatePolling()
    EndIf
EndFunction

; Save/load can restore Papyrus fields after OStim's runtime thread has ended.
; Resume only an exact owned transaction; otherwise discard our bookkeeping
; without stopping a thread or removing a spell we can no longer prove we own.
Function RecoverAfterLoad()
    BFPlayerReplyTag = ""
    BFPlayerReplyState = 3
    RegisterForModEvent("MMEExtensionsBFLaunch", "OnBFLaunch")
    If BFIsBusy()
        ; Runtime identities cannot be trusted across load. Do not stop a reused thread.
        BFTerminal(False, "save loaded")
    EndIf
    EnsureNewMilkMaidSexLabListeners()
    EnsureBreastfeedingAnimationListener()
    RecoverSexLabIntentAfterLoad()
    RecoverBreastfeedingAnimationAfterLoad()
    RecoverVendorAnimationAfterLoad()
    RecoverDialogueMilkAnimationsAfterLoad()
    If !ActiveSession
        Return
    EndIf
    UnregisterSessionEvents()
    If StillOwnsThread()
        If ActiveMMEStarted && (ActivePassiveSpell == None || ActiveMilkSource == None || !ActiveMilkSource.HasSpell(ActivePassiveSpell))
            ActiveMMEStarted = False
            ActiveMMECompleted = True
        EndIf
        ActiveLaunching = False
        RegisterSessionEvents()
        RequestWatchdog()
        TraceActive("resumed owned OStim breastfeeding session after load")
    Else
        EndSession("discarded stale state after load without touching external OStim/MME state")
    EndIf
EndFunction

Bool Function StartSexLabBreastfeeding(Actor milkSource, Actor drinker, String caller = "Unknown")
    If !GroupReservationAllows(milkSource, drinker)
        MMELog.MasterDiagnostic("[MME Group Shout] request skipped | actor reserved by another session")
        Return False
    EndIf
    SexLabAttemptSequence += 1
    Int requestID = SexLabAttemptSequence
    Bool diagnostic = JsonUtil.GetIntValue(SettingsFile, "enableSexLabBreastfeedingDebug", 0) == 1
    If caller == "Skyrim.Net"
        diagnostic = JsonUtil.GetIntValue(SettingsFile, "enableSkyrimNetSexLabTrace", 0) == 1
    EndIf
    SexLabTrace(requestID, diagnostic, "REQUEST RECEIVED | ENTRY ROUTE=" + caller + " | source=" + GetActorName(milkSource) + " " + milkSource + " | drinker=" + GetActorName(drinker) + " " + drinker)

    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    String failure = SexLabPairFailure(milkSource, drinker, milkController, caller)
    If failure != ""
        SexLabTrace(requestID, diagnostic, "INITIAL VALIDATION FAIL: " + failure)
        Return False
    EndIf
    SexLabTrace(requestID, diagnostic, "INITIAL VALIDATION PASS")

    If !AcquireSexLabActor(milkSource, requestID)
        SexLabTrace(requestID, diagnostic, "ACTOR ACQUIRE FAIL: source owned by request #" + StorageUtil.GetIntValue(milkSource, SexLabLockKey, 0))
        Return False
    EndIf
    If !AcquireSexLabActor(drinker, requestID)
        ReleaseSexLabActor(milkSource, requestID)
        SexLabTrace(requestID, diagnostic, "ACTOR ACQUIRE FAIL: drinker owned by request #" + StorageUtil.GetIntValue(drinker, SexLabLockKey, 0) + " | source released")
        Return False
    EndIf
    SexLabTrace(requestID, diagnostic, "ACTOR ACQUIRE PASS")

    failure = SexLabPairFailure(milkSource, drinker, milkController, caller)
    If failure != ""
        ReleaseSexLabPair(milkSource, drinker, requestID)
        SexLabTrace(requestID, diagnostic, "PRE-COMMIT VALIDATION FAIL: " + failure + " | actors released")
        Return False
    EndIf
    SexLabTrace(requestID, diagnostic, "PRE-COMMIT VALIDATION PASS | SEXLAB AVAILABLE")
    Bool mayRunWithoutMME = caller == "PatronEncounter" && MME_Storage.getMilkCurrent(milkSource) < 1.0

    String backend = MMESexLabBreastfeedingBackend.GetBackendName()
    If !MMESexLabBreastfeedingBackend.IsAvailable(milkController)
        ReleaseSexLabPair(milkSource, drinker, requestID)
        SexLabTrace(requestID, diagnostic, "FAIL: compatible breastfeeding scenes unavailable | backend=" + backend + " | actors released")
        If !IsGroupSession()
            MMELog.Alarm("[MME Extensions SexLab BF] ROUTE CLOG | start requested without compatible scenes | backend=" + backend)
        Else
            MMELog.MasterDiagnostic("[MME Group Shout] backend declined startup | source=" + milkSource + " | drinker=" + drinker)
        EndIf
        Return False
    EndIf
    SexLabTrace(requestID, diagnostic, "SEXLAB START REQUESTED | backend=" + backend)
    String hook = "MMEExtensionsBreastfeeding"
    If IsGroupSession()
        hook = "MMEExtensionsGroupBreastfeeding"
        Int sourceSkip = 0
        Int drinkerSkip = 0
        If !MMEShoutBreastfeedingBridge.CanStrip(milkSource)
            sourceSkip = 1
        EndIf
        If !MMEShoutBreastfeedingBridge.CanStrip(drinker)
            drinkerSkip = 1
        EndIf
        StorageUtil.SetIntValue(milkSource, "MMEExtensions.GroupShout.SkipStrip", sourceSkip)
        StorageUtil.SetIntValue(drinker, "MMEExtensions.GroupShout.SkipStrip", drinkerSkip)
    EndIf
    Int threadID = MMESexLabBreastfeedingBackend.StartBreastfeeding(milkController, milkSource, drinker, hook)
    If threadID < 0
        ReleaseSexLabPair(milkSource, drinker, requestID)
        SexLabTrace(requestID, diagnostic, "FAIL: backend rejected breastfeeding scene | backend=" + backend + " | actors released")
        If !IsGroupSession()
            MMELog.Alarm("[MME Extensions SexLab BF] FAILURE | scene start rejected | backend=" + backend)
        Else
            MMELog.MasterDiagnostic("[MME Group Shout] backend declined startup | source=" + milkSource + " | drinker=" + drinker)
        EndIf
        Return False
    EndIf
    If BFStarting && BFSource == milkSource && BFDrinker == drinker && BFBackend != "OStim"
        BFThread = threadID
        If BFCancelled
            StopBFThread()
            ReleaseSexLabPair(milkSource, drinker, requestID)
            BFTerminal(False, "cancelled during startup")
            Return False
        EndIf
    EndIf
    ; A committed SexLab thread owns both actors, but has not yet walked them
    ; together. Our HoldPosition package would override that approach package.
    If IsGroupSession()
        MMEBreastfeedingSession preparationWorker = Self as MMEBreastfeedingSession
        If preparationWorker != None
            String preparationOwner = "GroupShout." + preparationWorker.Epoch + "." + preparationWorker.CastID + "." + preparationWorker.Slot
            MMEActorPreparation.ReleaseFrameworkHold(milkSource, preparationOwner)
            MMEActorPreparation.ReleaseFrameworkHold(drinker, preparationOwner)
        EndIf
    EndIf
    SexLabTrace(requestID, diagnostic, "SEXLAB START REQUESTED | backend=" + backend + " | thread=" + threadID)

    Int checks = 0
    While checks < 20 && (!milkController.SexLab.IsActorActive(milkSource) || !milkController.SexLab.IsActorActive(drinker))
        Utility.Wait(0.1)
        checks += 1
    EndWhile
    If !milkController.SexLab.IsActorActive(milkSource) || !milkController.SexLab.IsActorActive(drinker)
        MMESexLabBreastfeedingBackend.EndOwnedScene(milkController, threadID)
        ReleaseSexLabPair(milkSource, drinker, requestID)
        SexLabTrace(requestID, diagnostic, "FAIL: SexLab startup not confirmed | thread=" + threadID + " | owned thread ended | actors released")
        Return False
    EndIf
    ReleaseSexLabPair(milkSource, drinker, requestID)
    SexLabTrace(requestID, diagnostic, "SEXLAB START CONFIRMED | SESSION ACTIVE | thread=" + threadID + " | startup locks released")
    MMEAlertsSkyrimNet.SetBreastfeedingPromptState(milkSource, "source", threadID)
    MMEAlertsSkyrimNet.SetBreastfeedingPromptState(drinker, "drinker", threadID)
    Spell passive = milkController.BeingMilkedPassive
    checks = 0
    While checks < 30 && passive != None && !milkSource.HasSpell(passive)
        Utility.Wait(0.1)
        checks += 1
    EndWhile
    If passive != None && milkSource.HasSpell(passive)
        SexLabTrace(requestID, diagnostic, "MME START CONFIRMED | Mode4 passive active")
    ElseIf !mayRunWithoutMME
        SexLabTrace(requestID, diagnostic, "FAIL: MME Mode4 did not begin after SexLab startup | thread=" + threadID)
    EndIf
    If BFStarting && BFThread == threadID && BFSource == milkSource && BFDrinker == drinker
        BFMMEStarted = passive != None && milkSource.HasSpell(passive)
        If (!BFMMEStarted && BFCaller != "Shout" && !mayRunWithoutMME) || BFCancelled
            StopBFThread()
            BFTerminal(False, "MME startup failed or request cancelled")
            Return False
        EndIf
        BFStarted()
    EndIf
    Return True
EndFunction

Function HandleVendorServiceResult(Actor vendor, String route, Bool succeeded)
    VendorAnimationSequence += 1
    Int requestID = VendorAnimationSequence
    VendorAnimationTrace(requestID, route, "01", "final vendor service INFO selected | vendor=" + GetActorName(vendor) + " " + vendor)
    If !succeeded
        VendorAnimationTrace(requestID, route, "02", "STOP: service action rejected; animation not queued")
        Return
    EndIf
    If vendor == None
        VendorAnimationTrace(requestID, route, "02", "STOP: speaker did not resolve to an Actor")
        Return
    EndIf
    If DialogueMilkAnimationPending
        MMELog.Alarm("[MME Extensions Minor Animation] FAILURE: vendor gesture collided with a pending dialogue milk animation")
        Return
    EndIf
    If VendorAnimationPending
        VendorAnimationTrace(requestID, route, "02", "STOP: request #" + PendingVendorAnimationRequestID + " is already waiting for Dialogue Menu to close")
        Return
    EndIf
    PendingVendorAnimationActor = vendor
    PendingVendorAnimationRoute = route
    PendingVendorAnimationRequestID = requestID
    VendorAnimationPending = True
    RegisterForMenu("Dialogue Menu")
    VendorAnimationTrace(requestID, route, "02", "service committed; attempting early IdleGive")
    VendorAnimationMovementLockActor = vendor
    VendorAnimationStartedEarly = MMEMinorAnimations.StartGive(vendor, "VendorService.Give", True, IsVendorAnimationTraceEnabled())
    If VendorAnimationStartedEarly
        VendorAnimationTrace(requestID, route, "03", "early IdleGive accepted; INFO OnEnd will release it")
    Else
        VendorAnimationMovementLockActor = None
        VendorAnimationTrace(requestID, route, "03", "early IdleGive skipped or rejected; menu-close fallback retained")
    EndIf
EndFunction

Function ObserveVendorServiceInfoEnd(Actor vendor)
    If !VendorAnimationPending
        Return
    EndIf
    VendorAnimationTrace(PendingVendorAnimationRequestID, PendingVendorAnimationRoute, "04", "final INFO OnEnd received | speaker=" + GetActorName(vendor) + " " + vendor)
    If VendorAnimationStartedEarly && VendorAnimationMovementLockActor == vendor
        MMEMinorAnimations.Complete(vendor, "VendorService.Give", "Vendor Give", IsVendorAnimationTraceEnabled())
        VendorAnimationMovementLockActor = None
        VendorAnimationStartedEarly = False
        VendorAnimationTrace(PendingVendorAnimationRequestID, PendingVendorAnimationRoute, "05", "early IdleGive completed and movement released")
        ClearVendorAnimationBus()
    ElseIf VendorAnimationStartedEarly
        MMELog.Alarm("[MME Extensions Minor Animation] FAILURE: early vendor Give owner differed from final INFO speaker; menu-close recovery retained")
    EndIf
EndFunction

Event OnMenuClose(String menuName)
    If menuName != "Dialogue Menu"
        Return
    EndIf
    If DialogueMilkAnimationPending && !VendorAnimationPending
        UnregisterForMenu("Dialogue Menu")
        RunPendingDialogueMilkAnimations()
        Return
    EndIf
    If !VendorAnimationPending
        Return
    EndIf
    UnregisterForMenu("Dialogue Menu")
    Int requestID = PendingVendorAnimationRequestID
    String route = PendingVendorAnimationRoute
    Actor vendor = PendingVendorAnimationActor
    ClearVendorAnimationBus(False)
    VendorAnimationTrace(requestID, route, "04", "Dialogue Menu closed; evaluating vendor Give fallback")

    If VendorAnimationStartedEarly && VendorAnimationMovementLockActor == vendor
        MMEMinorAnimations.Complete(vendor, "VendorService.Give", "Vendor Give recovery", IsVendorAnimationTraceEnabled())
        VendorAnimationMovementLockActor = None
        VendorAnimationStartedEarly = False
        VendorAnimationTrace(requestID, route, "06", "missed INFO OnEnd recovered; early IdleGive released")
        Return
    EndIf

    If vendor == None || vendor.IsDead() || !vendor.Is3DLoaded()
        VendorAnimationTrace(requestID, route, "05", "STOP: vendor missing, dead, or not 3D loaded")
        Return
    EndIf
    VendorAnimationTrace(requestID, route, "05", "delegating vanilla IdleGive to MMEMinorAnimations for a 3-second protected hold")
    ; Retain only a recovery reference here. MMEMinorAnimations owns safety,
    ; movement restraint, playback, reset, and normal cleanup.
    VendorAnimationMovementLockActor = vendor
    Bool accepted = MMEMinorAnimations.PlayGive(vendor, 3.0, IsVendorAnimationTraceEnabled())
    VendorAnimationMovementLockActor = None
    If accepted
        VendorAnimationTrace(requestID, route, "06", "MMEMinorAnimations completed IdleGive and released vendor movement")
    Else
        VendorAnimationTrace(requestID, route, "06", "STOP: MMEMinorAnimations rejected or could not start IdleGive")
    EndIf
EndEvent

Bool Function QueueDialogueMilkAnimations(Actor giver, Actor drinker) Global
    MMEDebug service = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEDebug
    If service == None
        MMELog.Alarm("[MME Extensions Minor Animation] FAILURE: persistent service unavailable while queuing dialogue milk animations")
        Return False
    EndIf
    Return service.QueueDialogueMilkAnimationsInternal(giver, drinker)
EndFunction

Bool Function StartDialogueMilkGiveEarly(Actor giver, Actor drinker) Global
    MMEDebug service = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEDebug
    If service == None
        MMELog.Alarm("[MME Extensions Minor Animation] FAILURE: persistent service unavailable for early dialogue Give")
        Return False
    EndIf
    Return service.StartDialogueMilkGiveEarlyInternal(giver, drinker)
EndFunction

Bool Function StartDialogueMilkGiveEarlyInternal(Actor giver, Actor drinker)
    If giver == None || drinker == None || giver == drinker
        MMELog.Alarm("[MME Extensions Minor Animation] FAILURE: invalid giver/drinker pair supplied to early dialogue Give")
        Return False
    EndIf
    If ActiveDialogueMilkGiver == giver && ActiveDialogueMilkDrinker == drinker && ActiveDialogueMilkGiveStarted
        ; Defensive idempotence if the engine repeats INFO OnBegin.
        Return True
    EndIf
    If DialogueMilkAnimationPending || ActiveDialogueMilkGiver != None || ActiveDialogueMilkDrinker != None
        MMELog.Alarm("[MME Extensions Minor Animation] FAILURE: early dialogue Give collided with an existing milk animation request")
        Return False
    EndIf
    If VendorAnimationPending || VendorAnimationMovementLockActor != None
        MMELog.Diagnostic("[MME Extensions Minor Animation] early dialogue Give skipped during an active vendor gesture")
        Return False
    EndIf

    CompletedEarlyDialogueMilkGiver = None
    CompletedEarlyDialogueMilkDrinker = None
    ActiveDialogueMilkGiver = giver
    ActiveDialogueMilkDrinker = drinker
    MMENPCDialog.TraceDialogueTiming("08 early Give dispatch", drinker)
    ActiveDialogueMilkGiveStarted = MMEMinorAnimations.StartGive(giver, "DialogueMilk.Giver", False, False)
    If !ActiveDialogueMilkGiveStarted
        MMENPCDialog.TraceDialogueTiming("09 early Give rejected by animation safety", drinker)
        ClearActiveDialogueMilkAnimations()
        Return False
    EndIf
    MMENPCDialog.TraceDialogueTiming("09 early Give PlayIdle accepted", drinker)
    Return True
EndFunction

Bool Function FinishDialogueMilkGiveEarly(Actor giver, Actor drinker) Global
    MMEDebug service = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEDebug
    If service == None
        MMELog.Alarm("[MME Extensions Minor Animation] FAILURE: persistent service unavailable while finishing early dialogue Give")
        Return False
    EndIf
    Return service.FinishDialogueMilkGiveEarlyInternal(giver, drinker)
EndFunction

Bool Function FinishDialogueMilkGiveEarlyInternal(Actor giver, Actor drinker)
    If ActiveDialogueMilkGiver != giver || ActiveDialogueMilkDrinker != drinker || !ActiveDialogueMilkGiveStarted
        Return False
    EndIf
    MMEMinorAnimations.Complete(giver, "DialogueMilk.Giver", "Dialogue milk Give", False)
    MMENPCDialog.TraceDialogueTiming("10 early Give completed at INFO OnEnd", drinker)
    ClearActiveDialogueMilkAnimations()
    CompletedEarlyDialogueMilkGiver = giver
    CompletedEarlyDialogueMilkDrinker = drinker
    Return True
EndFunction

Bool Function QueueDialogueMilkAnimationsInternal(Actor giver, Actor drinker)
    If giver == None || drinker == None || giver == drinker
        MMELog.Alarm("[MME Extensions Minor Animation] FAILURE: invalid giver/drinker pair supplied by milk dialogue")
        Return False
    EndIf
    If CompletedEarlyDialogueMilkGiver == giver && CompletedEarlyDialogueMilkDrinker == drinker
        MMENPCDialog.TraceDialogueTiming("07 early Give claimed by successful transaction", drinker)
        CompletedEarlyDialogueMilkGiver = None
        CompletedEarlyDialogueMilkDrinker = None
        Return True
    EndIf
    If DialogueMilkAnimationPending || ActiveDialogueMilkGiver != None || ActiveDialogueMilkDrinker != None
        MMELog.Alarm("[MME Extensions Minor Animation] FAILURE: a dialogue milk animation pair is already pending or active")
        Return False
    EndIf
    If VendorAnimationPending || VendorAnimationMovementLockActor != None
        MMELog.Alarm("[MME Extensions Minor Animation] FAILURE: dialogue milk animation collided with an active vendor gesture")
        Return False
    EndIf

    PendingDialogueMilkGiver = giver
    PendingDialogueMilkDrinker = drinker
    PendingDialogueMilkQueuedAt = Utility.GetCurrentRealTime()
    DialogueMilkAnimationPending = True
    MMENPCDialog.TraceDialogueTiming("07 Give queued", drinker)
    If UI.IsMenuOpen("Dialogue Menu")
        RegisterForMenu("Dialogue Menu")
    Else
        ; Defensive fallback for an OnEnd fragment delivered after the menu has
        ; already closed. Both graphs are free, so execute immediately.
        RunPendingDialogueMilkAnimations()
    EndIf
    Return True
EndFunction

Function RunPendingDialogueMilkAnimations()
    If !DialogueMilkAnimationPending
        Return
    EndIf
    Actor giver = PendingDialogueMilkGiver
    Actor drinker = PendingDialogueMilkDrinker
    Float queuedAt = PendingDialogueMilkQueuedAt
    ClearPendingDialogueMilkAnimations(False)
    If giver == None || drinker == None || giver == drinker
        MMELog.Alarm("[MME Extensions Minor Animation] FAILURE: queued dialogue milk actors became invalid before playback")
        Return
    EndIf
    If giver.IsDead() || !giver.Is3DLoaded()
        ; Player availability can legitimately change while dialogue closes.
        MMELog.Diagnostic("[MME Extensions Minor Animation] dialogue milk Give skipped because the player became unavailable")
        Return
    EndIf

    MMENPCDialog.TraceDialogueTiming("08 Give dispatch", drinker)
    Float startDelay = Utility.GetCurrentRealTime() - queuedAt
    If queuedAt > 0.0 && startDelay > 3.0
        MMELog.Diagnostic("[MME Extensions Minor Animation] dialogue milk Give dispatch delayed " + startDelay + " seconds after queue")
    EndIf

    ActiveDialogueMilkGiver = giver
    ActiveDialogueMilkGiveStarted = MMEMinorAnimations.StartGive(giver, "DialogueMilk.Giver", False, False)
    If !ActiveDialogueMilkGiveStarted
        MMENPCDialog.TraceDialogueTiming("09 Give rejected by animation safety", drinker)
        ClearActiveDialogueMilkAnimations()
        Return
    EndIf
    MMENPCDialog.TraceDialogueTiming("09 Give PlayIdle accepted", drinker)

    Utility.Wait(3.0)
    MMEMinorAnimations.Complete(giver, "DialogueMilk.Giver", "Dialogue milk Give", False)
    MMENPCDialog.TraceDialogueTiming("10 Give hold complete", drinker)
    ClearActiveDialogueMilkAnimations()
EndFunction

Function CheckDialogueMilkAnimationWatchdog()
    If !DialogueMilkAnimationPending || PendingDialogueMilkQueuedAt <= 0.0
        Return
    EndIf
    Float elapsed = Utility.GetCurrentRealTime() - PendingDialogueMilkQueuedAt
    If elapsed < 10.0 || UI.IsMenuOpen("Dialogue Menu")
        Return
    EndIf
    MMELog.Alarm("[MME Extensions Minor Animation] FAILURE: dialogue closed but queued Give was never dispatched; recovering after " + elapsed + " seconds")
    RunPendingDialogueMilkAnimations()
EndFunction

Function RecoverDialogueMilkAnimationsAfterLoad()
    If ActiveDialogueMilkGiver != None
        MMEMinorAnimations.Cancel(ActiveDialogueMilkGiver, "DialogueMilk.Giver", "Recovered dialogue milk Give", False)
    EndIf
    If ActiveDialogueMilkDrinker != None
        MMEMinorAnimations.Cancel(ActiveDialogueMilkDrinker, "DialogueMilk.Drinker", "Recovered dialogue milk Drink", False)
    EndIf
    ClearActiveDialogueMilkAnimations()
    ClearPendingDialogueMilkAnimations(False)
    CompletedEarlyDialogueMilkGiver = None
    CompletedEarlyDialogueMilkDrinker = None
EndFunction

Function ClearPendingDialogueMilkAnimations(Bool unregisterMenu = True)
    If unregisterMenu
        UnregisterForMenu("Dialogue Menu")
    EndIf
    PendingDialogueMilkGiver = None
    PendingDialogueMilkDrinker = None
    PendingDialogueMilkQueuedAt = 0.0
    DialogueMilkAnimationPending = False
EndFunction

Function ClearActiveDialogueMilkAnimations()
    ActiveDialogueMilkGiver = None
    ActiveDialogueMilkDrinker = None
    ActiveDialogueMilkGiveStarted = False
    ActiveDialogueMilkDrinkStarted = False
EndFunction

Function RecoverVendorAnimationAfterLoad()
    UnregisterForMenu("Dialogue Menu")
    ReleaseVendorAnimationMovementLock()
    If VendorAnimationPending
        VendorAnimationTrace(PendingVendorAnimationRequestID, PendingVendorAnimationRoute, "LOAD", "STOP: discarded stale menu-close request after save load")
    EndIf
    ClearVendorAnimationBus(False)
EndFunction

Function ReleaseVendorAnimationMovementLock()
    Actor vendor = VendorAnimationMovementLockActor
    VendorAnimationMovementLockActor = None
    If vendor != None
        If VendorAnimationStartedEarly
            MMEMinorAnimations.Cancel(vendor, "VendorService.Give", "Recovered early vendor Give", IsVendorAnimationTraceEnabled())
        Else
            MMEMinorAnimations.Cancel(vendor, "MinorAnimation.Give", "Recovered vendor Give", IsVendorAnimationTraceEnabled())
        EndIf
    EndIf
    VendorAnimationStartedEarly = False
EndFunction

Bool Function IsVendorAnimationTraceEnabled()
    Return MMELog.IsDiagnosticEnabled()
EndFunction

Function ClearVendorAnimationBus(Bool unregisterMenu = True)
    If unregisterMenu
        UnregisterForMenu("Dialogue Menu")
    EndIf
    PendingVendorAnimationActor = None
    PendingVendorAnimationRoute = ""
    PendingVendorAnimationRequestID = 0
    VendorAnimationPending = False
EndFunction

Function VendorAnimationTrace(Int requestID, String route, String stop, String detail)
    If IsVendorAnimationTraceEnabled()
        MMELog.Diagnostic("[MME Extensions Vendor Animation Bus #" + requestID + "] stop " + stop + " | route=" + route + " | " + detail)
    EndIf
EndFunction

; Two-phase semantic ownership for the dedicated New Milk Maid INFO. The INFO
; arms this persistent quest and calls MME_Dialogues.Fragment_02. SexLab's
; AnimationEnding event is the last boundary where the completed thread still
; exposes its ordered actors and animation, so ownership is claimed there.
Bool Function ArmMMENewMilkMaidSexLab(Actor milkSource, Actor drinker)
    EnsureNewMilkMaidSexLabListeners()
    SexLabAttemptSequence += 1
    Int requestID = SexLabAttemptSequence
    If ActiveSexLabSemanticIntent != ""
        If SexLabIntentStillOwned()
            MMENewMilkMaid.TraceSexLabStop(6, "another semantic SexLab transaction owns thread " + ActiveSexLabIntentThreadID, True)
            Return False
        EndIf
        ClearSexLabIntent()
    EndIf

    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    String failure = SexLabPairFailure(milkSource, drinker, milkController)
    If failure != ""
        MMENewMilkMaid.TraceSexLabStop(6, failure, True)
        Return False
    EndIf
    If !IsOriginalMMESexLabBreastfeedingAvailable(milkController)
        MMENewMilkMaid.TraceSexLabStop(6, "MME breastfeeding registrars unavailable", True)
        Return False
    EndIf
    If !AcquireSexLabActor(milkSource, requestID)
        MMENewMilkMaid.TraceSexLabStop(6, "player/source startup lock unavailable", True)
        Return False
    EndIf
    If !AcquireSexLabActor(drinker, requestID)
        ReleaseSexLabActor(milkSource, requestID)
        MMENewMilkMaid.TraceSexLabStop(6, "candidate startup lock unavailable", True)
        Return False
    EndIf

    ActiveSexLabIntentThreadID = -1
    ActiveSexLabIntentSource = milkSource
    ActiveSexLabIntentDrinker = drinker
    ActiveSexLabSemanticIntent = "CreateMilkMaidSexLab"
    ActiveSexLabMMEStarted = False
    ActiveSexLabIntentRequestID = requestID
    SendModEvent("MMEExtensionsNewMilkMaidSexLabTimeout", requestID as String)
    MMENewMilkMaid.TraceSexLabStop(6, "CreateMilkMaid intent armed by dedicated dialogue INFO | request=" + requestID)
    Return True
EndFunction

; Called only by MMENewMilkMaid.Fragment_CreateMilkMaidSexLab immediately
; after that dedicated INFO invokes MME's original StartSex fragment. This is
; the ownership boundary: ordinary breastfeeding never calls this function.
Bool Function ClaimMMENewMilkMaidSexLabStartup(Actor milkSource, Actor drinker)
    Int requestID = ActiveSexLabIntentRequestID
    If requestID <= 0 || ActiveSexLabSemanticIntent != "CreateMilkMaidSexLab" \
    || ActiveSexLabIntentSource != milkSource || ActiveSexLabIntentDrinker != drinker \
    || ActiveSexLabIntentThreadID >= 0
        MMENewMilkMaid.TraceSexLabStop(7, "dedicated startup claim rejected: request identity changed", True)
        Return False
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None || milkController.SexLab == None
        MMENewMilkMaid.TraceSexLabStop(7, "dedicated startup claim failed: SexLab unavailable", True)
        ClearSexLabIntent()
        Return False
    EndIf
    Int checks = 0
    sslThreadController thread
    While checks < 50 && thread == None
        thread = milkController.SexLab.GetActorController(milkSource)
        If thread == None
            Utility.Wait(0.1)
        EndIf
        checks += 1
    EndWhile
    Actor[] startupPositions
    If thread != None
        startupPositions = thread.Positions
    EndIf
    If thread == None || startupPositions.Length < 2 \
    || startupPositions[0] != milkSource || startupPositions[1] != drinker
        MMENewMilkMaid.TraceSexLabStop(7, "dedicated startup claim failed: exact controller/pair not found", True)
        ClearSexLabIntent()
        Return False
    EndIf
    Int threadID = thread.tid
    If !MMESexLabBreastfeedingBackend.IsBreastfeedingThread(milkController, thread, threadID)
        MMENewMilkMaid.TraceSexLabStop(7, "dedicated startup claim failed: controller is not a breastfeeding scene", True)
        ClearSexLabIntent()
        Return False
    EndIf
    ActiveSexLabIntentThreadID = threadID
    ReleaseSexLabPair(milkSource, drinker, requestID)
    ActiveSexLabIntentRequestID = 0
    MMEAlertsSkyrimNet.SetBreastfeedingPromptState(milkSource, "source", threadID)
    MMEAlertsSkyrimNet.SetBreastfeedingPromptState(drinker, "drinker", threadID)
    LastNewMilkMaidSexLabBusThreadID = threadID
    MMENewMilkMaid.TraceSexLabStop(7, "dedicated startup bound to exact thread=" + threadID + " | request=" + requestID)
    Return True
EndFunction

; A custom event creates an independent timeout stack without borrowing this
; quest form's OnUpdate scheduler, which is shared with MMEAlertsController.
Event OnNewMilkMaidSexLabTimeout(String eventName, String requestIDText, Float numArg, Form sender)
    Int requestID = requestIDText as Int
    Utility.WaitMenuMode(SexLabIntentClaimTimeout)
    If ActiveSexLabSemanticIntent == "CreateMilkMaidSexLab" && ActiveSexLabIntentThreadID < 0 && ActiveSexLabIntentRequestID == requestID
        MMENewMilkMaid.TraceSexLabStop(8, "dedicated dialogue did not bind an exact SexLab thread before timeout", True)
        ClearSexLabIntent()
    EndIf
EndEvent

; Claim only the exact MME-started scene at the final event before SexLab resets
; Positions. Nonmatching scenes cannot consume or cancel the armed request.
Event OnNewMilkMaidSexLabEnding(String eventName, String threadIDText, Float numArg, Form sender)
    If !IsGroupSession()
        MMEDebug worker = OtherSexLabWorker(threadIDText as Int)
        If worker != None
            worker.OnNewMilkMaidSexLabEnding(eventName, threadIDText, numArg, sender)
            Return
        EndIf
    EndIf
    Int threadID = threadIDText as Int
    BFTraceSexLabBoundary("ending received", threadID)
    If threadID < 0
        Return
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None || milkController.SexLab == None
        BFTraceSexLabBoundary("ending skipped: framework missing", threadID)
        Return
    EndIf
    ; SexLab sends this event from the live thread controller itself. Prefer the
    ; sender so claim does not depend on a registry lookup during teardown.
    sslThreadController thread = sender as sslThreadController
    If thread == None
        thread = milkController.SexLab.GetController(threadID)
    EndIf
    If thread == None
        BFTraceSexLabBoundary("ending skipped: controller unavailable", threadID)
        Return
    EndIf
    ; Use a two-step assignment so the compiler does not emit an invalid
    ; None-to-Actor[] cast when the SexLab positions property is read.
    Actor[] positions
    positions = thread.Positions
    ; SexLab supplies a positions array for an active controller. Comparing an
    ; array with None makes this compiler emit an invalid array cast.
    If positions.Length < 2
        BFTraceSexLabBoundary("ending skipped: positions unavailable", threadID)
        Return
    EndIf
    MMELog.MasterDiagnostic("[MME BF SexLab Bus] ending snapshot | request=" + BFRequest + " | thread=" + threadID + " | controller tid=" + thread.tid + " | source=" + positions[0] + " | drinker=" + positions[1] + " | animation=" + thread.Animation)
    Bool elsieTaste = MMEElsieBreastfeeding.IsTasteAnimation(milkController, thread)
    Bool recognizedBreastfeeding = MMESexLabBreastfeedingBackend.IsBreastfeedingThread(milkController, thread, threadID) || elsieTaste
    If !recognizedBreastfeeding
        BFTraceSexLabBoundary("ending skipped: animation unrecognized", threadID)
        Return
    EndIf
    If elsieTaste && !MMEElsieBreastfeeding.IsEnabled()
        MMELog.MasterDiagnostic("[MME Extensions Elsie BF] ELV_Taste completion skipped: compatibility patch or Elsie milk-effects toggle is off | thread=" + threadID)
        Return
    EndIf
    String completionIntent = ""
    If ActiveSexLabSemanticIntent == "CreateMilkMaidSexLab" && ActiveSexLabIntentThreadID == threadID && ActiveSexLabIntentSource != None && ActiveSexLabIntentDrinker != None
        Actor milkSource = ActiveSexLabIntentSource
        Actor drinker = ActiveSexLabIntentDrinker
        If positions[0] == milkSource && positions[1] == drinker
            completionIntent = ActiveSexLabSemanticIntent
            LastNewMilkMaidSexLabBusThreadID = threadID
            MMENewMilkMaid.TraceSexLabStop(8, "exact bound AnimationEnding received | thread=" + ActiveSexLabIntentThreadID)
            MMENewMilkMaid.TraceSexLabStop(9, "bound thread, source/drinker, and breastfeeding animation confirmed")
            ObserveNewMilkMaidSexLabMode4(milkController)
        EndIf
    EndIf

    ; MME defines positions[0] as the milk source and positions[1] as the
    ; drinker. Reading them at AnimationEnding also covers MME's two original
    ; dialogue fragments, which launch SexLab without an Extensions marker.
    Actor completedSource = positions[0]
    Actor completedDrinker = positions[1]
    If IsGroupSession() && BFThread == threadID && BFSource == completedSource && BFDrinker == completedDrinker
        BFEnding = !BFCancelled
        BFTraceSexLabBoundary("ending verified", threadID)
    ElseIf IsGroupSession()
        BFTraceSexLabBoundary("ending skipped: owned actor order or thread mismatch", threadID)
    EndIf
    If elsieTaste && (!MMEElsieBreastfeeding.IsSafeParticipant(completedSource) || !MMEElsieBreastfeeding.IsSafeParticipant(completedDrinker) || completedSource == completedDrinker)
        MMELog.Alarm("[MME Extensions Elsie BF] ROUTE CLOG | ELV_Taste completed with invalid source/drinker actors | thread=" + threadID)
        Return
    EndIf
    Int index = 0
    While index < positions.Length
        Actor participant = positions[index]
        MMEAlertsSkyrimNet.ClearBreastfeedingPromptState(participant, threadID)
        index += 1
    EndWhile
    ; Registrar identity proves the animation, while MME's persistent source key
    ; proves this mod owns the gameplay completion. Do not animate an unrelated
    ; scene that happens to reuse either registrar.
    If StorageUtil.HasFloatValue(completedSource, "MME.MilkMaid.Level")
        If elsieTaste
            MMELog.MasterDiagnostic("[MME Extensions Elsie BF] ELV_Taste completion recognized | source=" + completedSource + " | drinker=" + completedDrinker + " | thread=" + threadID)
        EndIf
        CompleteBreastfeedingDrink(completedSource, completedDrinker, "SexLab", threadID, completionIntent)
        If elsieTaste
            MMELog.MasterDiagnostic("[MME Extensions Elsie BF] milk transaction handed off | thread=" + threadID)
        EndIf
    ElseIf elsieTaste
        MMELog.MasterDiagnostic("[MME Extensions Elsie BF] ELV_Taste completion skipped: position 0 is not an MME Milk Maid | source=" + completedSource + " | thread=" + threadID)
    EndIf
EndEvent

Function ObserveNewMilkMaidSexLabMode4(MilkQUEST milkController)
    If ActiveSexLabMMEStarted || milkController == None || ActiveSexLabIntentSource == None
        Return
    EndIf
    Spell passive = milkController.BeingMilkedPassive
    If passive != None && ActiveSexLabIntentSource.HasSpell(passive)
        ActiveSexLabMMEStarted = True
        MMENewMilkMaid.TraceSexLabStop(10, "MME Mode 4 observed")
    EndIf
EndFunction

; The original MME dialogue fragment remains the known-good owner of its
; StartSex call. Observe its result without replacing or invoking it again.
Function ObserveDialogueSexLabBreastfeeding(Actor milkSource, Actor drinker)
    Bool diagnostic = JsonUtil.GetIntValue(SettingsFile, "enableSexLabBreastfeedingDebug", 0) == 1
    SexLabAttemptSequence += 1
    Int requestID = SexLabAttemptSequence
    SexLabTrace(requestID, diagnostic, "REQUEST RECEIVED | ENTRY ROUTE=DIALOGUE | source=" + GetActorName(milkSource) + " " + milkSource + " | drinker=" + GetActorName(drinker) + " " + drinker)
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkSource == None || drinker == None
        SexLabTrace(requestID, diagnostic, "FAIL: dialogue source or drinker did not resolve")
        Return
    ElseIf milkController == None || milkController.SexLab == None
        SexLabTrace(requestID, diagnostic, "FAIL: MME/SexLab framework unavailable")
        Return
    EndIf
    SexLabTrace(requestID, diagnostic, "SOURCE RESOLVED | DRINKER RESOLVED | SEXLAB AVAILABLE")
    If !MMESexLabBreastfeedingBackend.IsAvailable(milkController)
        SexLabTrace(requestID, diagnostic, "FAIL: no compatible breastfeeding scenes | backend=" + MMESexLabBreastfeedingBackend.GetBackendName())
        Return
    EndIf
    SexLabTrace(requestID, diagnostic, "SCENES AVAILABLE | backend=" + MMESexLabBreastfeedingBackend.GetBackendName())
    Int checks = 0
    While checks < 20 && (!milkController.SexLab.IsActorActive(milkSource) || !milkController.SexLab.IsActorActive(drinker))
        Utility.Wait(0.1)
        checks += 1
    EndWhile
    If !milkController.SexLab.IsActorActive(milkSource) || !milkController.SexLab.IsActorActive(drinker)
        SexLabTrace(requestID, diagnostic, "FAIL: dialogue SexLab startup not confirmed")
        Return
    EndIf
    sslThreadController thread = milkController.SexLab.GetActorController(milkSource)
    If thread == None || thread.Positions == None || thread.Positions.Find(drinker) < 0
        SexLabTrace(requestID, diagnostic, "FAIL: dialogue SexLab controller did not contain expected pair")
        Return
    EndIf
    Int threadID = thread.tid
    If !MMESexLabBreastfeedingBackend.IsBreastfeedingThread(milkController, thread, threadID)
        SexLabTrace(requestID, diagnostic, "FAIL: dialogue scene is not recognized by backend=" + MMESexLabBreastfeedingBackend.GetBackendName())
        Return
    EndIf
    MMEAlertsSkyrimNet.SetBreastfeedingPromptState(milkSource, "source", threadID)
    MMEAlertsSkyrimNet.SetBreastfeedingPromptState(drinker, "drinker", threadID)
    SexLabTrace(requestID, diagnostic, "SEXLAB START CONFIRMED | SESSION ACTIVE | thread=" + threadID)
    Spell passive = milkController.BeingMilkedPassive
    checks = 0
    While checks < 30 && passive != None && !milkSource.HasSpell(passive)
        Utility.Wait(0.1)
        checks += 1
    EndWhile
    If passive != None && milkSource.HasSpell(passive)
        SexLabTrace(requestID, diagnostic, "MME START CONFIRMED | Mode4 passive active")
    Else
        SexLabTrace(requestID, diagnostic, "FAIL: MME Mode4 did not begin after dialogue SexLab startup")
    EndIf
EndFunction

Event OnSexLabBreastfeedingEnd(String eventName, String threadIDText, Float numArg, Form sender)
    If !IsGroupSession()
        MMEDebug worker = OtherSexLabWorker(threadIDText as Int)
        If worker != None
            worker.OnSexLabBreastfeedingEnd(eventName, threadIDText, numArg, sender)
            Return
        EndIf
    EndIf
    Int threadID = threadIDText as Int
    If threadID < 0
        Return
    EndIf

    ; AnimationEnding stored the drinker while Positions were still live. Clear
    ; before publishing the asynchronous request so a duplicate AnimationEnd
    ; cannot dispatch the same idle twice.
    If threadID == PendingSexLabBreastfeedingAnimationThreadID
        ; Compatibility cleanup for a save made by the short-lived build that
        ; queued a post-breastfeeding cup idle. No new request is dispatched.
        ClearPendingSexLabBreastfeedingAnimation()
    EndIf

    If BFIsBusy() && BFBackend != "OStim" && BFThread == threadID
        BFTraceSexLabBoundary("end received", threadID)
        String endReason = "SexLab scene ended"
        If BFCancelled
            endReason = "SexLab scene ended after cancellation"
        ElseIf !BFEnding
            endReason = "SexLab ended without verified ending callback"
        EndIf
        BFTerminal(BFEnding && !BFCancelled, endReason)
    EndIf
    If ActiveSexLabSemanticIntent == "" || threadID != ActiveSexLabIntentThreadID
        Return
    EndIf

    ; Ownership was proven at AnimationEnding. AnimationEnd runs only after
    ; SexLab resets Positions, so consume the stored transaction identity and
    ; never ask the dead controller for actors here.
    Actor semanticSource = ActiveSexLabIntentSource
    Actor semanticDrinker = ActiveSexLabIntentDrinker
    String semanticIntent = ActiveSexLabSemanticIntent
    Bool mmeProcessed = ActiveSexLabMMEStarted
    MMENewMilkMaid.TraceSexLabStop(11, "exact AnimationEnd received | thread=" + threadID)
    MMENewMilkMaid.TraceSexLabStop(12, "stored completion ownership confirmed")
    ; Clear before handoff so a duplicate event cannot reuse this completion.
    ClearSexLabIntent()
    If semanticIntent == "CreateMilkMaid"
        MMENewMilkMaid.TraceStep("scene complete")
    EndIf
    MMENewMilkMaid.HandleBreastfeedingCompleted(semanticSource, semanticDrinker, semanticIntent, mmeProcessed)
EndEvent

Bool Function SexLabIntentStillOwned()
    If ActiveSexLabSemanticIntent == "" || ActiveSexLabIntentThreadID < 0
        Return False
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None || milkController.SexLab == None
        Return False
    EndIf
    Return milkController.SexLab.GetController(ActiveSexLabIntentThreadID) != None && ActiveSexLabIntentSource != None && ActiveSexLabIntentDrinker != None
EndFunction

Function RecoverSexLabIntentAfterLoad()
    If ActiveSexLabSemanticIntent == ""
        Return
    EndIf
    If !SexLabIntentStillOwned()
        MMENewMilkMaid.TraceStep("discarded stale SexLab transaction after load", True)
        ClearSexLabIntent()
        Return
    EndIf
    MMEAlertsSkyrimNet.SetBreastfeedingPromptState(ActiveSexLabIntentSource, "source", ActiveSexLabIntentThreadID)
    MMEAlertsSkyrimNet.SetBreastfeedingPromptState(ActiveSexLabIntentDrinker, "drinker", ActiveSexLabIntentThreadID)
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Spell passive = milkController.BeingMilkedPassive
    ActiveSexLabMMEStarted = passive != None && ActiveSexLabIntentSource.HasSpell(passive)
    MMENewMilkMaid.TraceStep("resumed owned SexLab transaction after load")
EndFunction

; Existing saves do not rerun this quest's OnInit after a script upgrade. Every
; entry and load therefore repairs the three listeners idempotently.
Function EnsureNewMilkMaidSexLabListeners(Bool report = False)
    UnregisterForModEvent("AnimationEnding")
    UnregisterForModEvent("AnimationEnd")
    UnregisterForModEvent("MMEExtensionsNewMilkMaidSexLabTimeout")
    RegisterForModEvent("AnimationEnding", "OnNewMilkMaidSexLabEnding")
    RegisterForModEvent("AnimationEnd", "OnSexLabBreastfeedingEnd")
    RegisterForModEvent("MMEExtensionsNewMilkMaidSexLabTimeout", "OnNewMilkMaidSexLabTimeout")
    If report
        Debug.Notification(MMELocalization.Text("NMM SexLab bus listeners refreshed"))
        MMELog.Diagnostic("[MME Extensions New Milkmaid SexLab] listeners refreshed: AnimationEnding + AnimationEnd + timeout")
    EndIf
EndFunction

Function EnsureBreastfeedingAnimationListener()
    UnregisterForModEvent(BreastfeedingAnimationEvent)
    RegisterForModEvent(BreastfeedingAnimationEvent, "OnBreastfeedingDrinkAnimation")
EndFunction

Function RememberSexLabBreastfeedingAnimation(Actor drinker, Int threadID, String semanticIntent)
    If drinker == None || threadID < 0
        MMELog.Alarm("[MME Extensions BF Animation] FAILURE: SexLab completion could not retain its drinker/thread")
        Return
    EndIf
    If PendingSexLabBreastfeedingAnimationThreadID >= 0 && PendingSexLabBreastfeedingAnimationThreadID != threadID
        MMELog.Alarm("[MME Extensions BF Animation] FAILURE: SexLab thread " + threadID + " completed while thread " + PendingSexLabBreastfeedingAnimationThreadID + " was still awaiting AnimationEnd; second idle skipped")
        Return
    EndIf
    PendingSexLabBreastfeedingAnimationDrinker = drinker
    PendingSexLabBreastfeedingAnimationThreadID = threadID
    PendingSexLabBreastfeedingAnimationIntent = semanticIntent
EndFunction

Function ClearPendingSexLabBreastfeedingAnimation()
    PendingSexLabBreastfeedingAnimationDrinker = None
    PendingSexLabBreastfeedingAnimationThreadID = -1
    PendingSexLabBreastfeedingAnimationIntent = ""
EndFunction

Function RecoverBreastfeedingAnimationAfterLoad()
    If PendingSexLabBreastfeedingAnimationThreadID < 0
        Return
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None || milkController.SexLab == None || milkController.SexLab.GetController(PendingSexLabBreastfeedingAnimationThreadID) == None
        ClearPendingSexLabBreastfeedingAnimation()
    EndIf
EndFunction

Function RecordNewMilkMaidSexLabBusStop(Int stopNumber, String busMessage, Bool failed = False, Bool blocked = False)
    If stopNumber == 1
        LastNewMilkMaidSexLabBusThreadID = -1
        LastNewMilkMaidSexLabBusFailure = "none"
    EndIf
    LastNewMilkMaidSexLabBusStop = stopNumber
    LastNewMilkMaidSexLabBusMessage = busMessage
    If failed
        LastNewMilkMaidSexLabBusState = "FAILED"
        LastNewMilkMaidSexLabBusFailure = MMELocalization.Text("stop ") + stopNumber + ": " + busMessage
    ElseIf blocked
        LastNewMilkMaidSexLabBusState = "BLOCKED"
    ElseIf stopNumber >= 16
        LastNewMilkMaidSexLabBusState = "COMPLETE"
    Else
        LastNewMilkMaidSexLabBusState = "RUNNING"
    EndIf
EndFunction

String Function GetNewMilkMaidSexLabBusState()
    Return LastNewMilkMaidSexLabBusState
EndFunction

String Function GetNewMilkMaidSexLabBusStop()
    If LastNewMilkMaidSexLabBusStop <= 0
        Return "none"
    EndIf
    Return LastNewMilkMaidSexLabBusStop + " | " + LastNewMilkMaidSexLabBusMessage
EndFunction

String Function GetNewMilkMaidSexLabBusFailure()
    Return LastNewMilkMaidSexLabBusFailure
EndFunction

Function ShowNewMilkMaidSexLabBusReport()
    String report = MMELocalization.Text("NMM Bus ") + LastNewMilkMaidSexLabBusState + MMELocalization.Text(" | stop ") + LastNewMilkMaidSexLabBusStop + " | " + LastNewMilkMaidSexLabBusMessage
    If LastNewMilkMaidSexLabBusState == "FAILED"
        report = MMELocalization.Text("NMM Bus FAILED | ") + LastNewMilkMaidSexLabBusFailure
    ElseIf LastNewMilkMaidSexLabBusState == "BLOCKED"
        report = MMELocalization.Text("NMM Bus BLOCKED | stop ") + LastNewMilkMaidSexLabBusStop + " | " + LastNewMilkMaidSexLabBusMessage
    EndIf
    Debug.Notification(report)
    ; This is a sparse, explicitly requested audit result, so it remains useful
    ; without requiring any of the continuous diagnostic trace toggles.
    MMELog.Status("[MME Extensions New Milkmaid SexLab] " + report + " | thread=" + LastNewMilkMaidSexLabBusThreadID)
EndFunction

Function RecordBlacksmithDialogueBusStop(Int stopNumber, String busMessage, Bool failed = False, Bool blocked = False, Bool waiting = False, Bool completed = False, Bool writeTrace = False)
    If stopNumber == 1
        LastBlacksmithDialogueBusFailure = "none"
    EndIf
    LastBlacksmithDialogueBusStop = stopNumber
    LastBlacksmithDialogueBusMessage = busMessage
    If failed
        LastBlacksmithDialogueBusState = "FAILED"
        LastBlacksmithDialogueBusFailure = MMELocalization.Text("stop ") + stopNumber + "/13: " + busMessage
    ElseIf blocked
        LastBlacksmithDialogueBusState = "BLOCKED"
    ElseIf waiting
        LastBlacksmithDialogueBusState = "WAITING"
    ElseIf completed || stopNumber >= 13
        LastBlacksmithDialogueBusState = "COMPLETE"
    Else
        LastBlacksmithDialogueBusState = "RUNNING"
    EndIf
    If writeTrace
        MMELog.Diagnostic("[MME Extensions Blacksmith Bus] stop " + stopNumber + "/13 | " + LastBlacksmithDialogueBusState + " | " + busMessage)
    EndIf
EndFunction

String Function GetBlacksmithDialogueBusState()
    Return LastBlacksmithDialogueBusState
EndFunction

String Function GetBlacksmithDialogueBusStop()
    If LastBlacksmithDialogueBusStop <= 0
        Return "none"
    EndIf
    Return LastBlacksmithDialogueBusStop + "/13 | " + LastBlacksmithDialogueBusMessage
EndFunction

String Function GetBlacksmithDialogueBusFailure()
    Return LastBlacksmithDialogueBusFailure
EndFunction

Function ShowBlacksmithDialogueBusReport(Bool useMessageBox = False)
    String report = MMELocalization.Text("Blacksmith Bus ") + LastBlacksmithDialogueBusState + MMELocalization.Text(" | stop ") + LastBlacksmithDialogueBusStop + "/13 | " + LastBlacksmithDialogueBusMessage
    If LastBlacksmithDialogueBusState == "FAILED"
        report = MMELocalization.Text("Blacksmith Bus FAILED | ") + LastBlacksmithDialogueBusFailure
    EndIf
    If useMessageBox
        Debug.MessageBox(report)
    Else
        Debug.Notification(report)
    EndIf
    MMELog.Diagnostic("[MME Extensions Blacksmith Bus] " + report)
EndFunction

Function RecordAlchemistDialogueBusStop(Int stopNumber, String busMessage, Bool failed = False, Bool blocked = False, Bool waiting = False, Bool completed = False, Bool writeTrace = False)
    If stopNumber == 1
        LastAlchemistDialogueBusFailure = "none"
    EndIf
    LastAlchemistDialogueBusStop = stopNumber
    LastAlchemistDialogueBusMessage = busMessage
    If failed
        LastAlchemistDialogueBusState = "FAILED"
        LastAlchemistDialogueBusFailure = MMELocalization.Text("stop ") + stopNumber + "/13: " + busMessage
    ElseIf blocked
        LastAlchemistDialogueBusState = "BLOCKED"
    ElseIf waiting
        LastAlchemistDialogueBusState = "WAITING"
    ElseIf completed || stopNumber >= 13
        LastAlchemistDialogueBusState = "COMPLETE"
    Else
        LastAlchemistDialogueBusState = "RUNNING"
    EndIf
    If writeTrace
        MMELog.Diagnostic("[MME Extensions Alchemist Bus] stop " + stopNumber + "/13 | " + LastAlchemistDialogueBusState + " | " + busMessage)
    EndIf
EndFunction

String Function GetAlchemistDialogueBusState()
    Return LastAlchemistDialogueBusState
EndFunction

String Function GetAlchemistDialogueBusStop()
    If LastAlchemistDialogueBusStop <= 0
        Return "none"
    EndIf
    Return LastAlchemistDialogueBusStop + "/13 | " + LastAlchemistDialogueBusMessage
EndFunction

String Function GetAlchemistDialogueBusFailure()
    Return LastAlchemistDialogueBusFailure
EndFunction

Function ShowAlchemistDialogueBusReport(Bool useMessageBox = False)
    String report = MMELocalization.Text("Alchemist Bus ") + LastAlchemistDialogueBusState + MMELocalization.Text(" | stop ") + LastAlchemistDialogueBusStop + "/13 | " + LastAlchemistDialogueBusMessage
    If LastAlchemistDialogueBusState == "FAILED"
        report = MMELocalization.Text("Alchemist Bus FAILED | ") + LastAlchemistDialogueBusFailure
    EndIf
    If useMessageBox
        Debug.MessageBox(report)
    Else
        Debug.Notification(report)
    EndIf
    MMELog.Diagnostic("[MME Extensions Alchemist Bus] " + report)
EndFunction

Function RecordMageDialogueBusStop(Int stopNumber, String busMessage, Bool failed = False, Bool blocked = False, Bool waiting = False, Bool completed = False, Bool writeTrace = False)
    If stopNumber == 1
        LastMageDialogueBusFailure = "none"
    EndIf
    LastMageDialogueBusStop = stopNumber
    LastMageDialogueBusMessage = busMessage
    If failed
        LastMageDialogueBusState = "FAILED"
        LastMageDialogueBusFailure = MMELocalization.Text("stop ") + stopNumber + "/13: " + busMessage
    ElseIf blocked
        LastMageDialogueBusState = "BLOCKED"
    ElseIf waiting
        LastMageDialogueBusState = "WAITING"
    ElseIf completed || stopNumber >= 13
        LastMageDialogueBusState = "COMPLETE"
    Else
        LastMageDialogueBusState = "RUNNING"
    EndIf
    If writeTrace
        MMELog.Diagnostic("[MME Extensions Mage Bus] stop " + stopNumber + "/13 | " + LastMageDialogueBusState + " | " + busMessage)
    EndIf
EndFunction

String Function GetMageDialogueBusState()
    Return LastMageDialogueBusState
EndFunction

String Function GetMageDialogueBusStop()
    If LastMageDialogueBusStop <= 0
        Return "none"
    EndIf
    Return LastMageDialogueBusStop + "/13 | " + LastMageDialogueBusMessage
EndFunction

String Function GetMageDialogueBusFailure()
    Return LastMageDialogueBusFailure
EndFunction

Function ShowMageDialogueBusReport(Bool useMessageBox = False)
    String report = MMELocalization.Text("Mage Bus ") + LastMageDialogueBusState + MMELocalization.Text(" | stop ") + LastMageDialogueBusStop + "/13 | " + LastMageDialogueBusMessage
    If LastMageDialogueBusState == "FAILED"
        report = MMELocalization.Text("Mage Bus FAILED | ") + LastMageDialogueBusFailure
    EndIf
    If useMessageBox
        Debug.MessageBox(report)
    Else
        Debug.Notification(report)
    EndIf
    MMELog.Diagnostic("[MME Extensions Mage Bus] " + report)
EndFunction

Function ClearSexLabIntent()
    If ActiveSexLabIntentRequestID > 0
        ReleaseSexLabPair(ActiveSexLabIntentSource, ActiveSexLabIntentDrinker, ActiveSexLabIntentRequestID)
    EndIf
    ActiveSexLabIntentThreadID = -1
    ActiveSexLabIntentSource = None
    ActiveSexLabIntentDrinker = None
    ActiveSexLabSemanticIntent = ""
    ActiveSexLabMMEStarted = False
    ActiveSexLabIntentRequestID = 0
EndFunction

Bool Function IsOriginalMMESexLabBreastfeedingAvailable(MilkQUEST milkController) Global
    Return MMESexLabBreastfeedingBackend.IsAvailable(milkController)
EndFunction

; The native MME SexLab hook and the OStim parity adapter equip basic milk at
; scene start. Suppress that equip from the ordinary drink transaction so it
; cannot add the Extensions bonus early or trigger narration, animation, or a
; drink notification. The validated scene-end path below owns the two effects.
Bool Function ShouldSuppressBreastfeedingDrink(Actor drinker)
    If !IsGroupSession()
        MMEBreastfeedingSession worker = MMEGroupShoutController.WorkerForActor(drinker)
        If worker != None
            Return worker.ShouldSuppressBreastfeedingDrink(drinker)
        EndIf
    EndIf
    If drinker == None
        Return False
    EndIf
    If ActiveSession && ActiveDrinker == drinker
        Return True
    EndIf
    ; The dialogue observer may still be waiting for SexLab startup when MME's
    ; AnimationStart hook equips the milk. Inspect the live animation as a
    ; race-free fallback instead of depending only on our later role marker.
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController != None && milkController.SexLab != None && milkController.SexLab.IsActorActive(drinker)
        sslThreadController thread = milkController.SexLab.GetActorController(drinker)
        If thread != None
            If thread.HasTag("Breastfeeding")
                Return True
            EndIf
            If MMESexLabBreastfeedingBackend.IsBreastfeedingThread(milkController, thread, thread.tid) || (MMEElsieBreastfeeding.IsEnabled() && MMEElsieBreastfeeding.IsTasteAnimation(milkController, thread))
                Return True
            EndIf
        EndIf
    EndIf
    Return StorageUtil.GetStringValue(drinker, SexLabRoleKey, "") == "drinker" && StorageUtil.GetIntValue(drinker, SexLabThreadKey, -1) >= 0
EndFunction

; Commits one verified scene-end drink. This deliberately bypasses
; MMEDrinkTracker's potion transaction: MME already equips a basic milk at
; scene start and ShouldSuppressBreastfeedingDrink prevents that synthetic
; equip from applying these effects early or twice.
Bool Function CompleteBreastfeedingDrink(Actor milkSource, Actor drinker, String backend, Int threadID, String semanticIntent = "")
    String configFile = "/MMEAlerts/Settings"
    Bool diagnostic = JsonUtil.GetIntValue(configFile, "enableBreastfeedingMilkEffectsDebug", 0) == 1
    If milkSource == None || drinker == None || milkSource == drinker
        MMELog.Alarm("[MME Extensions BF Drink] FAILURE: verified " + backend + " completion had invalid source/drinker actors | thread=" + threadID)
        Return False
    EndIf
    If !StorageUtil.HasFloatValue(milkSource, "MME.MilkMaid.Level")
        BreastfeedingDrinkReport(diagnostic, "ignored non-MME source | backend=" + backend + " | thread=" + threadID)
        Return False
    EndIf
    Bool sameAbortedBackend = (backend == "OStim" && BFAbortedBackend == "OStim") || (backend == "SexLab" && BFAbortedBackend != "OStim")
    If threadID == BFAbortedThread && milkSource == BFAbortedSource && drinker == BFAbortedDrinker && sameAbortedBackend && Utility.GetCurrentRealTime() - BFAbortedAt < 10.0
        Return False
    EndIf
    Bool shoutRoute = False
    If BFIsBusy() && BFThread == threadID && BFSource == milkSource && BFDrinker == drinker && ((backend == "OStim" && BFBackend == "OStim") || (backend == "SexLab" && BFBackend != "OStim"))
        If !MMEShoutBreastfeedingBridge.Safe(milkSource) || !MMEShoutBreastfeedingBridge.Safe(drinker) || BFEpoch != MMEExtensionsNative.GetMovementSlapSession()
            BFCancelled = True
            Return False
        EndIf
        If BFState != "started" || BFCancelled || !BFMMEStarted
            Return False
        EndIf
        BFEnding = True
        shoutRoute = BFCaller == "Shout"
        If shoutRoute && (!MMEShoutBreastfeedingBridge.IsEnabled() || JsonUtil.GetIntValue(SettingsFile, "enableShoutBreastfeedingEffects", 1) != 1)
            Return False
        EndIf
    EndIf
    If ClaimBreastfeedingCompletion(drinker, backend, threadID)
        BreastfeedingDrinkReport(diagnostic, "duplicate completion suppressed | backend=" + backend + " | thread=" + threadID)
        Return False
    EndIf
    If JsonUtil.GetIntValue(configFile, "enableBreastfeedingMilkEffects", 1) != 1
        BreastfeedingDrinkReport(diagnostic, "skipped | toggle off | backend=" + backend + " | thread=" + threadID)
        Return False
    EndIf

    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Form basicMilk = None
    If milkController != None && milkController.MME_Milk_Basic != None
        basicMilk = milkController.MME_Milk_Basic.GetAt(0)
    EndIf
    If basicMilk == None
        MMELog.Alarm("[MME Extensions BF Drink] FAILURE: MME basic milk form did not resolve after verified " + backend + " completion")
        Return False
    EndIf

    ; Breastfeeding counts as ordinary MME milk, never Lactacid. Disabling the
    ; drink-attempt marker prevents armor/overflow follow-up outside this scope.
    Bool isMilkMaid = StorageUtil.HasFloatValue(drinker, "MME.MilkMaid.Level")
    Float milkAdded = MMEMilkBoost.ApplyMilkDrinkBonusForActor(drinker, 1, False, False)
    Int arousalBefore = MMEArousalBridge.GetCurrentArousal(drinker)
    Bool arousalSent = MMEArousalBridge.ApplyMilkDrinkArousalForActor(drinker, basicMilk, False)
    Float arousalAdded = 0.0
    If arousalSent
        arousalAdded = JsonUtil.GetFloatValue(configFile, "milkDrinkArousal", 10.0)
        If arousalAdded < 0.0
            arousalAdded = 0.0
        ElseIf arousalAdded > 100.0
            arousalAdded = 100.0
        EndIf
        If arousalBefore >= 0 && arousalBefore as Float + arousalAdded > 100.0
            arousalAdded = 100.0 - arousalBefore as Float
        EndIf
    EndIf

    String actorLabel = "NPC"
    If drinker == Game.GetPlayer()
        actorLabel = "Player"
    EndIf
    String result = actorLabel + MMELocalization.Text(" | milk +") + milkAdded
    If !isMilkMaid
        result += MMELocalization.Text(" | not Milk Maid")
    EndIf
    result += MMELocalization.Text(" | arousal +") + arousalAdded
    String renderedReaction = MMENPCDrinkDialogue.BuildBreastfeedingReaction(milkSource, drinker, isMilkMaid, milkAdded, arousalSent)
    If renderedReaction == ""
        MMELog.Alarm("[MME Extensions BF Drink] FAILURE: verified " + backend + " completion produced a blank JSON reaction")
        Return False
    EndIf
    MMEMilkDrinkEffects.PlayDrinkReaction(drinker, diagnostic)
    If !shoutRoute
        MMENPCDrinkDialogue.ShowBreastfeedingNotification(drinker, isMilkMaid, renderedReaction)
    EndIf
    ; Refresh only the Skyrim.Net action gate. Dialogue remains callable, while
    ; completion narration cannot recursively request another breastfeeding scene.
    MMESkyrimNetVoiceControls.MarkBreastfeedingActionCooldown()
    Bool conversionRoute = semanticIntent == "CreateMilkMaid" || semanticIntent == "CreateMilkMaidSexLab"
    If !conversionRoute && !shoutRoute
        If drinker == Game.GetPlayer()
            MMEAlertsSkyrimNet.NarratePlayerMilkDrink(drinker, basicMilk, renderedReaction)
        Else
            MMEAlertsSkyrimNet.NarrateNPCMilkDrink(drinker, False, renderedReaction, False, isMilkMaid)
        EndIf
    EndIf
    result += MMELocalization.Text(" | reaction complete | backend=") + backend + MMELocalization.Text(" | thread=") + threadID
    If conversionRoute
        result += MMELocalization.Text(" | conversion narration reserved")
    EndIf
    BreastfeedingDrinkReport(diagnostic, result)
    Return True
EndFunction

; Retained as a save-compatible no-op. Breastfeeding has no inventory drink and
; therefore must not use Skyrim's cup-bearing IdleDrink. Ordinary inventory and
; dialogue milk drinks continue to use MMEDrinkAnimation/MMEMinorAnimations.
Function QueueBreastfeedingDrinkAnimation(Actor drinker, String backend, Int threadID, String semanticIntent)
EndFunction

; Compatibility sink for a request already queued before this update was
; installed. Intentionally performs no animation and writes no failure alarm.
Event OnBreastfeedingDrinkAnimation(Form drinkerForm, String context, Float duration)
EndEvent

; Returns true only for a duplicate. The short time window permits backend
; thread-slot reuse while collapsing paired/legacy end callbacks for one scene.
Bool Function ClaimBreastfeedingCompletion(Actor drinker, String backend, Int threadID)
    Float now = Utility.GetCurrentRealTime()
    Bool duplicate = LastBreastfeedingCompletionDrinker == drinker && LastBreastfeedingCompletionBackend == backend && LastBreastfeedingCompletionThreadID == threadID && LastBreastfeedingCompletionTime >= 0.0 && now >= LastBreastfeedingCompletionTime && now - LastBreastfeedingCompletionTime < 5.0
    If duplicate
        Return True
    EndIf
    LastBreastfeedingCompletionDrinker = drinker
    LastBreastfeedingCompletionBackend = backend
    LastBreastfeedingCompletionThreadID = threadID
    LastBreastfeedingCompletionTime = now
    Return False
EndFunction

Function BreastfeedingDrinkReport(Bool enabled, String result) Global
    If enabled
        MMELog.Diagnostic("[MME Extensions BF Drink] " + result)
        Debug.Notification(MMELocalization.Text("BF Drink: ") + result)
    EndIf
EndFunction

String Function SexLabPairFailure(Actor milkSource, Actor drinker, MilkQUEST milkController, String caller = "Unknown")
    If milkSource == None
        Return "source actor is None"
    ElseIf drinker == None
        Return "drinker actor is None"
    ElseIf milkSource == drinker
        Return "source and drinker are the same actor"
    ElseIf milkController == None || milkController.SexLab == None || milkController.SexLab.AnimSlots == None
        Return "MME/SexLab framework unavailable"
    ElseIf !MMEShoutBreastfeedingBridge.IsSourceEligible(milkSource, caller)
        Return "source is not eligible for this breastfeeding route"
    ElseIf milkSource.IsDead() || milkSource.IsDisabled() || !milkSource.Is3DLoaded()
        Return "source is dead, disabled, or unloaded"
    ElseIf drinker.IsDead() || drinker.IsDisabled() || !drinker.Is3DLoaded()
        Return "drinker is dead, disabled, or unloaded"
    ElseIf milkSource.IsChild()
        Return "source is a child actor"
    ElseIf drinker.IsChild()
        Return "drinker is a child actor"
    ElseIf milkSource.GetParentCell() == None || milkSource.GetParentCell() != drinker.GetParentCell()
        Return "source and drinker are not in the same valid cell"
    ElseIf milkSource.IsInCombat()
        Return "source is in combat"
    ElseIf drinker.IsInCombat()
        Return "drinker is in combat"
    ElseIf milkController.SexLab.IsActorActive(milkSource)
        Return "source already active in SexLab"
    ElseIf milkController.SexLab.IsActorActive(drinker)
        Return "drinker already active in SexLab"
    ElseIf MMEOStimIntegration.IsActorInScene(milkSource)
        Return "source already active in OStim"
    ElseIf MMEOStimIntegration.IsActorInScene(drinker)
        Return "drinker already active in OStim"
    EndIf
    Return ""
EndFunction

Bool Function AcquireSexLabActor(Actor target, Int requestID)
    If target == None
        Return False
    EndIf
    If StorageUtil.HasIntValue(target, SexLabLockKey)
        Float now = Utility.GetCurrentRealTime()
        Float lockedAt = StorageUtil.GetFloatValue(target, SexLabLockTimeKey, -1.0)
        ; Real-time resets across game sessions. Also expire an interrupted
        ; startup after ten seconds so save/load or a killed stack cannot strand it.
        If lockedAt < 0.0 || now < lockedAt || now - lockedAt > 10.0
            StorageUtil.UnsetIntValue(target, SexLabLockKey)
            StorageUtil.UnsetFloatValue(target, SexLabLockTimeKey)
        Else
            Return False
        EndIf
    EndIf
    StorageUtil.SetIntValue(target, SexLabLockKey, requestID)
    StorageUtil.SetFloatValue(target, SexLabLockTimeKey, Utility.GetCurrentRealTime())
    Return StorageUtil.GetIntValue(target, SexLabLockKey, 0) == requestID
EndFunction

Function ReleaseSexLabActor(Actor target, Int requestID)
    If target != None && StorageUtil.GetIntValue(target, SexLabLockKey, 0) == requestID
        StorageUtil.UnsetIntValue(target, SexLabLockKey)
        StorageUtil.UnsetFloatValue(target, SexLabLockTimeKey)
    EndIf
EndFunction

Function ReleaseSexLabPair(Actor milkSource, Actor drinker, Int requestID)
    ReleaseSexLabActor(milkSource, requestID)
    ReleaseSexLabActor(drinker, requestID)
EndFunction

Function SexLabTrace(Int requestID, Bool enabled, String traceText)
    If enabled
        MMELog.Diagnostic("[MME SexLab #" + requestID + "] " + traceText)
    EndIf
EndFunction

Bool Function StartBreastfeeding(Actor milkSource, Actor drinker, Bool callerDiagnostic = False, String caller = "Unknown", String semanticIntent = "")
    If !GroupReservationAllows(milkSource, drinker)
        MMELog.MasterDiagnostic("[MME Group Shout] request skipped | actor reserved by another session")
        Return False
    EndIf
    Bool diagnostic = callerDiagnostic || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableOStimDebug", 0) == 1
    AttemptSequence += 1
    Int attemptID = AttemptSequence
    String requestTrace = "caller=" + caller
    If semanticIntent != ""
        requestTrace += " | semantic intent=" + semanticIntent
    EndIf
    TraceAttempt(attemptID, diagnostic, requestTrace + " | normalized source=" + GetActorName(milkSource) + " | normalized drinker=" + GetActorName(drinker))

    ; Reject duplicate requests before any scene or MME work begins.
    If ActiveSession
        TraceAttempt(attemptID, diagnostic, "rejected: breastfeeding session already active | active session=#" + ActiveSessionID)
        Return False
    EndIf
    If !MMEAlertsController.IsExtensionsEnabled()
        TraceAttempt(attemptID, diagnostic, "rejected: MME Extensions is disabled")
        Return False
    EndIf
    If !MMEOStimBreastfeeding.IsOStimDetected()
        TraceAttempt(attemptID, diagnostic, "rejected: OStim not detected")
        Return False
    EndIf
    If !MMEOStimIntegration.IsSupportedVersion()
        TraceAttempt(attemptID, diagnostic, "rejected: OStim 7.2 or newer is required")
        Return False
    EndIf
    If JsonUtil.GetIntValue(SettingsFile, "enableOStimBreastfeeding", 0) != 1
        TraceAttempt(attemptID, diagnostic, "rejected: OStim breastfeeding toggle is off")
        Return False
    EndIf
    If milkSource == None || drinker == None || milkSource == drinker
        TraceAttempt(attemptID, diagnostic, "OStim preflight actors valid=FAIL")
        Return False
    EndIf

    Actor[] actors = new Actor[2]
    ; OStim action actor 0 drinks from target actor 1.
    actors[0] = drinker
    actors[1] = milkSource
    Bool playerIsActor0 = actors[0] == Game.GetPlayer()
    Bool playerIsActor1 = actors[1] == Game.GetPlayer()
    Bool suppressPlayerControl = playerIsActor0 || playerIsActor1
    ; Match OStimNet's established default for a bounded nonsexual scene while
    ; allowing the dedicated duration to be configured independently of MME.
    Float sceneDuration = JsonUtil.GetFloatValue(SettingsFile, "ostimBreastfeedingDuration", 20.0)
    If sceneDuration < 5.0
        sceneDuration = 5.0
    ElseIf sceneDuration > 60.0
        sceneDuration = 60.0
    EndIf
    String traceContext = "BF #" + attemptID + " "
    TraceAttempt(attemptID, diagnostic, "roles actor0/drinker=" + GetActorName(actors[0]) + " | actor1/source=" + GetActorName(actors[1]) + " | player actor0=" + playerIsActor0 + " | player actor1=" + playerIsActor1)
    If !MMEOStimIntegration.ValidatePairForCommit(actors, diagnostic, True, traceContext)
        TraceAttempt(attemptID, diagnostic, "OStim preflight=FAIL; see preceding reason")
        Return False
    EndIf
    TraceAttempt(attemptID, diagnostic, "OStim preflight actors/same-cell/busy/combat/VerifyActors=PASS")

    String sceneID = MMEOStimIntegration.FindSemanticScene(actors, 0, 1, "suckingnipples", diagnostic, traceContext)
    If sceneID == ""
        TraceAttempt(attemptID, diagnostic, "scene selection=FAIL")
        Return False
    EndIf
    TraceAttempt(attemptID, diagnostic, "scene selected=" + sceneID)

    ; Recheck after scene search at the final builder commit boundary.
    If !MMEOStimIntegration.ValidatePairForCommit(actors, diagnostic, True, traceContext)
        TraceAttempt(attemptID, diagnostic, "commit revalidation=FAIL")
        Return False
    EndIf

    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Spell passiveSpell = None
    If milkController != None
        passiveSpell = milkController.BeingMilkedPassive
    EndIf
    BeginSession(attemptID, caller, semanticIntent, milkSource, drinker, passiveSpell, sceneID, diagnostic)
    String metadata = "MMEExtensions,Breastfeeding"
    If IsGroupSession()
        metadata += ",GroupShout"
    EndIf
    Int threadID = MMEOStimIntegration.StartManualScene(actors, sceneID, metadata, suppressPlayerControl, sceneDuration, diagnostic, traceContext)
    If threadID < 0
        If !IsGroupSession()
            MMELog.Alarm("[MME Extensions OStim] FAILURE | BF #" + attemptID + " | builder accepted preflight but did not start a thread")
        Else
            MMELog.MasterDiagnostic("[MME Group Shout] backend declined startup | source=" + milkSource + " | drinker=" + drinker)
        EndIf
        EndSession("OStim builder start rejected")
        Return False
    EndIf
    ActiveThreadID = threadID
    PublishAPIAccepted()
    ; Do not wait for OStim inside a TopicInfo result fragment. OStim may defer
    ; scene activation until the dialogue menu has fully closed, and waiting
    ; here prevents that close from completing. Events plus the controller's
    ; one-shot watchdog now confirm startup after this function returns.
    ActiveStartupDeadline = Utility.GetCurrentRealTime() + 30.0
    ActiveLaunching = False
    TraceActive("OStim builder returned thread=" + threadID + " | startup queued asynchronously | NoPlayerControl applied=" + suppressPlayerControl + " | OStim duration=" + sceneDuration + " seconds")
    RequestWatchdog()
    Return True
EndFunction

Function BeginSession(Int sessionID, String caller, String semanticIntent, Actor milkSource, Actor drinker, Spell passiveSpell, String sceneID, Bool diagnostic)
    ; Initialize every state flag as one atomic logical session before events
    ; are registered. ActiveLaunching prevents asynchronous completion from
    ; clearing fields while StartBreastfeeding is still on its startup stack.
    ActiveSession = True
    ActiveEndHandling = False
    ActiveCleanupRunning = False
    ActiveEndGraceUntil = 0.0
    ActiveOwnsThread = True
    ActiveMMERequested = False
    ActiveMMEStarted = False
    ActiveMMECompleted = False
    ActiveLaunching = True
    ActiveDiagnostic = diagnostic
    ActiveStartupConfirmed = False
    ActiveStartupConfirming = False
    ActiveStartupDeadline = 0.0
    ActiveSessionID = sessionID
    ActiveCaller = caller
    ActiveSemanticIntent = semanticIntent
    ActiveAPIAcceptedPublished = False
    ActiveAPIStartedPublished = False
    ActiveAPITerminalPublished = False
    ; No provisional player-thread ID: NPC-only Skyrim.Net pairs must wait for
    ; the positive ID returned by OStim and ignore legacy player-thread events.
    ActiveThreadID = -1
    ActiveSceneID = sceneID
    ActiveMilkSource = milkSource
    ActiveDrinker = drinker
    ActivePassiveSpell = passiveSpell
    ActiveIncludesPlayer = milkSource == Game.GetPlayer() || drinker == Game.GetPlayer()

    RegisterSessionEvents()
EndFunction

Function RegisterSessionEvents()
    RegisterForModEvent("ostim_thread_scenechanged", "OnOStimThreadSceneChanged")
    RegisterForModEvent("ostim_thread_end", "OnOStimThreadEnd")
    If ActiveIncludesPlayer
        RegisterForModEvent("ostim_scenechanged", "OnOStimSceneChanged")
        RegisterForModEvent("ostim_end", "OnOStimEnd")
    EndIf
    RegisterForModEvent("MME_MilkingDone", "OnMMEMilkingDone")
EndFunction

Function UnregisterSessionEvents()
    UnregisterForModEvent("ostim_thread_scenechanged")
    UnregisterForModEvent("ostim_thread_end")
    UnregisterForModEvent("ostim_scenechanged")
    UnregisterForModEvent("ostim_end")
    UnregisterForModEvent("MME_MilkingDone")
EndFunction

Function ClearSessionState()
    Actor promptSource = ActiveMilkSource
    Actor promptDrinker = ActiveDrinker
    ActiveThreadID = -1
    ActiveSceneID = ""
    ActiveMilkSource = None
    ActiveDrinker = None
    ActivePassiveSpell = None
    ActiveSession = False
    ActiveOwnsThread = False
    ActiveMMERequested = False
    ActiveMMEStarted = False
    ActiveMMECompleted = False
    ActiveLaunching = False
    ActiveDiagnostic = False
    ActiveIncludesPlayer = False
    ActiveStartupConfirmed = False
    ActiveStartupConfirming = False
    ActiveStartupDeadline = 0.0
    ActiveSessionID = 0
    ActiveCaller = ""
    ActiveSemanticIntent = ""
    ActiveAPIAcceptedPublished = False
    ActiveAPIStartedPublished = False
    ActiveAPITerminalPublished = False
    MMEActorPromptState.Refresh(promptSource)
    MMEActorPromptState.Refresh(promptDrinker)
EndFunction

Function EndSession(String reason = "completed", Bool completedNormally = False)
    If !ActiveSession || ActiveCleanupRunning
        Return
    EndIf
    ActiveCleanupRunning = True
    Int closingSession = ActiveSessionID
    ; Cleanup is deliberately idempotent and local. Never stop an OStim thread
    ; here: callers must first prove StillOwnsThread, then stop it explicitly.
    TraceActive("cleanup reason=" + reason)
    PublishAPITerminal(completedNormally, reason)
    If !ActiveSession || ActiveSessionID != closingSession
        Return
    EndIf
    UnregisterSessionEvents()
    ClearSessionState()
EndFunction

Bool Function StartupIdentityMatches(Int sessionID, Int threadID, Actor milkSource, Actor drinker)
    Return sessionID > 0 && threadID >= 0 && milkSource != None && drinker != None && ActiveSession && !ActiveEndHandling && !ActiveCleanupRunning && ActiveSessionID == sessionID && ActiveThreadID == threadID && ActiveMilkSource == milkSource && ActiveDrinker == drinker
EndFunction

Bool Function TryConfirmOStimStartup(String confirmationSource)
    If !ActiveSession || ActiveStartupConfirmed || ActiveStartupConfirming || ActiveThreadID < 0
        Return ActiveStartupConfirmed
    EndIf
    Int sessionID = ActiveSessionID
    Int threadID = ActiveThreadID
    Actor milkSource = ActiveMilkSource
    Actor drinker = ActiveDrinker
    ActiveStartupConfirming = True
    Bool running = MMEOStimIntegration.IsThreadRunning(threadID)
    If !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        Return False
    EndIf
    If !running
        ActiveStartupConfirming = False
        Return False
    EndIf
    Bool autoMode = MMEOStimIntegration.IsThreadInAutoMode(threadID)
    If !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        Return False
    EndIf
    If autoMode
        ActiveStartupConfirming = False
        RelinquishOwnership("another integration enabled OStim auto mode during startup")
        EndSession("OStim startup entered auto mode")
        Return False
    EndIf
    Bool owned = MMEOStimIntegration.OwnsManualThreadForActors(threadID, milkSource, drinker)
    If !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        Return False
    EndIf
    If !owned
        ActiveStartupConfirming = False
        Return False
    EndIf
    ActiveStartupConfirmed = True
    PublishAPIStarted()
    If !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        MMELog.MasterDiagnostic("[MME BF Lifecycle] startup continuation discarded after terminal | session=" + sessionID + " | thread=" + threadID)
        Return False
    EndIf
    MMEActorPromptState.Refresh(milkSource)
    If !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        Return False
    EndIf
    MMEActorPromptState.Refresh(drinker)
    If !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        Return False
    EndIf
    TraceOStimPromptSnapshot(milkSource, "source")
    TraceOStimPromptSnapshot(drinker, "drinker")
    String finalSceneID = MMEOStimIntegration.GetThreadScene(threadID)
    If !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        Return False
    EndIf
    TraceActive("OStim startup confirmed asynchronously by " + confirmationSource + " | thread=" + threadID + " | selected scene=" + ActiveSceneID + " | current scene=" + finalSceneID)
    If ActiveSemanticIntent == "CreateMilkMaid"
        MMENewMilkMaid.TraceStep("scene started")
    EndIf
    If !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        Return False
    EndIf
    StartConfirmedOStimSidecar()
    If !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        Return False
    EndIf
    ActiveStartupConfirming = False
    Return ActiveStartupConfirmed
EndFunction

Function StartConfirmedOStimSidecar()
    ; MME is an optional gameplay sidecar. Its eligibility, startup, completion,
    ; or failure never determines the lifetime of the valid OStim animation.
    Int sessionID = ActiveSessionID
    Int threadID = ActiveThreadID
    Actor milkSource = ActiveMilkSource
    Actor drinker = ActiveDrinker
    If !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        Return
    EndIf
    String semanticIntent = ActiveSemanticIntent
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        Return
    EndIf
    Bool isMilkMaid = milkController != None && StorageUtil.HasFloatValue(milkSource, "MME.MilkMaid.Level")
    Bool mmeEligible = IsMMEProcessingEligible(milkSource, milkController)
    Float sourceMilk = 0.0
    If milkController != None
        sourceMilk = MME_Storage.getMilkCurrent(milkSource)
    EndIf
    TraceActive("MME is Milk Maid=" + isMilkMaid + " | milk=" + sourceMilk + " | processing=" + mmeEligible)
    If mmeEligible
        ApplyMMEBreastfeedingParity(milkSource, drinker, milkController)
        If !ActiveSession || ActiveSessionID != sessionID
            Return
        EndIf
        If semanticIntent == "CreateMilkMaid"
            MMENewMilkMaid.TraceStep("Mode 4 requested")
        EndIf
        If RequestMMEMilking(milkSource)
            ActiveMMERequested = True
            TraceActive("MME request sent")
            If WaitForMMEStart()
                If !ActiveSession || ActiveSessionID != sessionID
                    Return
                ElseIf ActiveMMEStarted
                    TraceActive("MME passive detected")
                ElseIf ActiveMMECompleted
                    TraceActive("MME completed during startup; OStim continues")
                EndIf
            ElseIf ActiveSession && ActiveSessionID == sessionID
                TraceActive("MME passive not detected; OStim continues")
                If semanticIntent == "CreateMilkMaid"
                    MMENewMilkMaid.TraceStep("Mode 4 did not start; creation continues", True)
                EndIf
            EndIf
        Else
            TraceActive("MME request failed; OStim continues")
            If semanticIntent == "CreateMilkMaid"
                MMENewMilkMaid.TraceStep("Mode 4 request failed; creation continues", True)
            EndIf
        EndIf
    Else
        TraceActive("MME processing skipped; OStim continues")
        If semanticIntent == "CreateMilkMaid"
            MMENewMilkMaid.TraceStep("Mode 4 skipped; creation continues")
        EndIf
    EndIf
EndFunction

Bool Function WaitForMMEStart()
    ; MME does not return a request handle for MME_Milking. Its passive spell
    ; and completion event are therefore the authoritative startup outcomes.
    Int attempt = 0
    While ActiveSession && attempt < 12
        If ActiveMMECompleted
            Return True
        EndIf
        If ActiveMilkSource != None && ActivePassiveSpell != None && ActiveMilkSource.HasSpell(ActivePassiveSpell)
            ActiveMMEStarted = True
            If ActiveSemanticIntent == "CreateMilkMaid"
                MMENewMilkMaid.TraceStep("Mode 4 started")
            EndIf
            If !StillOwnsThread()
                RelinquishOwnership("OStim breastfeeding ended or changed before MME startup completed")
                Return False
            EndIf
            Return True
        EndIf
        Utility.Wait(0.25)
        attempt += 1
    EndWhile
    Return ActiveMMECompleted
EndFunction

Bool Function StillOwnsThread()
    If !ActiveSession || !ActiveOwnsThread
        Return False
    EndIf
    Return MMEOStimIntegration.OwnsManualThreadForActors(ActiveThreadID, ActiveMilkSource, ActiveDrinker)
EndFunction

Function RelinquishOwnership(String reason)
    If !ActiveSession
        Return
    EndIf
    Bool wasOwned = ActiveOwnsThread
    ActiveOwnsThread = False
    ; Remove only the MME state started for this route. The OStim scene is left
    ; alone because a changed scene/auto-mode flag means ownership moved away.
    If ActiveMMERequested && ActiveMilkSource != None && ActivePassiveSpell != None && ActiveMilkSource.HasSpell(ActivePassiveSpell)
        ActiveMilkSource.RemoveSpell(ActivePassiveSpell)
    EndIf
    If wasOwned
        TraceActive("ownership relinquished: " + reason + "; external OStim thread left alone")
    EndIf
EndFunction

Function HandleOwnedOStimSceneChanged(Int threadID, String sceneID)
    If !ActiveSession || ActiveEndHandling || threadID != ActiveThreadID || sceneID == ""
        Return
    EndIf
    Int sessionID = ActiveSessionID
    Actor milkSource = ActiveMilkSource
    Actor drinker = ActiveDrinker
    If !ActiveStartupConfirmed
        TryConfirmOStimStartup("thread_scenechanged")
        Return
    EndIf
    Bool owned = MMEOStimIntegration.OwnsManualThreadForActors(threadID, milkSource, drinker)
    If ActiveEndHandling || !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        Return
    EndIf
    If !owned
        ; Ending events may precede their terminal callback. Let the watchdog
        ; grant a bounded grace period instead of racing normal completion.
        RequestWatchdog()
    ElseIf sceneID != ActiveSceneID
        TraceActive("OStim scene ID changed but actor/manual ownership remains confirmed")
    EndIf
EndFunction

Event OnOStimThreadSceneChanged(String eventName, String sceneID, Float threadID, Form sender)
    HandleOwnedOStimSceneChanged(threadID as Int, sceneID)
EndEvent

Event OnOStimSceneChanged(String eventName, String sceneID, Float numArg, Form sender)
    If ActiveIncludesPlayer
        HandleOwnedOStimSceneChanged(0, sceneID)
    EndIf
EndEvent

Event OnOStimThreadEnd(String eventName, String json, Float threadID, Form sender)
    If ActiveSession && !ActiveEndHandling && threadID as Int == ActiveThreadID
        ActiveEndHandling = True
        TraceActive("OStim thread_end received | thread=" + (threadID as Int))
        Bool completed = ActiveOwnsThread && ActiveStartupConfirmed
        Bool mmeProcessed = ActiveMMERequested && (ActiveMMEStarted || ActiveMMECompleted)
        Actor milkSource = ActiveMilkSource
        Actor drinker = ActiveDrinker
        String semanticIntent = ActiveSemanticIntent
        If !ActiveStartupConfirmed
            AlarmActive("OStim thread ended before asynchronous startup ownership was confirmed")
        EndIf
        RelinquishOwnership("OStim breastfeeding thread ended")
        If BFBackend == "OStim" && BFThread == ActiveThreadID && BFSource == milkSource && BFDrinker == drinker
            BFMMEStarted = mmeProcessed
            completed = completed && !BFCancelled
        EndIf
        If completed
            CompleteBreastfeedingDrink(milkSource, drinker, "OStim", threadID as Int, semanticIntent)
            If semanticIntent == "CreateMilkMaid"
                MMENewMilkMaid.TraceStep("scene complete")
            EndIf
            MMENewMilkMaid.HandleBreastfeedingCompleted(milkSource, drinker, semanticIntent, mmeProcessed)
        EndIf
        EndSession("OStim thread ended normally", completed)
    EndIf
EndEvent

Event OnOStimEnd(String eventName, String json, Float numArg, Form sender)
    If ActiveSession && !ActiveEndHandling && ActiveIncludesPlayer && ActiveThreadID == 0
        ActiveEndHandling = True
        TraceActive("legacy OStim end received | thread=0")
        Int completedThreadID = ActiveThreadID
        Bool completed = ActiveOwnsThread && ActiveStartupConfirmed
        Bool mmeProcessed = ActiveMMERequested && (ActiveMMEStarted || ActiveMMECompleted)
        Actor milkSource = ActiveMilkSource
        Actor drinker = ActiveDrinker
        String semanticIntent = ActiveSemanticIntent
        If !ActiveStartupConfirmed
            AlarmActive("OStim player thread ended before asynchronous startup ownership was confirmed")
        EndIf
        RelinquishOwnership("OStim breastfeeding thread ended")
        If BFBackend == "OStim" && BFThread == ActiveThreadID && BFSource == milkSource && BFDrinker == drinker
            BFMMEStarted = mmeProcessed
            completed = completed && !BFCancelled
        EndIf
        If completed
            CompleteBreastfeedingDrink(milkSource, drinker, "OStim", completedThreadID, semanticIntent)
            If semanticIntent == "CreateMilkMaid"
                MMENewMilkMaid.TraceStep("scene complete")
            EndIf
            MMENewMilkMaid.HandleBreastfeedingCompleted(milkSource, drinker, semanticIntent, mmeProcessed)
        EndIf
        EndSession("OStim player thread ended normally", completed)
    EndIf
EndEvent

Event OnMMEMilkingDone(Form actorForm, Int bottles, Int boobgasmCount, Int cumCount)
    ; MME_MilkingDone is global, so match both the active request and source.
    ; It completes only the optional gameplay sidecar; OStim owns scene lifetime.
    If !ActiveSession || !ActiveMMERequested || actorForm as Actor != ActiveMilkSource
        Return
    EndIf

    ActiveMMECompleted = True
    ActiveMMEStarted = False
    TraceActive("MME_MilkingDone bottles=" + bottles + " | boobgasms=" + boobgasmCount + " | OStim continues")
    If ActiveSemanticIntent == "CreateMilkMaid"
        MMENewMilkMaid.TraceStep("Mode 4 completed")
    EndIf
EndEvent

Function HandleWatchdogUpdate()
    If ActiveEndHandling && ActiveSession
        Return
    EndIf
    BFWatchdog()
    ; This one-second watchdog exists only during an active interaction. OStim
    ; ownership drives its lifetime; MME passive loss is recorded but never
    ; treated as a reason to stop the animation.
    If !ActiveSession
        Return
    EndIf

    If ActiveLaunching
        RequestWatchdog()
        Return
    EndIf

    If !ActiveStartupConfirmed
        If TryConfirmOStimStartup("watchdog")
            If ActiveSession
                RequestWatchdog()
            EndIf
            Return
        EndIf
        If !ActiveSession
            Return
        EndIf
        If Utility.GetCurrentRealTime() >= ActiveStartupDeadline
            AlarmActive("OStim accepted thread " + ActiveThreadID + " but startup ownership was not confirmed within thirty seconds")
            EndSession("OStim asynchronous startup timeout")
        Else
            RequestWatchdog()
        EndIf
        Return
    EndIf

    If ActiveMMEStarted && (ActiveMilkSource == None || ActivePassiveSpell == None || !ActiveMilkSource.HasSpell(ActivePassiveSpell))
        ActiveMMEStarted = False
        ActiveMMECompleted = True
        TraceActive("MME passive ended without MME_MilkingDone; OStim continues")
        If ActiveSemanticIntent == "CreateMilkMaid"
            MMENewMilkMaid.TraceStep("Mode 4 completed")
        EndIf
    EndIf

    ; Revalidate ownership before scheduling another watchdog tick. Cleanup is
    ; final as soon as OStim or MME no longer belongs to this transaction.
    Int sessionID = ActiveSessionID
    Int threadID = ActiveThreadID
    Actor milkSource = ActiveMilkSource
    Actor drinker = ActiveDrinker
    Bool owned = StillOwnsThread()
    If ActiveEndHandling || !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        Return
    EndIf
    If ActiveOwnsThread && !owned
        Bool running = MMEOStimIntegration.IsThreadRunning(threadID)
        If ActiveEndHandling || !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
            Return
        EndIf
        If !running
            Float now = Utility.GetCurrentRealTime()
            If ActiveEndGraceUntil <= 0.0
                ActiveEndGraceUntil = now + 5.0
                MMELog.MasterDiagnostic("[MME BF Lifecycle] waiting for terminal callback | session=" + sessionID + " | thread=" + threadID)
            EndIf
            If now < ActiveEndGraceUntil
                RequestWatchdog()
                Return
            EndIf
            AlarmActive("OStim thread ended but its terminal callback was not received within five seconds")
        EndIf
        RelinquishOwnership("OStim breastfeeding scene ended, changed, or entered auto mode")
    EndIf
    If ActiveEndHandling || !StartupIdentityMatches(sessionID, threadID, milkSource, drinker)
        Return
    EndIf
    If ActiveOwnsThread
        ActiveEndGraceUntil = 0.0
        RequestWatchdog()
    Else
        EndSession("OStim ownership ended or changed")
    EndIf
EndFunction

Function RequestWatchdog()
    MMEAlertsController controller = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEAlertsController
    If controller != None
        controller.RequestOStimBreastfeedingWatchdog()
    EndIf
EndFunction

Function TraceAttempt(Int attemptID, Bool showNotification, String traceText)
    String line = MMELocalization.Text("BF #") + attemptID + " " + traceText
    MMELog.Diagnostic("[MME Extensions OStim] " + line)
    If showNotification
        Debug.Notification(line)
    EndIf
EndFunction

Function TraceActive(String traceText)
    TraceAttempt(ActiveSessionID, ActiveDiagnostic, traceText)
EndFunction

; Public lifecycle events are emitted from the authoritative persistent service,
; not from Skyrim.Net or dialogue adapters. Per-session flags make every stage
; at-most-once even when OStim sends both modern and legacy callbacks.
Function PublishAPIAccepted()
    If BFStarting && BFBackend == "OStim" && BFSource == ActiveMilkSource && BFDrinker == ActiveDrinker
        BFThread = ActiveThreadID
        Return
    EndIf
    If ActiveSession && !ActiveAPIAcceptedPublished && ActiveThreadID >= 0
        ActiveAPIAcceptedPublished = True
        MMEExtensionsAPI.PublishBreastfeedingStage("MMEExtensions_BreastfeedingRequestAccepted", ActiveMilkSource, ActiveDrinker, "OStim", ActiveSessionID)
    EndIf
EndFunction

Function PublishAPIStarted()
    If BFIsBusy() && BFBackend == "OStim" && BFThread == ActiveThreadID
        ; Shared sidecar confirms processing after startup, before rewards.
        BFStarted()
        Return
    EndIf
    If ActiveSession && ActiveAPIAcceptedPublished && !ActiveAPIStartedPublished
        ActiveAPIStartedPublished = True
        MMEExtensionsAPI.PublishBreastfeedingStage("MMEExtensions_BreastfeedingStarted", ActiveMilkSource, ActiveDrinker, "OStim", ActiveSessionID)
    EndIf
EndFunction

Function PublishAPITerminal(Bool completedNormally, String reason)
    If BFIsBusy() && BFBackend == "OStim" && BFThread == ActiveThreadID
        BFTerminal(completedNormally && !BFCancelled, reason)
        Return
    EndIf
    If !ActiveSession || !ActiveAPIAcceptedPublished || ActiveAPITerminalPublished
        Return
    EndIf
    ActiveAPITerminalPublished = True
    If completedNormally
        MMEExtensionsAPI.PublishBreastfeedingStage("MMEExtensions_BreastfeedingCompleted", ActiveMilkSource, ActiveDrinker, "OStim", ActiveSessionID)
    Else
        MMEExtensionsAPI.PublishBreastfeedingAborted(ActiveMilkSource, ActiveDrinker, "OStim", ActiveSessionID, reason)
    EndIf
EndFunction

; Unconditional, problem-only evidence. Call only at a terminal abnormal exit;
; ordinary retries, eligibility rejections, and user-driven scene changes stay
; in the opt-in diagnostic channel.
Function AlarmActive(String failure)
    If IsGroupSession()
        MMEShoutBreastfeedingBridge.Alarm(ActiveMilkSource, "group session " + ActiveSessionID + " | operation=scene lifecycle | " + failure)
        Return
    EndIf
    MMELog.Alarm("[MME Extensions OStim] FAILURE | BF #" + ActiveSessionID + " | caller=" + ActiveCaller + " | intent=" + ActiveSemanticIntent + " | " + failure)
EndFunction

Bool Function IsMMEProcessingEligible(Actor milkSource, MilkQUEST milkController)
    If milkSource == None || milkController == None || !StorageUtil.HasFloatValue(milkSource, "MME.MilkMaid.Level")
        Return False
    EndIf
    ActorBase milkSourceBase = milkSource.GetLeveledActorBase()
    If milkSourceBase == None || (milkSourceBase.GetSex() != 1 && !(milkSourceBase.GetSex() == 0 && milkController.MaleMaids))
        Return False
    EndIf
    Return milkController.BeingMilkedPassive != None && !milkSource.HasSpell(milkController.BeingMilkedPassive)
EndFunction

Function StopOwnedThread(String reason)
    If !StillOwnsThread()
        TraceActive("NOT stopping OStim; ownership could not be proven | reason=" + reason)
        Return
    EndIf
    TraceActive("STOPPING OStim thread | reason=" + reason + " | thread=" + ActiveThreadID + " | scene=" + ActiveSceneID)
    MMEOStimIntegration.StopThread(ActiveThreadID)
EndFunction

Bool Function IsActorAvailable(Actor target) Global
    Return target != None && !target.IsDead() && !target.IsDisabled() && target.Is3DLoaded()
EndFunction

; Mirrors MME's SexLab breastfeeding hook behavior that Mode 4 itself omits.
Function ApplyMMEBreastfeedingParity(Actor milkSource, Actor drinker, MilkQUEST milkController) Global
    ; MME's original hook grants/uses a basic milk item only when the source has
    ; at least one unit available. Mode 4 itself does not perform this hook.
    If MME_Storage.getMilkCurrent(milkSource) < 1.0
        Return
    EndIf

    If milkController.MME_Milk_Basic != None
        Form basicMilk = milkController.MME_Milk_Basic.GetAt(0)
        If basicMilk != None
            drinker.EquipItem(basicMilk, True, True)
        EndIf
    EndIf

    ; Preserve MME's Khajiit compatibility side effect exactly. Although the
    ; destination looks surprising, changing it would diverge from SexLab lane
    ; behavior and belongs in an explicit gameplay change, not this adapter.
    ActorBase drinkerBase = drinker.GetLeveledActorBase()
    Race khajiitRace = Game.GetFormFromFile(0x013745, "Skyrim.esm") as Race
    If drinkerBase != None && drinkerBase.GetRace() == khajiitRace && milkController.MME_Util_Potions != None
        Form lactacid = milkController.MME_Util_Potions.GetAt(0)
        If lactacid != None
            milkSource.AddItem(lactacid, 1, True)
        EndIf
    EndIf
EndFunction

Bool Function RequestMMEMilking(Actor milkSource) Global
    ; MME's public ModEvent protocol is positional: source, mode, machine slot.
    ; Mode 4 is the original breastfeeding mode; the final zero is intentional.
    Int handle = ModEvent.Create("MME_Milking")
    If handle == 0
        Return False
    EndIf
    ModEvent.PushForm(handle, milkSource)
    ModEvent.PushInt(handle, 4)
    ModEvent.PushInt(handle, 0)
    Return ModEvent.Send(handle)
EndFunction

String Function GetActorName(Actor target) Global
    If target == None
        Return "<no actor>"
    EndIf
    String result = target.GetDisplayName()
    If result == ""
        ActorBase baseInfo = target.GetLeveledActorBase()
        If baseInfo != None
            result = baseInfo.GetName()
        EndIf
    EndIf
    If result == ""
        result = MMELocalization.Text("Unknown actor")
    EndIf
    Return result
EndFunction

Function Report(Bool showNotification, String reportText) Global
    MMELog.Diagnostic("[MME Extensions OStim] " + reportText)
    If showNotification
        Debug.Notification(MMELocalization.Text("OStim Debug: ") + reportText)
    EndIf
EndFunction

; Generic asynchronous request API. Rejected calls return 0 without disturbing
; the current request. A request report is retained until the next accepted call.
Int Function RequestBreastfeeding(Actor milkSource, Actor drinker, String caller = "API")
    If !GroupReservationAllows(milkSource, drinker)
        MMELog.MasterDiagnostic("[MME Group Shout] request skipped | actor reserved by another session")
        Return 0
    EndIf
    If BFIsBusy() && BFEpoch != MMEExtensionsNative.GetMovementSlapSession()
        BFTerminal(False, "load session changed")
        BFStarting = False
    EndIf
    If BFIsBusy() || BFStarting || ActiveSession || !MMEAlertsController.IsExtensionsEnabled()
        MMELog.MasterDiagnostic("[MME BF Request] rejected | busy, starting or Extensions disabled | caller=" + caller + " | state=" + BFState)
        Return 0
    EndIf
    If !MMEShoutBreastfeedingBridge.Safe(milkSource) || !MMEShoutBreastfeedingBridge.Safe(drinker) || milkSource == drinker
        MMELog.MasterDiagnostic("[MME BF Request] rejected | unavailable, child or identical actors | source=" + milkSource + " | drinker=" + drinker)
        Return 0
    EndIf
    If !MMEShoutBreastfeedingBridge.IsSourceEligible(milkSource, caller)
        MMELog.MasterDiagnostic("[MME BF Request] rejected | source is not eligible | source=" + milkSource + " | caller=" + caller)
        Return 0
    EndIf
    If caller != "Shout" && caller != "PatronEncounter" && MME_Storage.getMilkCurrent(milkSource) < 1.0
        MMELog.MasterDiagnostic("[MME BF Request] rejected | source has less than one milk | source=" + milkSource + " | caller=" + caller)
        Return 0
    EndIf
    String backend = AvailableBFBackend()
    If backend == ""
        MMELog.MasterDiagnostic("[MME BF Request] rejected | no enabled compatible breastfeeding backend")
        Return 0
    EndIf
    BFSequence += 1
    BFFeederReactionState = 0
    BFFeederReactionDeadline = 0.0
    BFPlayerReplyTag = ""
    BFPlayerReplyState = 0
    BFPlayerReplyAfterScene = False
    BFPlayerReplyExpiresAt = 0.0
    BFRequest = BFSequence
    BFEpoch = MMEExtensionsNative.GetMovementSlapSession()
    BFThread = -1
    BFSource = milkSource
    BFDrinker = drinker
    BFState = "accepted"
    MMEFullnessState.Block(BFSource, "bf:" + BFRequest, True)
    MMEFullnessState.Block(BFDrinker, "bf:" + BFRequest, True)
    BFBackend = backend
    BFFailure = ""
    BFCaller = caller
    BFDeadline = Utility.GetCurrentRealTime() + 35.0
    BFStarting = False
    BFCancelled = False
    BFMMEStarted = False
    BFEnding = False
    BFStopRequested = False
    MMEBreastfeedingSession worker = Self as MMEBreastfeedingSession
    If worker != None
        worker.RequestID = BFRequest
    EndIf
    RegisterForModEvent("MMEExtensionsBFLaunch", "OnBFLaunch")
    MMEExtensionsAPI.PublishBreastfeedingStage("MMEExtensions_BreastfeedingRequestAccepted", BFSource, BFDrinker, BFBackend, BFRequest)
    Int handle = ModEvent.Create("MMEExtensionsBFLaunch")
    If handle
        ModEvent.PushString(handle, BFRequest as String)
        ModEvent.PushFloat(handle, 0.0)
        ModEvent.PushForm(handle, Self)
        ModEvent.Send(handle)
    Else
        BFTerminal(False, "launch event unavailable")
    EndIf
    RequestWatchdog()
    Return BFRequest
EndFunction

Event OnBFLaunch(String requestText, Float unused, Form origin)
    Int requestID = requestText as Int
    If origin != Self || requestID != BFRequest || BFState != "accepted" || BFCancelled
        Return
    EndIf
    BFStarting = True
    Bool accepted = False
    If BFBackend == "OStim"
        accepted = StartBreastfeeding(BFSource, BFDrinker, False, BFCaller)
    Else
        accepted = StartSexLabBreastfeeding(BFSource, BFDrinker, BFCaller)
    EndIf
    BFStarting = False
    If BFRequest == requestID && BFIsBusy()
        If !accepted
            BFTerminal(False, "backend rejected startup")
        ElseIf BFCancelled
            StopBFThread()
            BFTerminal(False, "cancelled during startup")
        EndIf
    EndIf
EndEvent

String Function AvailableBFBackend()
    If MMEExtensionsAPI.IsOStimBreastfeedingAvailable()
        Return "OStim"
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If MMESexLabBreastfeedingBackend.IsAvailable(milkController)
        Return MMESexLabBreastfeedingBackend.GetBackendName()
    EndIf
    Return ""
EndFunction

Bool Function BFIsBusy()
    Return BFState == "accepted" || BFState == "started"
EndFunction

String Function GetBreastfeedingRequestState(Int requestID)
    If requestID != BFRequest || BFEpoch != MMEExtensionsNative.GetMovementSlapSession()
        Return "unknown"
    EndIf
    Return BFState
EndFunction

String Function GetBreastfeedingRequestBackend(Int requestID)
    If GetBreastfeedingRequestState(requestID) == "unknown"
        Return ""
    EndIf
    Return BFBackend
EndFunction

String Function GetBreastfeedingRequestFailure(Int requestID)
    If GetBreastfeedingRequestState(requestID) == "unknown"
        Return "unknown request or previous load session"
    EndIf
    Return BFFailure
EndFunction

Bool Function CancelBreastfeedingRequest(Int requestID)
    If requestID != BFRequest || !BFIsBusy() || BFEpoch != MMEExtensionsNative.GetMovementSlapSession()
        Return False
    EndIf
    BFTraceSexLabBoundary("cancellation requested", BFThread)
    BFCancelled = True
    If !BFStarting
        StopBFThread()
        BFTerminal(False, "cancelled")
    EndIf
    Return True
EndFunction

Function BFStarted()
    If BFState != "accepted" || BFCancelled
        Return
    EndIf
    BFState = "started"
    Int startedRequest = BFRequest
    Int startedEpoch = BFEpoch
    OnRequestStarted()
    If BFRequest != startedRequest || BFEpoch != startedEpoch || BFState != "started" || BFCancelled
        MMELog.MasterDiagnostic("[MME BF Lifecycle] request startup continuation discarded | request=" + startedRequest)
        Return
    EndIf
    BFFeederReactionDeadline = Utility.GetCurrentRealTime() + 5.0
    If BFBackend != "OStim"
        ; SexLab's early event-owned snapshot precedes the final request state.
        ; Republish now so shout-specific source context is immediately present.
        MMEActorPromptState.Refresh(BFSource)
        MMEActorPromptState.Refresh(BFDrinker)
    EndIf
    Float duration = JsonUtil.GetFloatValue(SettingsFile, "ostimBreastfeedingDuration", 20.0)
    If duration < 5.0
        duration = 5.0
    ElseIf duration > 60.0
        duration = 60.0
    EndIf
    BFDeadline = Utility.GetCurrentRealTime() + duration
    MMELog.MasterDiagnostic("[MME BF Request] started | request=" + BFRequest + " | backend=" + BFBackend + " | thread=" + BFThread + " | source=" + BFSource + " | drinker=" + BFDrinker)
    MMEExtensionsAPI.PublishBreastfeedingStage("MMEExtensions_BreastfeedingStarted", BFSource, BFDrinker, BFBackend, BFRequest)
    If BFCaller == "Shout"
        Actor npc = BFSource
        Bool reversed = BFSource == Game.GetPlayer()
        If reversed
            npc = BFDrinker
        EndIf
        MMEShoutBreastfeedingBridge.Feedback(npc, reversed)
        If reversed
            QueueShoutPlayerReaction(False)
        Else
            TryShoutFeederReaction()
        EndIf
    EndIf
    RequestWatchdog()
EndFunction

Function BFTerminal(Bool completed, String reason)
    If !BFIsBusy()
        Return
    EndIf
    Actor fullnessSource = BFSource
    Actor fullnessDrinker = BFDrinker
    String fullnessOwner = "bf:" + BFRequest
    If reason == "startup or scene-end confirmation timed out"
        MMEShoutBreastfeedingBridge.Alarm(BFSource, "shared breastfeeding request timed out")
    EndIf
    BFState = "aborted"
    BFFailure = reason
    If !completed && !BFCancelled && reason == "SexLab ended without verified ending callback"
        MMELog.Alarm("[MME BF SexLab Bus] UNVERIFIED END | request=" + BFRequest + " | thread=" + BFThread + " | source=" + BFSource + " | drinker=" + BFDrinker + " | stop requested=" + BFStopRequested + " | inspect ending callback footprints")
    EndIf
    If completed && !BFCancelled
        BFState = "completed"
        BFFailure = ""
        MMEExtensionsAPI.PublishBreastfeedingStage("MMEExtensions_BreastfeedingCompleted", BFSource, BFDrinker, BFBackend, BFRequest)
        If BFCaller == "Shout" && BFDrinker == Game.GetPlayer()
            QueueShoutPlayerReaction(True)
        EndIf
    Else
        BFPlayerReplyState = 3
        BFPlayerReplyTag = ""
        BFAbortedSource = BFSource
        BFAbortedDrinker = BFDrinker
        BFAbortedThread = BFThread
        BFAbortedBackend = BFBackend
        BFAbortedAt = Utility.GetCurrentRealTime()
        MMEExtensionsAPI.PublishBreastfeedingAborted(BFSource, BFDrinker, BFBackend, BFRequest, reason)
    EndIf
    MMEFullnessState.Block(fullnessSource, fullnessOwner, False)
    MMEFullnessState.Block(fullnessDrinker, fullnessOwner, False)
    MMEFullnessState.Refresh(fullnessSource)
    MMEFullnessState.Refresh(fullnessDrinker)
    MMELog.MasterDiagnostic("[MME BF Request] terminal | request=" + BFRequest + " | state=" + BFState + " | reason=" + reason)
EndFunction

Function BFWatchdog()
    If BFBackend == "OStim" && ActiveSession && ActiveEndHandling
        Return
    EndIf
    If !BFIsBusy()
        Return
    EndIf
    If BFEpoch != MMEExtensionsNative.GetMovementSlapSession()
        BFTerminal(False, "load session changed")
        Return
    EndIf
    If !MMEShoutBreastfeedingBridge.Safe(BFSource) || !MMEShoutBreastfeedingBridge.Safe(BFDrinker) || BFSource.IsInCombat() || BFDrinker.IsInCombat() || !MMEAlertsController.IsExtensionsEnabled() || (BFCaller == "Shout" && !MMEShoutBreastfeedingBridge.IsEnabled())
        CancelBreastfeedingRequest(BFRequest)
    ElseIf Utility.GetCurrentRealTime() >= BFDeadline
        If BFState == "started" && !BFStopRequested
            BFStopRequested = True
            BFDeadline = Utility.GetCurrentRealTime() + 10.0
            ; Backend callbacks complete the request, never the stop call itself.
            StopBFThread()
        Else
            BFCancelled = True
            StopBFThread()
            BFTerminal(False, "startup or scene-end confirmation timed out")
        EndIf
    EndIf
    If BFState == "started" && !BFStopRequested
        TryShoutFeederReaction()
    EndIf
    If BFIsBusy()
        RequestWatchdog()
    EndIf
EndFunction

Function StopBFThread()
    If BFThread < 0
        Return
    EndIf
    If BFBackend == "OStim"
        If ActiveSession && ActiveThreadID == BFThread && ActiveMilkSource == BFSource && ActiveDrinker == BFDrinker && StillOwnsThread()
            ; Mark first: synchronous end events must never award cancelled work.
            If BFCancelled
                RelinquishOwnership("public request cancelled")
            EndIf
            MMEOStimIntegration.StopThread(BFThread)
            If BFCancelled && ActiveSession
                EndSession("public request cancelled")
            EndIf
        EndIf
    Else
        BFTraceSexLabBoundary("stop requested", BFThread)
        StopBFSexLabThread()
    EndIf
EndFunction

Function StopBFSexLabThread()
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None || milkController.SexLab == None
        Return
    EndIf
    sslThreadController thread = milkController.SexLab.GetController(BFThread)
    If thread == None
        Return
    EndIf
    Actor[] pair
    pair = thread.Positions
    If pair.Length == 2 && pair[0] == BFSource && pair[1] == BFDrinker && MMESexLabBreastfeedingBackend.IsBreastfeedingThread(milkController, thread, BFThread)
        MMESexLabBreastfeedingBackend.EndOwnedScene(milkController, BFThread)
    EndIf
EndFunction

Bool Function IsShoutPlayerReplyCurrent(Bool afterScene)
    If BFCaller != "Shout" || BFCancelled || BFEpoch != MMEExtensionsNative.GetMovementSlapSession()
        Return False
    EndIf
    If !MMEShoutBreastfeedingBridge.Safe(Game.GetPlayer()) || Game.GetPlayer().IsInCombat() || !MMEShoutBreastfeedingBridge.Safe(BFSource) || !MMEShoutBreastfeedingBridge.Safe(BFDrinker)
        Return False
    EndIf
    If afterScene
        If BFState != "completed" || BFDrinker != Game.GetPlayer()
            Return False
        EndIf
        MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
        ; A new external scene or animation must not receive this delayed line.
        If MMEAnimationSafety.GetStartBlockReason(Game.GetPlayer(), milkController, False) != ""
            Return False
        EndIf
    ElseIf BFState != "started" || BFSource != Game.GetPlayer()
        Return False
    EndIf
    Return MMEAlertsSkyrimNet.IsShoutPlayerVoiceEnabled()
EndFunction

Function QueueShoutPlayerReaction(Bool afterScene)
    If BFPlayerReplyState != 0 || !IsShoutPlayerReplyCurrent(afterScene)
        Return
    EndIf
    Actor npc = BFDrinker
    String route = "npc_suckles_player"
    If afterScene
        npc = BFSource
        route = "player_suckles_npc"
    EndIf
    BFPlayerReplyTag = "MME_SHOUT_" + BFEpoch + "_" + BFRequest
    BFPlayerReplyAfterScene = afterScene
    BFPlayerReplyExpiresAt = Utility.GetCurrentRealTime() + 90.0
    BFPlayerReplyState = 1
    If !MMEAlertsSkyrimNet.QueueShoutPlayerLine(npc, route, BFPlayerReplyTag)
        BFPlayerReplyState = 3
    EndIf
EndFunction

Function HandleShoutPlayerLine(String response, Int success)
    If success != 1
        MMEShoutBreastfeedingBridge.Alarm(Game.GetPlayer(), "player reaction generation failed")
        Return
    EndIf
    If BFPlayerReplyState != 1 || BFPlayerReplyTag == ""
        Return
    EndIf
    String prefix = BFPlayerReplyTag + "|"
    ; Check correlation before claiming state: an old reply must not discard
    ; the current request. Strict malformed replies fail closed.
    If StringUtil.Find(response, prefix) != 0
        MMELog.MasterDiagnostic("[MME Shout Voice] stale or untagged response ignored | expected=" + BFPlayerReplyTag)
        Return
    EndIf
    BFPlayerReplyState = 3
    If Utility.GetCurrentRealTime() > BFPlayerReplyExpiresAt || !IsShoutPlayerReplyCurrent(BFPlayerReplyAfterScene)
        MMELog.MasterDiagnostic("[MME Shout Voice] response discarded | request=" + BFRequest + " | scene, expiry or playback gates changed")
        Return
    EndIf
    String line = StringUtil.Substring(response, StringUtil.GetLength(prefix))
    If line == "" || StringUtil.GetLength(line) > 240 || StringUtil.Find(line, "\n") >= 0 || StringUtil.Find(line, "MME_SHOUT_") >= 0
        MMEShoutBreastfeedingBridge.Alarm(Game.GetPlayer(), "malformed player reaction reply")
        Return
    EndIf
    If MMEAlertsSkyrimNet.PlayShoutPlayerLine(line, BFPlayerReplyTag)
        BFPlayerReplyState = 2
    EndIf
EndFunction


String Function GetOStimBreastfeedingRole(Actor participant)
    If participant == None || !ActiveSession || !ActiveStartupConfirmed || !StillOwnsThread()
        Return ""
    EndIf
    If participant == ActiveMilkSource
        Return "source"
    ElseIf participant == ActiveDrinker
        Return "drinker"
    EndIf
    Return ""
EndFunction

Bool Function IsShoutBreastfeedingSource(Actor participant)
    If participant == None || participant == Game.GetPlayer()
        Return False
    EndIf
    If ActiveCaller == "Shout" && GetOStimBreastfeedingRole(participant) == "source"
        Return True
    EndIf
    Return BFCaller == "Shout" && !BFCancelled && (BFState == "started" || BFStarting) && BFSource == participant && BFThread >= 0 && BFEpoch == MMEExtensionsNative.GetMovementSlapSession() && StorageUtil.GetIntValue(participant, "MME.Extensions.SexLabBreastfeeding.Thread", -1) == BFThread
EndFunction

Function TraceOStimPromptSnapshot(Actor participant, String expectedRole)
    If Game.GetModByName("SkyrimNet.esp") == 255 || !MMEAlertsSkyrimNet.IsExtensionsEnabled() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        Return
    EndIf
    String publishedRole = StorageUtil.GetStringValue(participant, "MME.Prompt.Role", "")
    Int ready = StorageUtil.GetIntValue(participant, "MME.Prompt.Ready", 0)
    Int guidanceLength = StringUtil.GetLength(StorageUtil.GetStringValue(participant, "MME.Prompt.Guidance", ""))
    MMELog.MasterDiagnostic("[MME BF Prompt] startup snapshot | backend=OStim | request=" + BFRequest + " | thread=" + ActiveThreadID + " | actor=" + participant + " | expected=" + expectedRole + " | published=" + publishedRole + " | ready=" + ready + " | guidance characters=" + guidanceLength)
    ; A concurrent refresh may still be publishing. The request watchdog owns
    ; the bounded readiness retry and reports a genuine timeout only.
EndFunction

Bool Function IsShoutFeederRequestCurrent(Int requestID, Int requestEpoch)
    Return BFRequest == requestID && BFEpoch == requestEpoch && requestEpoch == MMEExtensionsNative.GetMovementSlapSession() && BFCaller == "Shout" && BFState == "started" && !BFCancelled && !BFStopRequested && BFSource != Game.GetPlayer()
EndFunction

Function TryShoutFeederReaction()
    Int requestID = BFRequest
    Int requestEpoch = BFEpoch
    If BFFeederReactionState != 0 || !IsShoutFeederRequestCurrent(requestID, requestEpoch)
        Return
    EndIf
    BFFeederReactionState = 1
    If !MMEAlertsSkyrimNet.IsShoutPlayerVoiceEnabled()
        BFFeederReactionState = 3
        MMELog.MasterDiagnostic("[MME BF Feeder Voice] skipped | request=" + requestID + " | narration disabled or unavailable")
        Return
    EndIf
    MMEActorPromptState.Refresh(BFSource)
    If !IsShoutFeederRequestCurrent(requestID, requestEpoch)
        Return
    EndIf
    Int ready = StorageUtil.GetIntValue(BFSource, "MME.Prompt.Ready", 0)
    String role = StorageUtil.GetStringValue(BFSource, "MME.Prompt.Role", "")
    String guidance = StorageUtil.GetStringValue(BFSource, "MME.Prompt.Guidance", "")
    Int snapshotEpoch = StorageUtil.GetIntValue(BFSource, "MME.Prompt.Epoch", -1)
    Bool validContext = ready == 1 && role == "source" && guidance != "" && snapshotEpoch == StorageUtil.GetIntValue(None, "MME.Prompt.Epoch", 0) && MMEAlertsSkyrimNet.BreastfeedingPromptRole(BFSource) == "source"
    If !validContext
        If Utility.GetCurrentRealTime() < BFFeederReactionDeadline
            BFFeederReactionState = 0
            MMELog.MasterDiagnostic("[MME BF Feeder Voice] waiting for context | request=" + requestID + " | actor=" + BFSource + " | ready=" + ready + " | role=" + role)
        Else
            BFFeederReactionState = 3
            MMEShoutBreastfeedingBridge.Alarm(BFSource, "feeder reaction context did not become ready within five seconds")
        EndIf
        Return
    EndIf
    Int result = MMEAlertsSkyrimNet.RequestShoutFeederReaction(BFSource, BFDrinker, requestID)
    If IsShoutFeederRequestCurrent(requestID, requestEpoch)
        BFFeederReactionState = 3
        If result == 0
            BFFeederReactionState = 2
        EndIf
    EndIf
EndFunction

Bool Function IsGroupSession()
    Return False
EndFunction

Bool Function HasOwnedSession()
    Return BFIsBusy() || ActiveSession || BFStarting
EndFunction

Int Function GetOwnedThread()
    Return BFThread
EndFunction

Function ConfigureSessionSlot(Int slot)
    If BFSequence == 1000000
        BFSequence = 1000000 + slot * 1000000
    EndIf
EndFunction

Bool Function OwnsParticipant(Actor target)
    Return HasOwnedSession() && (BFSource == target || BFDrinker == target)
EndFunction

Function RecoverGroupAfterLoad()
    BFPlayerReplyTag = ""
    BFPlayerReplyState = 3
    BFTerminal(False, "load session changed")
    UnregisterSessionEvents()
    ClearSessionState()
EndFunction

Bool Function MatchesShoutReply(String response)
    Return BFPlayerReplyTag != "" && StringUtil.Find(response, BFPlayerReplyTag + "|") == 0
EndFunction

Bool Function GroupReservationAllows(Actor source, Actor drinker)
    MMEBreastfeedingSession first = MMEGroupShoutController.WorkerForActor(source)
    MMEBreastfeedingSession second = MMEGroupShoutController.WorkerForActor(drinker)
    Return (first == None || first == Self) && (second == None || second == Self)
EndFunction

Function OnRequestStarted()
    ; Optional worker presentation hook, before asynchronous narration work.
EndFunction

; Event-boundary footprints only: no polling, actor scans, or extra framework reads.
Function BFTraceSexLabBoundary(String boundary, Int eventThread)
    MMELog.MasterDiagnostic("[MME BF SexLab Bus] " + boundary + " | request=" + BFRequest + " | event thread=" + eventThread + " | owned thread=" + BFThread + " | state=" + BFState + " | ending verified=" + BFEnding + " | cancelled=" + BFCancelled + " | stop requested=" + BFStopRequested + " | source=" + BFSource + " | drinker=" + BFDrinker + " | time=" + Utility.GetCurrentRealTime())
EndFunction

Bool Function OwnsPatronSexLabCallback(Int threadID)
    Return threadID >= 0 && ((BFIsBusy() && BFBackend != "OStim" && BFThread == threadID) || PendingSexLabBreastfeedingAnimationThreadID == threadID)
EndFunction

MMEDebug Function OtherSexLabWorker(Int threadID)
    If Self as MMEPatronFeedingSession
        Return None
    EndIf
    MMEPatronFeedingSession patronWorker = Quest.GetQuest("MMEExt_PatronFeedingWorker") as MMEPatronFeedingSession
    If patronWorker != None && patronWorker.OwnsPatronSexLabCallback(threadID)
        Return patronWorker
    EndIf
    Return MMEGroupShoutController.WorkerForThread(threadID)
EndFunction
