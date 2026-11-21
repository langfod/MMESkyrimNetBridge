Scriptname MMEPatronEncounterController extends Quest
Quest Property ExtensionsController Auto
ReferenceAlias Property MaidAlias Auto
ReferenceAlias Property PatronAlias Auto
Scene Property ApproachScene Auto
Scene Property OfferScene Auto
Scene Property AfterScene Auto
GlobalVariable Property ApproachGate Auto
FormList Property DialogVoices Auto
Int Serial = 0
Int Current = 0
Int Epoch = 0
Int FeedRequest = 0
Int ExpectedTurn = 0
Int ActiveTurn = -1
Actor Maid
Actor Patron
String Phase = "unknown"
String Failure = ""
String Owner = ""
Bool PoseHeld = False
Bool PatronHeld = False
Bool RequestBusy = False
Bool PreparationHeld = False
Int MaidPreparation = 0
Int PatronPreparation = 0
Float Deadline = 0.0
String Settings = "/MMEAlerts/Settings"

Function Trace(String detail)
    MMELog.MasterDiagnostic("[MME Patron Encounter] id=" + Current + " | state=" + Phase + " | maid=" + Maid + " | patron=" + Patron + " | " + detail)
EndFunction
Function Alarm(String reason)
    If !StorageUtil.StringListHas(Self, "MMEPatron.Alarms", reason)
        StorageUtil.StringListAdd(Self, "MMEPatron.Alarms", reason)
        MMELog.Alarm("[MME Patron Encounter] operation=encounter | id=" + Current + " | maid=" + Maid + " | patron=" + Patron + " | reason=" + reason)
    EndIf
EndFunction
Bool Function Enabled()
    Return MMEAlertsController.IsExtensionsEnabled() && JsonUtil.GetIntValue(Settings, "enablePatronEncounters", 1) == 1
EndFunction
Bool Function Busy()
    Return Phase == "preparing" || Phase == "ready_offer" || Phase == "approaching" || Phase == "offering" || Phase == "starting" || Phase == "feeding" || Phase == "aftermath"
EndFunction
MMEDebug Function FeedingService()
    Return Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEDebug
EndFunction
Bool Function Safe(Actor target)
    If target == None || target == Game.GetPlayer()
        Return False
    EndIf
    Keyword npcType = Game.GetFormFromFile(0x013794, "Skyrim.esm") as Keyword
    If npcType == None || !target.HasKeyword(npcType)
        Return False
    EndIf
    Return !target.IsDeleted() && !target.IsDead() && !target.IsDisabled() && !target.IsChild() && !target.IsInCombat() && !target.IsUnconscious() && !target.IsOnMount() && target.Is3DLoaded() && target.GetSleepState() == 0 && target.GetDistance(Game.GetPlayer()) <= 2000.0
EndFunction
Bool Function MilkRole(Actor target)
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milk == None
        Return True
    EndIf
    If StorageUtil.HasFloatValue(target, "MME.MilkMaid.Level") || milk.MilkMaid.Find(target) >= 0 || milk.MilkSlave.Find(target) >= 0
        Return True
    EndIf
    If (milk.MilkMaidFaction != None && target.IsInFaction(milk.MilkMaidFaction)) || (milk.MilkSlaveFaction != None && target.IsInFaction(milk.MilkSlaveFaction))
        Return True
    EndIf
    If Game.IsPluginInstalled("CP_Elsie.esp")
        Int[] ids = new Int[11]
        ids[0] = 0x060FDE
        ids[1] = 0x136E1B
        ids[2] = 0x09A5BD
        ids[3] = 0x0AAE86
        ids[4] = 0x0C1318
        ids[5] = 0x0C1317
        ids[6] = 0x0F32A6
        ids[7] = 0x10F955
        ids[8] = 0x0C28CE
        ids[9] = 0x07A9F5
        ids[10] = 0x000D62
        Int i = 0
        While i < 10
            Faction role = Game.GetFormFromFile(ids[i], "CP_Elsie.esp") as Faction
            If role != None && target.IsInFaction(role)
                Return True
            EndIf
            i += 1
        EndWhile
        If target.GetActorBase() == Game.GetFormFromFile(ids[10], "CP_Elsie.esp")
            Return True
        EndIf
    EndIf
    Return False
