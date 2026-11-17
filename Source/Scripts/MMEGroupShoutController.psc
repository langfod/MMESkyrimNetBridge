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
    If !MMEShoutBreastfeedingBridge.Safe(target) || target.IsInCombat() || target.GetParentCell() != Game.GetPlayer().GetParentCell()
        Return False
    EndIf
    Keyword humanoid = Game.GetFormFromFile(0x00013794, "Skyrim.esm") as Keyword
    If humanoid == None || !target.HasKeyword(humanoid) || target.GetDistance(Game.GetPlayer()) > 2000.0 || (target != Game.GetPlayer() && !Game.GetPlayer().HasLOS(target))
        Return False
    EndIf
    ActorBase baseInfo = target.GetLeveledActorBase()
    If baseInfo == None || baseInfo.GetSex() < 0 || baseInfo.GetSex() > 1 || WorkerForActor(target) != None
        Return False
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If MMEAnimationSafety.GetStartBlockReason(target, milkController, True) != ""
        Return False
    EndIf
    MMEDebug main = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEDebug
    Return main != None && !main.OwnsParticipant(target)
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
    LeadIn = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableShoutArousalLeadIn", 1) == 1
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
        Int limit = 3
        If tier == 3
            limit = 5
        EndIf
        Actor[] candidates = MMEExtensionsNative.GetNearbyActors(2000.0)
        ; Fisher-Yates: random order without repeated random searches.
        Int i = candidates.Length - 1
        While i > 0
            Int j = Utility.RandomInt(0, i)
            Actor swap = candidates[i]
            candidates[i] = candidates[j]
            candidates[j] = swap
            i -= 1
        EndWhile
        i = 0
        While i < candidates.Length && Count < limit
            Actor source = candidates[i]
            If source != Game.GetPlayer() && Eligible(source) && MMEShoutBreastfeedingBridge.IsSourceEligible(source, "Shout")
                Bool paired = False
                Int selectionPass = 0
                ; Preserve scarce sources: prefer drinker-only actors first.
                ; Both classes retain their shuffled, random order.
                While selectionPass < 2 && !paired
                    Int j = 0
                    While j < candidates.Length && !paired
                        Actor drinker = candidates[j]
                        If drinker != Game.GetPlayer() && drinker != source && Eligible(drinker)
                            If selectionPass == 1 || !MMEShoutBreastfeedingBridge.IsSourceEligible(drinker, "Shout")
                                paired = Reserve(source, drinker)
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
        Int i = 0
        While i < Count
            MMEBreastfeedingSession item = Worker(i)
            If LeadIn
                String owner = LeadOwner(item)
                item.LeadSource = MMEReactionAnimation.StartCustomEvent(item.SourceActor, owner, "Shout lead-in", MMEArousalAnimations.GetAnimationEvent(3, item.SourceActor.GetLeveledActorBase().GetSex() == 1), True, False)
                item.LeadDrinker = MMEReactionAnimation.StartCustomEvent(item.DrinkerActor, owner, "Shout lead-in", MMEArousalAnimations.GetAnimationEvent(3, item.DrinkerActor.GetLeveledActorBase().GetSex() == 1), True, False)
            EndIf
            i += 1
        EndWhile
        ReadyAt = Utility.GetCurrentRealTime()
        If LeadIn
            ReadyAt += 3.0
        EndIf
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
    item.ConfigureSessionSlot(Count + 1)
    item.SourceActor = source
    item.DrinkerActor = drinker
    item.CastID = CastID
    item.Epoch = Epoch
    item.RequestID = 0
    item.Highlighted = False
    item.LeadSource = False
    item.LeadDrinker = False
    Count += 1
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
    If Phase == 1 && (now >= ReadyAt || cancelled)
        Phase = 2
        Int i = 0
        While i < Count
            EndLead(Worker(i))
            If !CurrentBatch(castToken, epochToken)
                Return
            EndIf
            i += 1
        EndWhile
        LaunchAt = now
    EndIf
    If Phase == 2 && now >= LaunchAt && NextLaunch < Count
        MMEBreastfeedingSession item = Worker(NextLaunch)
        If item.CastID != castToken || item.Epoch != epochToken
            MMEShoutBreastfeedingBridge.Alarm(item.SourceActor, "group reservation identity mismatch")
            Recover()
            Return
        EndIf
        NextLaunch += 1
        String sourceBlock = LaunchBlockReason(item.SourceActor)
        String drinkerBlock = LaunchBlockReason(item.DrinkerActor)
        If !cancelled && sourceBlock == "" && drinkerBlock == ""
            item.RequestID = item.RequestBreastfeeding(item.SourceActor, item.DrinkerActor, "Shout")
        EndIf
        If item.RequestID == 0
            Failed += 1
            MMELog.MasterDiagnostic("[MME Group Shout] pair skipped | cast=" + CastID + " | slot=" + item.Slot + " | cancelled=" + cancelled + " | source skip=" + sourceBlock + " | drinker skip=" + drinkerBlock + " | backend returned no request")
        EndIf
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
                live += 1
            EndIf
        EndIf
        i += 1
    EndWhile
    If Phase == 3 && pending == 0 && !SummaryWritten
        SummaryWritten = True
        Started = 0
        i = 0
        While i < Count
            If Worker(i).Highlighted
                Started += 1
            EndIf
            i += 1
        EndWhile
        MMELog.MasterDiagnostic("[MME Group Shout] summary | cast=" + CastID + " | selected=" + Count + " | started=" + Started + " | skipped/failed=" + (Count - Started))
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
    If target.GetDistance(Game.GetPlayer()) > 2000.0 || (target != Game.GetPlayer() && !Game.GetPlayer().HasLOS(target))
        Return "outside room range or line of sight"
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Return MMEAnimationSafety.GetStartBlockReason(target, milkController, True)
EndFunction

Function ClearWorker(MMEBreastfeedingSession item)
    EndLead(item)
    StorageUtil.UnsetIntValue(item.SourceActor, "MMEExtensions.GroupShout.SkipStrip")
    StorageUtil.UnsetIntValue(item.DrinkerActor, "MMEExtensions.GroupShout.SkipStrip")
    item.SourceActor = None
    item.DrinkerActor = None
    item.RequestID = 0
EndFunction

Function Recover()
    UnregisterForUpdate()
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
