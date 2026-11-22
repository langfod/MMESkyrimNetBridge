Scriptname MMEGroupShoutController extends Quest

; One bounded batch, five independent inherited scene workers; no idle polling.
Int Sequence = 0
Int CastID = 0
Int Epoch = -1
Int Phase = 0 ; 0 idle, 1 selection/lead-in, 2 launch, 3 active
Int Count = 0
Int NextLaunch = 0
Float ReadyAt = 0.0
Float LaunchAt = 0.0
Bool Building = False
Bool Updating = False
Bool LeadIn = True
Bool SummaryWritten = False
Int Started = 0
Int Failed = 0

MMEGroupShoutController Function Get() Global
    Return Game.GetFormFromFile(0x000B10, "MMEAlert.esp") as MMEGroupShoutController
EndFunction

MMEBreastfeedingSession Function Worker(Int slot)
    Return Game.GetFormFromFile(0x000B11 + slot, "MMEAlert.esp") as MMEBreastfeedingSession
EndFunction

MMEBreastfeedingSession Function WorkerForActor(Actor target) Global
    MMEGroupShoutController group = Get()
    If target == None || group == None
        Return None
    EndIf
    Int i = 0
    While i < 5
        MMEBreastfeedingSession item = group.Worker(i)
        If item != None && (item.SourceActor == target || item.DrinkerActor == target)
            Return item
        EndIf
        i += 1
    EndWhile
    Return None
EndFunction

MMEBreastfeedingSession Function WorkerForThread(Int threadID) Global
    MMEGroupShoutController group = Get()
    If group == None || threadID < 0
        Return None
    EndIf
    Int i = 0
    While i < 5
        MMEBreastfeedingSession item = group.Worker(i)
        If item != None && item.HasOwnedSession() && item.GetOwnedThread() == threadID && item.GetBreastfeedingRequestBackend(item.RequestID) != "OStim"
            Return item
        EndIf
        i += 1
    EndWhile
    Return None
EndFunction

MMEDebug Function ServiceForActor(Actor target) Global
    MMEBreastfeedingSession item = WorkerForActor(target)
    If item != None
        Return item
    EndIf
    Return Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEDebug
EndFunction

Function Schedule()
    If Phase != 0 && !Building
        RegisterForSingleUpdate(0.25)
    EndIf
EndFunction

Bool Function Eligible(Actor target)
    Return SelectionBlockReason(target) == ""
EndFunction

String Function SelectionBlockReason(Actor target)
    String blocked = PreparationBlockReason(target)
    If blocked != ""
        Return blocked
    EndIf
    ; Visibility is a selection condition, not a scene-start condition: the
    ; player can turn away during preparation without invalidating the pair.
    If target != Game.GetPlayer() && !Game.GetPlayer().HasLOS(target)
        Return "not visible at selection"
    EndIf
    Keyword humanoid = Game.GetFormFromFile(0x00013794, "Skyrim.esm") as Keyword
    If humanoid == None || !target.HasKeyword(humanoid)
        Return "not humanoid"
    EndIf
    ActorBase baseInfo = target.GetLeveledActorBase()
    If baseInfo == None || baseInfo.GetSex() < 0 || baseInfo.GetSex() > 1
        Return "unsupported actor sex"
    EndIf
    If WorkerForActor(target) != None || MMEPatronEncounterCoordinator.PatronReserved(target)
        Return "already reserved"
    EndIf
    MMEDebug main = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEDebug
    If main == None || main.OwnsParticipant(target)
        Return "main service missing or owns actor"
    EndIf
    Return ""
EndFunction

; This is the only path allowed to defer sitting. No safety bypass for scenes.
String Function PreparationBlockReason(Actor target, String owner = "")
    If !MMEShoutBreastfeedingBridge.Safe(target)
        Return "actor unavailable, child or unloaded"
    EndIf
    If target.GetParentCell() != Game.GetPlayer().GetParentCell()
        Return "changed cell"
    EndIf
    If target.GetDistance(Game.GetPlayer()) > 2000.0
        Return "outside room range"
    EndIf
    Return MMEActorPreparation.BlockReason(target, True, owner)