EndFunction
Bool Function Candidate(Actor target, Actor source)
    If !Safe(target) || target == source || MilkRole(target) || target.GetDistance(source) > 1500.0 || target.IsHostileToActor(source) || source.IsHostileToActor(target) || target.IsInDialogueWithPlayer() || target.GetCurrentScene() != None
        Return False
    EndIf
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Return MMEActorPreparation.SocialBlockReason(target) == ""
EndFunction
Int Function Request(Actor source, Actor explicitPatron = None, Int mode = 0)
    If RequestBusy
        Return 0
    EndIf
    RequestBusy = True
    Int result = RequestInternal(source, explicitPatron, mode)
    RequestBusy = False
    Return result
EndFunction
Int Function RequestInternal(Actor source, Actor explicitPatron, Int mode)
    Trace("request | source=" + source + " | explicit=" + explicitPatron + " | mode=" + mode)
    If !Enabled() || Busy() || mode != 0 || !Safe(source) || !MMEExtensionsAPI.IsMilkMaid(source) || MME_Storage.getMilkCurrent(source) < 1.0
        Trace("skip | disabled, busy, unsupported mode or ineligible source")
        Return 0
    EndIf
    If SKSE.GetPluginVersion("Fuz Ro D'oh") < 0
        Trace("skip | authored dialogue requires Fuz Ro D'oh")
        Debug.Notification(MMELocalization.Text("Patron offers need Fuz Ro D'oh for dialogue."))
        Return 0
    EndIf
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    String sourceBlock = MMEActorPreparation.SocialBlockReason(source)
    If source.GetCurrentScene() != None || source.IsInDialogueWithPlayer() || sourceBlock != ""
        Trace("source blocked | actor=" + source + " | scene=" + source.GetCurrentScene() + " | player dialogue=" + source.IsInDialogueWithPlayer() + " | reason=" + sourceBlock)
        Debug.Notification(MMELocalization.Text("This Milk Maid is busy right now."))
        Return 0
    EndIf
    MMEDebug feed = FeedingService()
    If feed == None || OfferScene == None || ApproachScene == None || AfterScene == None || MaidAlias == None || PatronAlias == None || ApproachGate == None || DialogVoices == None
        Alarm("required bindings missing")
        Return 0
    EndIf
    If feed.AvailableBFBackend() == "" || feed.BFIsBusy()
        Trace("skip | breastfeeding backend absent or busy")
        Return 0
    EndIf
    Actor chosen = explicitPatron
    If chosen == None
        Actor[] nearby = MMEExtensionsNative.GetNearbyActors(2000.0)
        Int count = 0
        Int i = 0
        While i < nearby.Length
            If Candidate(nearby[i], source)
                count += 1
                If Utility.RandomInt(1, count) == 1
                    chosen = nearby[i]
                EndIf
            EndIf
            i += 1
        EndWhile
        Trace("selection | candidates=" + count + " | chosen=" + chosen)
    EndIf
    If !Candidate(chosen, source)
        Debug.Notification(MMELocalization.Text("No thirsty patrons nearby."))
        Return 0
    EndIf
    Serial += 1
    Current = Serial
    Epoch = MMEExtensionsNative.GetMovementSlapSession()
    Maid = source
    Patron = chosen
    Owner = "PatronEncounter." + Current
    Failure = ""
    ExpectedTurn = 0
    ActiveTurn = -1
    FeedRequest = 0
    Phase = "preparing"
    VoiceType sourceVoice = Maid.GetLeveledActorBase().GetVoiceType()
    VoiceType patronVoice = Patron.GetLeveledActorBase().GetVoiceType()
    If sourceVoice != None && !DialogVoices.HasForm(sourceVoice)
        DialogVoices.AddForm(sourceVoice)
    EndIf
    If patronVoice != None && !DialogVoices.HasForm(patronVoice)
        DialogVoices.AddForm(patronVoice)
    EndIf
    MaidAlias.ForceRefTo(Maid)
    PatronAlias.ForceRefTo(Patron)
    MMEFullnessState.Block(Maid, Owner, True)
    MMEFullnessState.Block(Patron, Owner, True)
    PreparationHeld = True
    MaidPreparation = MMEActorPreparation.BeginSocial(Maid, Owner)
    PatronPreparation = MMEActorPreparation.BeginSocial(Patron, Owner)
    If MaidPreparation <= 0 || PatronPreparation <= 0
        Finish(False, "ordinary activity preparation declined")
        Return 0
    EndIf
    Deadline = Utility.GetCurrentRealTime() + 10.0
    RegisterForSingleUpdate(1.0)
    Trace("accepted | preparing ordinary activities | maidSit=" + Maid.GetSitState() + " | patronSit=" + Patron.GetSitState())
    Return Current