EndFunction

Package Function PreparationPackage()
    Return Game.GetFormFromFile(0x000B16, "MMEAlert.esp") as Package
EndFunction

Function HoldPreparation(MMEBreastfeedingSession item)
    item.PreparationHeld = True
    String owner = LeadOwner(item)
    item.SourcePreparationRequest = MMEActorPreparation.Begin(item.SourceActor, owner, True)
    item.DrinkerPreparationRequest = MMEActorPreparation.Begin(item.DrinkerActor, owner, True)
    item.PreparationFailed = item.SourcePreparationRequest <= 0 || item.DrinkerPreparationRequest <= 0
    item.PreparationDeadline = Utility.GetCurrentRealTime() + 8.0
    MMELog.MasterDiagnostic("[MME Group Shout] preparation hold | cast=" + CastID + " | slot=" + item.Slot + " | source=" + item.SourceActor + " | sit=" + item.SourceActor.GetSitState() + " | drinker=" + item.DrinkerActor + " | sit=" + item.DrinkerActor.GetSitState())
EndFunction

Bool Function PreparePair(MMEBreastfeedingSession item, Float now)
    If item.PreparationFailed
        Return True
    EndIf
    If item.PreparationReady
        Return now >= item.LeadUntil
    EndIf
    String sourceBlock = PreparationBlockReason(item.SourceActor, LeadOwner(item))
    String drinkerBlock = PreparationBlockReason(item.DrinkerActor, LeadOwner(item))
    If sourceBlock != "" || drinkerBlock != ""
        item.PreparationFailed = True
        MMELog.MasterDiagnostic("[MME Group Shout] preparation blocked | cast=" + CastID + " | slot=" + item.Slot + " | source=" + sourceBlock + " | drinker=" + drinkerBlock)
        Return True
    EndIf
    Int sourceState = MMEActorPreparation.GetReadiness(item.SourceActor, LeadOwner(item), item.SourcePreparationRequest)
    Int drinkerState = MMEActorPreparation.GetReadiness(item.DrinkerActor, LeadOwner(item), item.DrinkerPreparationRequest)
    If sourceState < 0 || drinkerState < 0
        item.PreparationFailed = True
        MMELog.MasterDiagnostic("[MME Group Shout] interruption blocked | cast=" + CastID + " | slot=" + item.Slot + " | source state=" + sourceState + " | drinker state=" + drinkerState)
        Return True
    EndIf
    If sourceState != 1 || drinkerState != 1
        If now >= item.PreparationDeadline
            item.PreparationFailed = True
            MMEShoutBreastfeedingBridge.Alarm(item.SourceActor, "basic activity interruption timed out")
            MMELog.MasterDiagnostic("[MME Group Shout] idle exit timed out | cast=" + CastID + " | slot=" + item.Slot + " | source=" + item.SourceActor + " | sit=" + item.SourceActor.GetSitState() + " | drinker=" + item.DrinkerActor + " | sit=" + item.DrinkerActor.GetSitState())
            Return True
        EndIf
        Return False
    EndIf
    item.PreparationReady = True
    If item.SourceActor != Game.GetPlayer()
        Debug.SendAnimationEvent(item.SourceActor, "staggerStart")
    EndIf
    If item.DrinkerActor != Game.GetPlayer()
        Debug.SendAnimationEvent(item.DrinkerActor, "staggerStart")
    EndIf
    MMELog.MasterDiagnostic("[MME Group Shout] stagger only | cast=" + CastID + " | slot=" + item.Slot)
    item.LeadUntil = Utility.GetCurrentRealTime() + 1.0
    MMELog.MasterDiagnostic("[MME Group Shout] preparation ready | cast=" + CastID + " | slot=" + item.Slot + " | source=" + item.SourceActor + " | drinker=" + item.DrinkerActor + " | lead source=" + item.LeadSource + " | lead drinker=" + item.LeadDrinker + " | failed=" + item.PreparationFailed)
    Return False