EndFunction
Function BeginApproach()
    ; Drop both temporary AI packages, retain the same owner reservations.
    If !MMEActorPreparation.ReleaseFrameworkHold(Maid, Owner) || !MMEActorPreparation.ReleaseFrameworkHold(Patron, Owner)
        Finish(False, "preparation approach handoff failed")
        Return
    EndIf
    PoseHeld = True
    PatronHeld = True
    StorageUtil.SetStringValue(Patron, "MMEExtensions.MinorAnimation.MovementOwner", Owner)
    Patron.SetDontMove(True)
    Patron.EvaluatePackage()
    Phase = "approaching"
    ApproachGate.SetValue(1.0)
    ApproachScene.Start()
    Deadline = Utility.GetCurrentRealTime() + 35.0
    Trace("preparation ready | both standing | travel requested")
EndFunction
Function ReleasePreparation()
    If PreparationHeld
        MMEActorPreparation.Release(Maid, Owner, "patron encounter handoff/cleanup")
        MMEActorPreparation.Release(Patron, Owner, "patron encounter handoff/cleanup")
        PreparationHeld = False
        MaidPreparation = 0
        PatronPreparation = 0
    EndIf
EndFunction
Function BeginOffer()
    If Maid.GetSitState() != 0 || Patron.GetSitState() != 0
        Finish(False, "actor returned to furniture before offer")
        Return
    EndIf
    If !MMEAnimationSafety.Owns(Maid, Owner) || !MMEAnimationSafety.Owns(Patron, Owner)
        Finish(False, "reservation changed during approach")
        Return
    EndIf
    ApproachGate.SetValue(0.0)
    ApproachScene.Stop()
    StorageUtil.SetStringValue(Maid, "MMEExtensions.MinorAnimation.MovementOwner", Owner)
    Maid.SetDontMove(True)
    Maid.EvaluatePackage()
    Phase = "ready_offer"
    Deadline = Utility.GetCurrentRealTime() + 10.0
    Trace("approach ended | waiting for scene ownership release")