EndFunction

Function ReleasePreparation(MMEBreastfeedingSession item)
    If !item.PreparationHeld
        Return
    EndIf
    MMEActorPreparation.Release(item.SourceActor, LeadOwner(item), "shout cleanup")
    MMEActorPreparation.Release(item.DrinkerActor, LeadOwner(item), "shout cleanup")
    item.PreparationHeld = False
    MMELog.MasterDiagnostic("[MME Group Shout] preparation released | cast=" + item.CastID + " | slot=" + item.Slot + " | source=" + item.SourceActor + " | drinker=" + item.DrinkerActor)
EndFunction

Function Cast(Int tier, Actor target = None)
    If Phase != 0 || tier < 1 || tier > 3 || !MMEShoutBreastfeedingBridge.IsEnabled()
        MMELog.MasterDiagnostic("[MME Group Shout] cast skipped | active batch, invalid tier or disabled")
        Return
    EndIf
    Sequence += 1
    CastID = Sequence
    Epoch = MMEExtensionsNative.GetMovementSlapSession()
    Phase = 1
    Building = True
    Count = 0
    Started = 0
    Failed = 0
    NextLaunch = 0
    SummaryWritten = False
    LeadIn = False ; Deprecated setting intentionally ignored; no warm-up.
    MMELog.MasterDiagnostic("[MME Group Shout] cast | cast=" + CastID + " | epoch=" + Epoch + " | tier=" + tier + " | lead-in=" + LeadIn)
    MMEDebug main = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEDebug
    If main == None || main.AvailableBFBackend() == ""
        MMELog.MasterDiagnostic("[MME Group Shout] skipped | no compatible enabled backend")
    ElseIf tier == 1
        If Eligible(target) && Eligible(Game.GetPlayer())
            Actor source = target
            Actor drinker = Game.GetPlayer()
            If drinker.IsSneaking()
                source = drinker
                drinker = target
            EndIf
            Reserve(source, drinker)
        EndIf
    Else
        Int limit = 2
        If tier == 3
            limit = 4
        EndIf
        Actor[] candidates = MMEExtensionsNative.GetShoutActors(2000.0, 15.0)
        ; Fisher-Yates: random order without repeated random searches.
        Int i = candidates.Length - 1
        While i > 0
            Int j = Utility.RandomInt(0, i)
            Actor swap = candidates[i]
            candidates[i] = candidates[j]
            candidates[j] = swap
            i -= 1
        EndWhile
        ; Classify once after shuffling. Reserve still validates both actors live.
        Int[] roles = Utility.CreateIntArray(candidates.Length)
        Bool traceCandidates = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enablePapyrusTrace", 0) == 1
        Float selectionStart = Utility.GetCurrentRealTime()
        i = 0
        While i < candidates.Length
            Actor candidate = candidates[i]
            If MMEShoutBreastfeedingBridge.Safe(candidate)
                roles[i] = 1
                If MMEShoutBreastfeedingBridge.IsSourceEligible(candidate, "Shout")
                    roles[i] = 2
                EndIf
            EndIf
            If traceCandidates && i < 24
                MMELog.MasterDiagnostic("[MME Group Shout] candidate | cast=" + CastID + " | actor=" + candidate + " | role=" + roles[i])
            EndIf
            i += 1
        EndWhile
        MMELog.MasterDiagnostic("[MME Group Shout] selection pool | cast=" + CastID + " | candidates=" + candidates.Length + " | classification seconds=" + (Utility.GetCurrentRealTime() - selectionStart))
        i = 0
        While i < candidates.Length && Count < limit
            Actor source = candidates[i]
            If roles[i] == 2 && Eligible(source)
                Bool paired = False
                Int selectionPass = 0
                ; Preserve scarce sources: prefer drinker-only actors first.
                ; Both classes retain their shuffled, random order.
                While selectionPass < 2 && !paired
                    Int j = 0
                    While j < candidates.Length && !paired
                        Actor drinker = candidates[j]
                        If drinker != source && roles[j] > 0
                            If roles[j] == 1 + selectionPass
                                paired = Reserve(source, drinker)
                                If paired
                                    roles[i] = 0
                                    roles[j] = 0
                                EndIf
                            EndIf
                        EndIf
                        j += 1
                    EndWhile
                    selectionPass += 1
                EndWhile
            EndIf
            i += 1
        EndWhile
    EndIf
    If Count > 0
        ReadyAt = Utility.GetCurrentRealTime()
        MMELog.MasterDiagnostic("[MME Group Shout] selected | cast=" + CastID + " | pairs=" + Count)
    Else
        Phase = 0
        MMELog.MasterDiagnostic("[MME Group Shout] summary | cast=" + CastID + " | selected=0 | no compatible available pair")
    EndIf
    Building = False
    Schedule()
EndFunction

String Function LeadOwner(MMEBreastfeedingSession item)
    Return "GroupShout." + item.Epoch + "." + item.CastID + "." + item.Slot
EndFunction

Bool Function Reserve(Actor source, Actor drinker)
    If source == None || drinker == None || source == drinker || !MMEShoutBreastfeedingBridge.IsSourceEligible(source, "Shout")
        Return False
    EndIf
    MMEBreastfeedingSession item = Worker(Count)
    If item == None || item.HasOwnedSession() || item.SourceActor != None
        MMEShoutBreastfeedingBridge.Alarm(source, "group session slot missing or unexpectedly owned")
        Return False
    EndIf
    String sourceReason = SelectionBlockReason(source)
    String drinkerReason = SelectionBlockReason(drinker)
    If sourceReason != "" || drinkerReason != ""
        MMELog.MasterDiagnostic("[MME Group Shout] reservation skipped | cast=" + CastID + " | source=" + source + " | reason=" + sourceReason + " | drinker=" + drinker + " | reason=" + drinkerReason)
        Return False
    EndIf
    item.ConfigureSessionSlot(Count + 1)
    item.SourceActor = source
    item.DrinkerActor = drinker
    item.CastID = CastID
    item.Epoch = Epoch
    item.RequestID = 0
    item.Highlighted = False
    item.LeadSource = False
    item.LeadDrinker = False
    item.PreparationHeld = False
    item.PreparationReady = False
    item.PreparationFailed = False
    Count += 1
    item.ShowSelectedPair()
    HoldPreparation(item)
    PreparePair(item, Utility.GetCurrentRealTime())
    MMELog.MasterDiagnostic("[MME Group Shout] reserved | cast=" + CastID + " | slot=" + item.Slot + " | source=" + source + " | drinker=" + drinker)
    Return True
EndFunction

Function EndLead(MMEBreastfeedingSession item)
    If item.LeadSource
        item.LeadSource = False
        MMEReactionAnimation.Reset(item.SourceActor, LeadOwner(item), "Shout lead-in", False)
        If MMEAnimationSafety.Owns(item.SourceActor, LeadOwner(item))
            MMEShoutBreastfeedingBridge.Alarm(item.SourceActor, "lead-in source cleanup did not release ownership")
        EndIf
    EndIf
    If item.LeadDrinker
        item.LeadDrinker = False
        MMEReactionAnimation.Reset(item.DrinkerActor, LeadOwner(item), "Shout lead-in", False)
        If MMEAnimationSafety.Owns(item.DrinkerActor, LeadOwner(item))
            MMEShoutBreastfeedingBridge.Alarm(item.DrinkerActor, "lead-in drinker cleanup did not release ownership")
        EndIf
    EndIf
EndFunction