EndFunction
Function LineBegin(Int turn, Actor speaker)
    Trace("line begin callback | turn=" + turn + " | expected=" + ExpectedTurn + " | active=" + ActiveTurn + " | speaker=" + speaker)
    If !Busy() || turn != ExpectedTurn || ActiveTurn != -1 || Epoch != MMEExtensionsNative.GetMovementSlapSession()
        Return
    EndIf
    Actor expected = Maid
    If turn == 1 || turn == 3
        expected = Patron
    EndIf
    If speaker != expected
        Alarm("dialogue speaker mismatch")
        Finish(False, "dialogue binding mismatch")
        Return
    EndIf
    ActiveTurn = turn
    Trace("line begin | turn=" + turn + " | speaker=" + speaker)
    If PoseHeld && (turn == 0 || turn == 2)
        Idle pose = Game.GetFormFromFile(0x0B240A, "Skyrim.esm") as Idle
        If turn == 0 && Game.IsPluginInstalled("ZaZAnimationPack.esm")
            Idle hips = Game.GetFormFromFile(0x0221B9, "ZaZAnimationPack.esm") as Idle
            If hips != None
                pose = hips
            EndIf
        EndIf
        If pose == None || !Maid.PlayIdle(pose)
            Trace("pose skipped | hands-behind idle unavailable")
        EndIf
    EndIf
EndFunction
Function LineDone(Int turn, Actor speaker)
    Trace("line end callback | turn=" + turn + " | expected=" + ExpectedTurn + " | active=" + ActiveTurn + " | speaker=" + speaker)
    If !Busy() || ActiveTurn != turn || ExpectedTurn != turn
        Return
    EndIf
    Actor expected = Maid
    If turn == 1 || turn == 3
        expected = Patron
    EndIf
    If speaker != expected
        Return
    EndIf
    ExpectedTurn += 1
    ActiveTurn = -1
    Trace("line complete | turn=" + turn)
EndFunction
Function ReleasePose()
    If PatronHeld
        MMEMinorAnimations.ReleaseMovement(Patron, Owner)
        MMEAnimationSafety.Release(Patron, Owner)
        PatronHeld = False
    EndIf
    If PoseHeld
        If MMEAnimationSafety.Owns(Maid, Owner)
            MMEMinorAnimations.Cancel(Maid, Owner, "Patron encounter pose", False)
        EndIf
        PoseHeld = False
    EndIf
EndFunction
Event OnUpdate()
    If !Busy()
        Return
    EndIf
    If !Enabled() || Epoch != MMEExtensionsNative.GetMovementSlapSession() || !Safe(Maid) || !Safe(Patron) || Maid.IsHostileToActor(Patron) || Patron.IsHostileToActor(Maid)
        Finish(False, "interrupted or disabled")
        Return
    EndIf
    MMEDebug feed = FeedingService()
    If Phase == "preparing"
        String maidBlock = MMEActorPreparation.SocialBlockReason(Maid, Owner)
        String patronBlock = MMEActorPreparation.SocialBlockReason(Patron, Owner)
        Int maidReady = MMEActorPreparation.GetReadiness(Maid, Owner, MaidPreparation)
        Int patronReady = MMEActorPreparation.GetReadiness(Patron, Owner, PatronPreparation)
        If maidBlock != "" || patronBlock != "" || maidReady < 0 || patronReady < 0
            Trace("preparation interrupted | maid=" + maidBlock + " | patron=" + patronBlock)
            Finish(False, "preparation interrupted")
            Return
        ElseIf maidReady == 1 && patronReady == 1
            BeginApproach()
        EndIf
    ElseIf Phase == "approaching" && Maid.GetDistance(Patron) <= 140.0
        BeginOffer()
    ElseIf Phase == "ready_offer"
        If Maid.GetCurrentScene() == None && Patron.GetCurrentScene() == None
            Phase = "offering"
            Deadline = Utility.GetCurrentRealTime() + 65.0
            OfferScene.Start()
            Trace("offer scene requested")
        ElseIf (Maid.GetCurrentScene() != None && Maid.GetCurrentScene() != ApproachScene) || (Patron.GetCurrentScene() != None && Patron.GetCurrentScene() != ApproachScene)
            Finish(False, "another scene took over the actors")
            Return
        EndIf
    ElseIf Phase == "offering" && !OfferScene.IsPlaying()
        If ExpectedTurn == 3 && ActiveTurn == -1
            ReleasePose()
            ReleasePreparation()
            Phase = "starting"
            FeedRequest = feed.RequestBreastfeeding(Maid, Patron, "PatronEncounter")
            Deadline = Utility.GetCurrentRealTime() + 45.0
            Trace("breastfeeding handoff | request=" + FeedRequest)
            If FeedRequest <= 0
                Finish(False, "feeding request declined")
                Return
            EndIf
        Else
            Finish(False, "offer scene ended before confirmed acceptance/invitation")
            Return
        EndIf
    ElseIf Phase == "starting" || Phase == "feeding"
        String feedState = feed.GetBreastfeedingRequestState(FeedRequest)
        If feedState == "started"
            If Phase != "feeding"
                Phase = "feeding"
                Deadline = Utility.GetCurrentRealTime() + 600.0
                Trace("feeding confirmed")
            EndIf
        ElseIf feedState == "completed"
            Phase = "aftermath"
            Deadline = Utility.GetCurrentRealTime() + 40.0
            AfterScene.Start()
            Trace("aftermath requested | feeding completed")
        ElseIf feedState == "aborted" || feedState == "unknown"
            Finish(False, "feeding " + feedState + ": " + feed.GetBreastfeedingRequestFailure(FeedRequest))
            Return
        EndIf
    ElseIf Phase == "aftermath" && !AfterScene.IsPlaying()
        Finish(ExpectedTurn == 5, "aftermath ended")
        Return
    EndIf
    If !Busy()
        Return
    EndIf
    If Utility.GetCurrentRealTime() > Deadline
        If Phase != "preparing"
            Alarm("phase confirmation timed out: " + Phase)
        EndIf
        Finish(False, "phase timeout")
        Return
    EndIf
    RegisterForSingleUpdate(1.0)