Event OnUpdate()
    If Updating || Building || Phase == 0
        Schedule()
        Return
    EndIf
    Updating = True
    Int castToken = CastID
    Int epochToken = Epoch
    If Epoch != MMEExtensionsNative.GetMovementSlapSession()
        Recover()
        Updating = False
        Return
    EndIf
    Float now = Utility.GetCurrentRealTime()
    Bool cancelled = !MMEShoutBreastfeedingBridge.IsEnabled()
    If Phase == 1
        Bool ready = True
        Int prepareIndex = 0
        While prepareIndex < Count && !cancelled
            If !PreparePair(Worker(prepareIndex), now)
                ready = False
            EndIf
            If !CurrentBatch(castToken, epochToken)
                Return
            EndIf
            prepareIndex += 1
        EndWhile
        If ready || cancelled
            Phase = 2
            LaunchAt = now
        EndIf
    EndIf
    If Phase == 2 && now >= LaunchAt && NextLaunch < Count
        MMEBreastfeedingSession item = Worker(NextLaunch)
        If item.CastID != castToken || item.Epoch != epochToken
            MMEShoutBreastfeedingBridge.Alarm(item.SourceActor, "group reservation identity mismatch")
            Recover()
            Return
        EndIf
        NextLaunch += 1
        ; Only this pair relinquishes its lead-in. Its AI hold remains through
        ; asynchronous backend startup; later pairs retain their own holds.
        EndLead(item)
        If !CurrentBatch(castToken, epochToken)
            Return
        EndIf
        MMEActorPreparation.Handoff(item.SourceActor, LeadOwner(item))
        MMEActorPreparation.Handoff(item.DrinkerActor, LeadOwner(item))
        String sourceBlock = LaunchBlockReason(item.SourceActor)
        String drinkerBlock = LaunchBlockReason(item.DrinkerActor)
        Bool backendCalled = False
        If !cancelled && !item.PreparationFailed && sourceBlock == "" && drinkerBlock == ""
            backendCalled = True
            item.RequestID = item.RequestBreastfeeding(item.SourceActor, item.DrinkerActor, "Shout")
        EndIf
        If item.RequestID == 0
            Failed += 1
            MMELog.MasterDiagnostic("[MME Group Shout] pair skipped | cast=" + CastID + " | slot=" + item.Slot + " | cancelled=" + cancelled + " | source skip=" + sourceBlock + " | drinker skip=" + drinkerBlock + " | preparation failed=" + item.PreparationFailed + " | backend called=" + backendCalled + " | request=0")
            ReleasePreparation(item)
        EndIf
        MMELog.MasterDiagnostic("[MME Group Shout] handoff | cast=" + CastID + " | slot=" + item.Slot + " | source=" + item.SourceActor + " | drinker=" + item.DrinkerActor + " | hold=" + item.PreparationHeld + " | backend called=" + backendCalled + " | request=" + item.RequestID)
        If !CurrentBatch(castToken, epochToken)
            Return
        EndIf
        LaunchAt = Utility.GetCurrentRealTime() + 0.35
        If NextLaunch == Count
            Phase = 3
        EndIf
    EndIf
    Int live = 0
    Int pending = 0
    Int i = 0
    While i < Count
        MMEBreastfeedingSession item = Worker(i)
        If item.RequestID > 0
            If cancelled
                item.CancelBreastfeedingRequest(item.RequestID)
            EndIf
            item.HandleWatchdogUpdate()
            If !CurrentBatch(castToken, epochToken)
                Return
            EndIf
            String requestState = item.GetBreastfeedingRequestState(item.RequestID)
            If requestState == "accepted"
                pending += 1
            ElseIf requestState == "aborted" && item.GetBreastfeedingRequestFailure(item.RequestID) == "launch event unavailable"
                MMEShoutBreastfeedingBridge.Alarm(item.SourceActor, "group launch event unavailable")
            EndIf
            If item.HasOwnedSession()
                item.ObserveFeederTorso()
                live += 1
            Else
                If item.PreparationHeld
                    MMELog.MasterDiagnostic("[MME Group Shout] request terminal | cast=" + CastID + " | slot=" + item.Slot + " | request=" + item.RequestID + " | state=" + requestState + " | reason=" + item.GetBreastfeedingRequestFailure(item.RequestID))
                EndIf
                item.RestoreFeederTorso()
                ReleasePreparation(item)
            EndIf
        EndIf
        i += 1
    EndWhile
    If Phase == 3 && pending == 0 && !SummaryWritten
        SummaryWritten = True
        Started = 0
        String pairs = ""
        i = 0
        While i < Count
            MMEBreastfeedingSession confirmed = Worker(i)
            If confirmed.Highlighted
                Started += 1
                pairs += " " + MMEThoughts.ResolveActorName(confirmed.DrinkerActor) + " drinks milk from " + MMEThoughts.ResolveActorName(confirmed.SourceActor) + "."
            EndIf
            i += 1
        EndWhile
        MMELog.MasterDiagnostic("[MME Group Shout] summary | cast=" + CastID + " | selected=" + Count + " | started=" + Started + " | skipped/failed=" + (Count - Started))
        If Started > 0 && !cancelled
            MMEShoutBreastfeedingBridge.NarrateConfirmedPairs(CastID, pairs)
        EndIf
    EndIf
    If Phase == 3 && live == 0
        i = 0
        While i < Count
            ClearWorker(Worker(i))
            i += 1
        EndWhile
        Phase = 0
        MMELog.MasterDiagnostic("[MME Group Shout] batch cleanup complete | cast=" + CastID)
    EndIf
    Updating = False
    If Phase != 0
        If Phase == 3
            RegisterForSingleUpdate(1.0)
        Else
            Schedule()
        EndIf
    EndIf
EndEvent

String Function LaunchBlockReason(Actor target)
    If !MMEShoutBreastfeedingBridge.Safe(target)
        Return "actor unavailable, child or unloaded"
    EndIf
    If target.IsInCombat()
        Return "combat"
    EndIf
    If target.GetParentCell() != Game.GetPlayer().GetParentCell()
        Return "changed cell"
    EndIf
    If target.GetDistance(Game.GetPlayer()) > 2000.0
        Return "outside room range"
    EndIf
    If target.GetSitState() != 0
        Return "furniture transition not finished"
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Return MMEAnimationSafety.GetStartBlockReason(target, milkController, True)
EndFunction

Function ClearWorker(MMEBreastfeedingSession item)
    item.RestoreFeederTorso()
    EndLead(item)
    ReleasePreparation(item)
    StorageUtil.UnsetIntValue(item.SourceActor, "MMEExtensions.GroupShout.SkipStrip")
    StorageUtil.UnsetIntValue(item.DrinkerActor, "MMEExtensions.GroupShout.SkipStrip")
    item.SourceActor = None
    item.DrinkerActor = None
    item.RequestID = 0
EndFunction

Function Recover()
    UnregisterForUpdate()
    MMEActorPreparation.Recover()
    Int i = 0
    While i < 5
        MMEBreastfeedingSession item = Worker(i)
        If item != None
            item.RecoverGroupAfterLoad()
            ClearWorker(item)
        EndIf
        i += 1
    EndWhile
    Phase = 0
    Building = False
    Updating = False
    MMELog.MasterDiagnostic("[MME Group Shout] load recovery | stale identities discarded")
EndFunction

Bool Function RoutePlayerReply(String response, Int success) Global
    MMEGroupShoutController group = Get()
    If group == None
        Return False
    EndIf
    Int i = 0
    While i < 5
        MMEBreastfeedingSession item = group.Worker(i)
        If item != None && item.MatchesShoutReply(response)
            item.HandleShoutPlayerLine(response, success)
            Return True
        EndIf
        i += 1
    EndWhile
    Return False
EndFunction


MMEDebug Function ServiceForRequest(Int requestID) Global
    MMEGroupShoutController group = Get()
    If group != None
        Int i = 0
        While i < 5
            MMEBreastfeedingSession item = group.Worker(i)
            If item != None && item.GetBreastfeedingRequestState(requestID) != "unknown"
                Return item
            EndIf
            i += 1
        EndWhile
    EndIf
    Return Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEDebug
EndFunction

Bool Function CurrentBatch(Int expectedCast, Int expectedEpoch)
    Return CastID == expectedCast && Epoch == expectedEpoch && expectedEpoch == MMEExtensionsNative.GetMovementSlapSession()
EndFunction