EndEvent
Function Finish(Bool success, String reason)
    String oldPhase = Phase
    Phase = "cancelled"
    If success
        Phase = "completed"
    Else
        Failure = reason
    EndIf
    UnregisterForUpdate()
    If ApproachGate != None
        ApproachGate.SetValue(0.0)
    EndIf
    If ApproachScene != None && ApproachScene.IsPlaying()
        ApproachScene.Stop()
    EndIf
    If OfferScene != None && OfferScene.IsPlaying()
        OfferScene.Stop()
    EndIf
    If AfterScene != None && AfterScene.IsPlaying()
        AfterScene.Stop()
    EndIf
    If FeedRequest > 0 && !success
        MMEDebug feed = FeedingService()
        If feed != None
            feed.CancelBreastfeedingRequest(FeedRequest)
        EndIf
    EndIf
    ReleasePose()
    ReleasePreparation()
    If MaidAlias != None
        MaidAlias.Clear()
    EndIf
    If PatronAlias != None
        PatronAlias.Clear()
    EndIf
    If Maid != None
        MMEFullnessState.Block(Maid, Owner, False)
        If oldPhase == "approaching"
            Maid.EvaluatePackage()
        EndIf
    EndIf
    If Patron != None
        MMEFullnessState.Block(Patron, Owner, False)
    EndIf
    Trace("cleanup | success=" + success + " | reason=" + reason)
    Maid = None
    Patron = None
    Owner = ""
EndFunction
Function Recover()
    RequestBusy = False
    If Busy()
        Finish(False, "save loaded")
    EndIf
    Current = 0
    Phase = "unknown"
    Epoch = MMEExtensionsNative.GetMovementSlapSession()
EndFunction
String Function StateFor(Int token)
    If token <= 0 || token != Current || Epoch != MMEExtensionsNative.GetMovementSlapSession()
        Return "unknown"
    EndIf
    Return Phase
EndFunction
String Function FailureFor(Int token)
    If StateFor(token) == "unknown"
        Return "unknown or expired encounter"
    EndIf
    Return Failure
EndFunction
Bool Function Cancel(Int token)
    If token != Current || !Busy()
        Return False
    EndIf
    Finish(False, "cancelled by caller")
    Return True
EndFunction
