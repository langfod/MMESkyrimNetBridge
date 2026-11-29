Scriptname MMEPatronEncounterController extends Quest
Quest Property ExtensionsController Auto
Package Property NPCTravel Auto
Package Property PlayerTravel Auto
MMEDebug Property PrivateBackend Auto
Bool Function HasActor(Actor target)
    Return target != None && (Busy() || Cleaning) && (Maid == target || Patron == target)
EndFunction
ReferenceAlias Property MaidAlias Auto
ReferenceAlias Property PatronAlias Auto
Scene Property ApproachScene Auto
Scene Property OfferScene Auto
Scene Property AfterScene Auto
Scene Property PlayerApproachScene Auto
Scene Property PlayerOfferScene Auto
GlobalVariable Property ApproachGate Auto
FormList Property DialogVoices Auto
Int Serial = 0
Int Current = 0
Int Epoch = 0
Int FeedRequest = 0
Int ExpectedTurn = 0
Int ActiveTurn = -1
String ClosingSubtitle = ""
Actor Maid
Actor Patron
String Phase = "unknown"
String Failure = ""
String Owner = ""
String LastHandoffWait = ""
Bool PoseHeld = False
Bool PatronHeld = False
Bool RequestBusy = False
Bool DispatchBusy = False
Int AutoEpisode = 0
Int AutoEpoch = 0
Bool AutoFeedingObserved = False

Int Function Dispatch(Actor source, Actor receiver, Int mode)
    If DispatchBusy
        Return Reject("pair selection in progress", MMELocalization.Text("A patron offer is already in progress."))
    EndIf
    DispatchBusy = True
    MMEPatronEncounterController worker = MMEPatronEncounterCoordinator.Available()
    Int token = 0
    If worker != None
        token = worker.Request(source, receiver, mode)
    EndIf
    DispatchBusy = False
    Return token
EndFunction
Int Function DispatchAutomatic(Actor source, Int episode, Int clientRuntime)
    If DispatchBusy
        Return 0
    EndIf
    DispatchBusy = True
    MMEPatronEncounterController worker = MMEPatronEncounterCoordinator.Available()
    Int token = 0
    If worker != None
        token = worker.RequestAutomatic(source, episode, clientRuntime)
    EndIf
    DispatchBusy = False
    Return token
EndFunction
Int Function RequestAutomatic(Actor source, Int episode, Int clientRuntime)
    If RequestBusy || Cleaning || episode <= 0 || clientRuntime != MMEExtensionsNative.GetMovementSlapSession() || source == Game.GetPlayer()
        Return 0
    EndIf
    RequestBusy = True
    Int result = RequestInternal(source, None, 0, episode, clientRuntime)
    RequestBusy = False
    Return result
EndFunction
Function PublishAutomatic(Actor source, Int episode, Int clientRuntime, Int token, String outcome, Bool observed, String reason)
    If source == None || episode <= 0
        Return
    EndIf
    Int handle = ModEvent.Create("MMEExtensions_AutoPatronOutcome")
    If handle == 0
        Alarm("automatic outcome event allocation failed")
        Return
    EndIf
    ModEvent.PushForm(handle, source)
    ModEvent.PushInt(handle, episode)
    ModEvent.PushInt(handle, clientRuntime)
    ModEvent.PushInt(handle, token)
    ModEvent.PushString(handle, outcome)
    ModEvent.PushBool(handle, observed)
    ModEvent.PushString(handle, reason)
    If !ModEvent.Send(handle)
        Alarm("automatic outcome event delivery failed")
    EndIf
EndFunction
Bool PreparationHeld = False
Bool PlayerSource = False
Bool PlayerReceives = False
Bool DirectDialogue = False
Scene Property PlayerReceiveScene Auto
Function QueueDialoguePair(Actor source, Actor receiver)
    Quest ownerQuest = Self
    MMEPatronDialogue dialogue = ownerQuest as MMEPatronDialogue
    If dialogue == None
        Alarm("patron dialogue script binding missing")
        Return
    EndIf
    dialogue.QueuePair(source, receiver)
EndFunction

Bool Function CanQueueDialogue()
    Return !Busy() && !RequestBusy && !Cleaning
EndFunction

Bool PlayerMovementHeld = False
Bool CancelRequested = False
Bool Cleaning = False
Bool AutomaticPatron = False
Bool StandRetryUsed = False
Bool AlternateUsed = False
Actor RetryPatron
Int MaidPreparation = 0
Int PatronPreparation = 0
Float Deadline = 0.0
Float RequestedAt = 0.0
Float PoseRequestedAt = 0.0
String PoseEvent = ""
Int PoseTurn = -1
Bool PoseStartConfirmed = False
Bool PatronGestureActive = False
Bool PatronGestureConfirmed = False
Float PatronGestureAt = 0.0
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
    Return Phase == "clicked_closing" || Phase == "preparing" || Phase == "retrying" || Phase == "ready_offer" || Phase == "approaching" || Phase == "settling_offer" || Phase == "opening_offer" || Phase == "offering" || Phase == "starting" || Phase == "feeding" || Phase == "aftermath"
EndFunction
MMEDebug Function FeedingService()
    If PrivateBackend != None
        Return PrivateBackend
    EndIf
    Return Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEDebug
EndFunction
Bool Function Safe(Actor target)
    If target == None
        Return False
    EndIf
    Keyword npcType = Game.GetFormFromFile(0x013794, "Skyrim.esm") as Keyword
    If target != Game.GetPlayer() && (npcType == None || !target.HasKeyword(npcType))
        Return False
    EndIf
    Return !target.IsDeleted() && !target.IsDead() && !target.IsDisabled() && !target.IsChild() && !target.IsInCombat() && !target.IsUnconscious() && !target.IsOnMount() && target.Is3DLoaded() && target.GetSleepState() == 0 && target.GetDistance(Game.GetPlayer()) <= 2000.0
EndFunction
Bool Function MilkRole(Actor target, MilkQUEST milk, Form[] elsieRoles)
    Return MilkRoleForOffer(target, milk, elsieRoles, False)
EndFunction

Bool Function MilkRoleForOffer(Actor target, MilkQUEST milk, Form[] elsieRoles, Bool allowInvitedMaid)
    If milk == None
        Return True
    EndIf
    If milk.MilkSlave.Find(target) >= 0 || (milk.MilkSlaveFaction != None && target.IsInFaction(milk.MilkSlaveFaction))
        Return True
    EndIf
    If !allowInvitedMaid && (StorageUtil.HasFloatValue(target, "MME.MilkMaid.Level") || milk.MilkMaid.Find(target) >= 0 || (milk.MilkMaidFaction != None && target.IsInFaction(milk.MilkMaidFaction)))
        Return True
    EndIf
    If elsieRoles.Length == 11
        Int i = 0
        While i < 10
            Faction role = elsieRoles[i] as Faction
            If role != None && target.IsInFaction(role)
                Return True
            EndIf
            i += 1
        EndWhile
        Return target.GetActorBase() == elsieRoles[10]
    EndIf
    Return False
EndFunction
Form[] Function GetElsiePatronExclusions()
    If !Game.IsPluginInstalled("CP_Elsie.esp")
        Return new Form[1]
    EndIf
    Form[] roles = new Form[11]
    roles[0] = Game.GetFormFromFile(0x060FDE, "CP_Elsie.esp")
    roles[1] = Game.GetFormFromFile(0x136E1B, "CP_Elsie.esp")
    roles[2] = Game.GetFormFromFile(0x09A5BD, "CP_Elsie.esp")
    roles[3] = Game.GetFormFromFile(0x0AAE86, "CP_Elsie.esp")
    roles[4] = Game.GetFormFromFile(0x0C1318, "CP_Elsie.esp")
    roles[5] = Game.GetFormFromFile(0x0C1317, "CP_Elsie.esp")
    roles[6] = Game.GetFormFromFile(0x0F32A6, "CP_Elsie.esp")
    roles[7] = Game.GetFormFromFile(0x10F955, "CP_Elsie.esp")
    roles[8] = Game.GetFormFromFile(0x0C28CE, "CP_Elsie.esp")
    roles[9] = Game.GetFormFromFile(0x07A9F5, "CP_Elsie.esp")
    roles[10] = Game.GetFormFromFile(0x000D62, "CP_Elsie.esp")
    Return roles
EndFunction
Bool Function Candidate(Actor target, Actor source)
    Return CandidateForOffer(target, source, False)
EndFunction

Bool Function CandidateForOffer(Actor target, Actor source, Bool allowInvitedMaid)
    If target == None || target == source || target == Game.GetPlayer()
        Return False
    EndIf
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Return CandidateInSearchForOffer(target, source, source.GetDistance(target), milk, GetElsiePatronExclusions(), allowInvitedMaid)
EndFunction
Bool Function CandidateInSearch(Actor target, Actor source, Float distance, MilkQUEST milk, Form[] elsieRoles)
    Return CandidateInSearchForOffer(target, source, distance, milk, elsieRoles, False)
EndFunction

Bool Function CandidateInSearchForOffer(Actor target, Actor source, Float distance, MilkQUEST milk, Form[] elsieRoles, Bool allowInvitedMaid)
    If distance > 1500.0 || !Safe(target) || target.IsHostileToActor(source) || source.IsHostileToActor(target) || target.IsInDialogueWithPlayer() || target.GetCurrentScene() != None || MilkRoleForOffer(target, milk, elsieRoles, allowInvitedMaid)
        Return False
    EndIf
    Return MMEActorPreparation.SocialBlockReason(target) == "" && !MMEPatronEncounterCoordinator.Reserved(target)
EndFunction
Int Function Request(Actor source, Actor explicitPatron = None, Int mode = 0)
    If RequestBusy || Cleaning
        Return Reject("request already being checked", MMELocalization.Text("A patron offer is already in progress."))
    EndIf
    RequestBusy = True
    Int result = RequestInternal(source, explicitPatron, mode)
    RequestBusy = False
    Return result
EndFunction
Actor ClickListener
Actor ClickPlayer
Float ClickOrigin
Bool ClickPoseSeen
Bool ClickLaughSeen

Int Function RequestClickedOffer(Actor source, Actor receiver, Float clickedAt = -1.0)
    If !CanQueueDialogue() || source != Game.GetPlayer() || receiver == None
        Return 0
    EndIf
    RequestBusy = True
    Int clickEpoch = MMEExtensionsNative.GetMovementSlapSession()
    ClickOrigin = clickedAt
    ClickListener = receiver
    ClickPlayer = source
    ClickPoseSeen = False
    ClickLaughSeen = False
    If MMEPatronEncounterAPI.FeedingHasPairMember(source, receiver)
        Trace("clicked cue skipped | feeding pending or active | source=" + source + " | receiver=" + receiver)
        StorageUtil.UnsetFormValue(source, "MME.Patron.EarlyListener")
        StorageUtil.UnsetFloatValue(source, "MME.Patron.EarlyAt")
        ClickListener = None
        ClickPlayer = None
        RequestBusy = False
        Return 0
    EndIf
    RegisterForAnimationEvent(receiver, "IdleLaugh")
    RegisterForAnimationEvent(source, "ELVHandsBehindPose")
    ; Engine-owned INFO idles bypass the pair guard. Cue both actors here.
    Bool customOpening = MiscUtil.FileExists("Data/meshes/actors/character/animations/CP_Elsie/HandsBehindPose.hkx") && MiscUtil.FileExists("Data/meshes/actors/character/behaviors/FNIS_CP_Elsie_Behavior.hkx")
    Float earlyAt = StorageUtil.GetFloatValue(source, "MME.Patron.EarlyAt", -100.0)
    Float earlyAge = clickedAt - earlyAt
    Bool earlyPose = earlyAge >= 0.0 && earlyAge < 30.0 && StorageUtil.GetFormValue(source, "MME.Patron.EarlyListener") == receiver
    StorageUtil.UnsetFormValue(source, "MME.Patron.EarlyListener")
    StorageUtil.UnsetFloatValue(source, "MME.Patron.EarlyAt")
    Bool openingSent = earlyPose
    Idle laugh = Game.GetFormFromFile(0x075C5F, "Skyrim.esm") as Idle
    If laugh
        receiver.PlayIdle(laugh)
    EndIf
    If earlyPose
        Trace("early opening reused | seconds before reply=" + earlyAge)
    ElseIf customOpening
        Debug.SendAnimationEvent(source, "ELVHandsBehindPose")
        openingSent = True
    Else
        Idle vanillaOpening = Game.GetFormFromFile(0x0B240A, "Skyrim.esm") as Idle
        If vanillaOpening
            openingSent = source.PlayIdle(vanillaOpening)
        EndIf
    EndIf
    Trace("clicked opening cue | custom=" + customOpening + " | seconds from INFO=" + (Utility.GetCurrentRealTime() - ClickOrigin))
    Int result = RequestInternal(source, receiver, 2, 0, 0, clickEpoch)
    CloseClickObservers()
    If result <= 0 && openingSent && clickEpoch == MMEExtensionsNative.GetMovementSlapSession()
        String blocked = "feeding pending or active"
        If !MMEPatronEncounterAPI.FeedingHasPairMember(source, receiver)
            blocked = "actor has a new owner or scene"
            If source.GetCurrentScene() == None && MMEAnimationSafety.GetOwner(source) == ""
                blocked = MMEAnimationSafety.ExternalResetBlockReason(source, Quest.GetQuest("MME_MilkQUEST") as MilkQUEST)
            EndIf
        EndIf
        If blocked == ""
            Debug.SendAnimationEvent(source, "IdleForceDefaultState")
            Trace("clicked cue reset sent | source=" + source + " | receiver=" + receiver)
        Else
            Trace("clicked cue reset skipped | source=" + source + " | receiver=" + receiver + " | reason=" + blocked)
        EndIf
    EndIf
    If clickEpoch == MMEExtensionsNative.GetMovementSlapSession()
        RequestBusy = False
    EndIf
    Return result
EndFunction

Int Function Reject(String reason, String notificationText)
    Trace("skip | " + reason)
    Debug.Notification(notificationText)
    Return 0
EndFunction
Int Function RequestInternal(Actor source, Actor explicitPatron, Int mode, Int autoClientEpisode = 0, Int autoClientEpoch = 0, Int clickEpoch = -1)
    Float enteredAt = Utility.GetCurrentRealTime()
    Trace("request | source=" + source + " | explicit=" + explicitPatron + " | mode=" + mode)
    If mode != 0 && mode != 2
        Trace("skip | unsupported dialogue mode=" + mode)
        Return 0
    EndIf
    If !Enabled()
        Return Reject("patron offers or Extensions disabled", MMELocalization.Text("Patron offers are disabled."))
    EndIf
    If Busy()
        If source == Maid && (Phase == "preparing" || Phase == "approaching" || Phase == "retrying")
            Return Reject("same maid is already looking | source=" + source, MMELocalization.Text("This Milk Maid is already looking for a patron."))
        EndIf
        Return Reject("encounter already in progress", MMELocalization.Text("A patron offer is already in progress."))
    EndIf
    If MMEPatronEncounterCoordinator.Reserved(source) || (explicitPatron != None && MMEPatronEncounterCoordinator.Reserved(explicitPatron))
        Return Reject("actor reserved", MMELocalization.Text("A patron offer is already in progress."))
    EndIf
    If !Safe(source)
        Return Reject("source unavailable | source=" + source, MMELocalization.Text("This Milk Maid is unavailable right now."))
    EndIf
    If !MMEExtensionsAPI.IsMilkMaid(source)
        Return Reject("source is not a Milk Maid | source=" + source, MMELocalization.Text("Only Milk Maids can find a patron."))
    EndIf
    Actor playerActor = Game.GetPlayer()
    Bool playerOffer = source == playerActor
    Bool playerReceive = mode == 2 && explicitPatron == playerActor
    If mode == 2 && (explicitPatron == None || source == explicitPatron || source.GetParentCell() != explicitPatron.GetParentCell() || ((playerOffer || playerReceive) && !DialoguePairInRange(source, explicitPatron)))
        Return Reject("dialogue pair no longer in range", MMELocalization.Text("This Milk Maid is unavailable right now."))
    EndIf
    If playerReceive && PlayerReceiveScene == None
        Alarm("player receive scene binding missing")
        Return 0
    EndIf
    If playerOffer && clickEpoch < 0 && (!Game.IsMovementControlsEnabled() || source.GetSitState() != 0)
        Return Reject("player movement unavailable", MMELocalization.Text("Stand up and regain movement before looking for a patron."))
    EndIf
    If playerOffer && (PlayerApproachScene == None || PlayerOfferScene == None)
        Alarm("player patron scene bindings missing")
        Return Reject("player patron scene bindings missing", MMELocalization.Text("Patron offers are unavailable. Check your MME Extensions installation."))
    EndIf
    If SKSE.GetPluginVersion("Fuz Ro D'oh") < 0
        Trace("skip | authored dialogue requires Fuz Ro D'oh")
        Debug.Notification(MMELocalization.Text("Patron offers need Fuz Ro D'oh for dialogue."))
        Return 0
    EndIf
    MMEDebug feed = FeedingService()
    If feed == None || OfferScene == None || ApproachScene == None || AfterScene == None || MaidAlias == None || PatronAlias == None || ApproachGate == None || DialogVoices == None
        Alarm("required bindings missing")
        Return Reject("required bindings missing", MMELocalization.Text("Patron offers are unavailable. Check your MME Extensions installation."))
    EndIf
    Float backendCheckAt = Utility.GetCurrentRealTime()
    String readyBackend = feed.AvailableBFBackend()
    Trace("timing | backend=" + readyBackend + " | seconds=" + (Utility.GetCurrentRealTime() - backendCheckAt))
    If readyBackend == ""
        If Game.GetModByName("SexLab.esm") == 255
            Return Reject("SexLab missing and OStim unavailable", MMELocalization.Text("SexLab is not installed and OStim is not ready."))
        EndIf
        Return Reject("SexLab breastfeeding unavailable and OStim not ready", MMELocalization.Text("Check SexLab setup and its breastfeeding animations. OStim is not ready."))
    EndIf
    If clickEpoch >= 0
        ; The INFO owns the opening idle. Check prerequisites during its goodbye,
        ; then let normal actor preparation take over only after dialogue releases.
        Trace("clicked offer checks ready | elapsed=" + (Utility.GetCurrentRealTime() - enteredAt))
        RegisterPairVoices(source, explicitPatron)
        Float untilClose = Utility.GetCurrentRealTime() + 20.0
        While UI.IsMenuOpen("Dialogue Menu") && Utility.GetCurrentRealTime() < untilClose && clickEpoch == MMEExtensionsNative.GetMovementSlapSession()
            Actor listener = Game.GetDialogueTarget() as Actor
            If listener != None && listener != explicitPatron
                Trace("clicked offer cancelled | conversation target changed")
                Return 0
            EndIf
            Utility.WaitMenuMode(0.1)
        EndWhile
        Float closedAt = Utility.GetCurrentRealTime()
        While explicitPatron.IsInDialogueWithPlayer() && !UI.IsMenuOpen("Dialogue Menu") && Utility.GetCurrentRealTime() - closedAt < 3.0 && clickEpoch == MMEExtensionsNative.GetMovementSlapSession()
            Utility.WaitMenuMode(0.1)
        EndWhile
        If clickEpoch != MMEExtensionsNative.GetMovementSlapSession() || UI.IsMenuOpen("Dialogue Menu") || !Enabled() || !Game.IsMovementControlsEnabled() || source.GetSitState() != 0 || !Safe(source) || !MMEExtensionsAPI.IsMilkMaid(source) || source.GetParentCell() != explicitPatron.GetParentCell() || !DialoguePairInRange(source, explicitPatron) || MMEPatronEncounterCoordinator.Reserved(source)
            Trace("clicked offer cancelled | pair or conversation changed")
            Return 0
        EndIf
        Trace("clicked offer released | elapsed=" + (closedAt - enteredAt) + " | release wait=" + (Utility.GetCurrentRealTime() - closedAt))
    EndIf
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    String sourceBlock = MMEActorPreparation.SocialBlockReason(source)
    If source.GetCurrentScene() != None || source.IsInDialogueWithPlayer() || sourceBlock != ""
        Trace("source blocked | actor=" + source + " | scene=" + source.GetCurrentScene() + " | player dialogue=" + source.IsInDialogueWithPlayer() + " | reason=" + sourceBlock)
        Debug.Notification(MMELocalization.Text("This Milk Maid is busy right now."))
        Return 0
    EndIf
    If feed.BFIsBusy()
        Return Reject("breastfeeding already in progress", MMELocalization.Text("Another breastfeeding scene is already in progress."))
    EndIf
    If explicitPatron == None
        Debug.Notification(MMEAlertsSkyrimNet.RenderMessage(MMELocalization.Text("{actor} is taking a moment to see who looks thirstiest."), MMEMinorAnimations.GetActorName(source)))
    EndIf
    Actor chosen = explicitPatron
    If chosen == None
        chosen = FindNearestPatron(source)
    EndIf
    Bool invitedMaidAllowed = mode == 2 && playerOffer && explicitPatron != None
    If (playerReceive && (!Safe(chosen) || MMEActorPreparation.SocialBlockReason(chosen) != "")) || (!playerReceive && !CandidateForOffer(chosen, source, invitedMaidAllowed))
        If explicitPatron != None
            Trace("selected patron unavailable | actor=" + chosen + " | safe=" + Safe(chosen) + " | reason=" + MMEActorPreparation.SocialBlockReason(chosen) + " | scene=" + chosen.GetCurrentScene() + " | dialogue=" + chosen.IsInDialogueWithPlayer() + " | distance=" + source.GetDistance(chosen) + " | reserved=" + MMEPatronEncounterCoordinator.Reserved(chosen) + " | invited maid allowed=" + invitedMaidAllowed + " | blocked role=" + MilkRoleForOffer(chosen, milk, GetElsiePatronExclusions(), invitedMaidAllowed))
        EndIf
        Debug.Notification(MMELocalization.Text("No thirsty patrons nearby."))
        Return 0
    EndIf
    Serial += 1
    Current = Serial * 2
    If PrivateBackend != None
        Current += 1
    EndIf
    AutoEpisode = autoClientEpisode
    AutoEpoch = autoClientEpoch
    AutoFeedingObserved = False
    RequestedAt = enteredAt
    Epoch = MMEExtensionsNative.GetMovementSlapSession()
    Maid = source
    PlayerSource = playerOffer
    PlayerReceives = playerReceive
    DirectDialogue = mode == 2 && (playerOffer || playerReceive)
    AutomaticPatron = explicitPatron == None
    StandRetryUsed = False
    AlternateUsed = False
    RetryPatron = None
    CancelRequested = False
    Owner = "PatronEncounter." + Current
    Failure = ""
    ExpectedTurn = 0
    If PlayerSource || PlayerReceives
        If PlayerSource && DirectDialogue
            ExpectedTurn = 2
        EndIf
        If !Game.IsMovementControlsEnabled()
            Maid = None
            PlayerSource = False
            Return Reject("player movement changed before preparation", MMELocalization.Text("Stand up and regain movement before looking for a patron."))
        EndIf
        PlayerMovementHeld = True
        Game.DisablePlayerControls(True, False, False, False, False, False, False, False)
        Trace("player movement locked")
    EndIf
    ActiveTurn = -1
    FeedRequest = 0
    ArrivalAt = 0.0
    HoldsConfirmedAt = 0.0
    Trace("selection complete | chosen=" + chosen + " | seconds=" + (Utility.GetCurrentRealTime() - RequestedAt))
    If !PreparePair(chosen, clickEpoch >= 0)
        Return 0
    EndIf
    If PlayerSource && DirectDialogue
        Trace("clicked opening accepted | turn=0 | speaker=" + Maid)
        ; The selected INFO owns the opening listener idle until the dialogue menu closes.
    EndIf
    If clickEpoch >= 0 && PlayerSource && DirectDialogue
        ; Both reservations exist. Let the authored final line play while the patron stands.
        ; The readiness and package checks below still gate the feeding handoff.
        Scene closing = GetReplyScene()
        If closing == None || Maid.GetCurrentScene() != None || Patron.GetCurrentScene() != None
            Finish(False, "closing scene unavailable")
            Return 0
        EndIf
        Phase = "clicked_closing"
        Deadline = Utility.GetCurrentRealTime() + 65.0
        closing.Start()
        Trace("clicked closing requested | prep dispatched | at=" + Utility.GetCurrentRealTime())
    ElseIf MaidPreparation == 2147483647 && PatronPreparation == 2147483647
        Trace("both standing reservations ready")
        If DirectDialogue || (DialoguePairInRange(Maid, Patron) && (Patron.HasLOS(Maid) || (!PlayerSource && Maid.HasLOS(Patron))))
            BeginOffer()
        Else
            BeginApproach()
        EndIf
        If !Busy()
            Return 0
        EndIf
    EndIf
    ScheduleEncounterUpdate()
    Return Current
EndFunction
Scene Function GetTravelScene()
    If PlayerSource
        Return PlayerApproachScene
    EndIf
    Return ApproachScene
EndFunction
Scene Function GetReplyScene()
    If PlayerReceives
        Return PlayerReceiveScene
    EndIf
    If PlayerSource && DirectDialogue
        Return PlayerOfferScene
    EndIf
    Return OfferScene
EndFunction
Function ReleasePlayerMovement()
    If PlayerMovementHeld
        PlayerMovementHeld = False
        Game.EnablePlayerControls(True, False, False, False, False, False, False, False)
        Trace("player movement released | enabled=" + Game.IsMovementControlsEnabled())
        If !Game.IsMovementControlsEnabled()
            Alarm("player movement did not release")
        EndIf
    EndIf
EndFunction
Actor Function FindNearestPatron(Actor source, Actor excluded = None)
    Float lookupAt = Utility.GetCurrentRealTime()
    Actor[] nearby = MMEExtensionsNative.GetNearbyActors(2000.0)
    Float filterAt = Utility.GetCurrentRealTime()
    Actor playerActor = Game.GetPlayer()
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Form[] elsieRoles = GetElsiePatronExclusions()
    Actor chosen
    Float bestDistance = 1501.0
    Bool chosenReady = False
    Int i = 0
    While i < nearby.Length
        Actor target = nearby[i]
        If target != None && target != excluded && target != source && target != playerActor
            Float distance = source.GetDistance(target)
            Bool nearbyReady = distance <= 180.0 && target.GetSitState() == 0 && target.HasLOS(source)
            If ((nearbyReady && !chosenReady) || (nearbyReady == chosenReady && distance < bestDistance)) && CandidateInSearch(target, source, distance, milk, elsieRoles)
                bestDistance = distance
                chosen = target
                chosenReady = nearbyReady
            EndIf
        EndIf
        i += 1
    EndWhile
    Trace("nearest patron | chosen=" + chosen + " | distance=" + bestDistance + " | excluded=" + excluded + " | candidates=" + nearby.Length + " | lookupSeconds=" + (filterAt - lookupAt) + " | filterSeconds=" + (Utility.GetCurrentRealTime() - filterAt))
    Return chosen
EndFunction
Function RegisterPairVoices(Actor source, Actor receiver)
    VoiceType sourceVoice = source.GetLeveledActorBase().GetVoiceType()
    VoiceType patronVoice = receiver.GetLeveledActorBase().GetVoiceType()
    If sourceVoice != None && !DialogVoices.HasForm(sourceVoice)
        DialogVoices.AddForm(sourceVoice)
    EndIf
    If patronVoice != None && !DialogVoices.HasForm(patronVoice)
        DialogVoices.AddForm(patronVoice)
    EndIf
EndFunction
Bool Function PreparePair(Actor chosen, Bool clicked = False)
    Float prepareAt = Utility.GetCurrentRealTime()
    Patron = chosen
    LastHandoffWait = ""
    Phase = "preparing"
    If !clicked
        RegisterPairVoices(Maid, Patron)
    EndIf
    MaidAlias.ForceRefTo(Maid)
    PatronAlias.ForceRefTo(Patron)
    MMEFullnessState.Block(Maid, Owner, True)
    MMEFullnessState.Block(Patron, Owner, True)
    PreparationHeld = True
    ObserveMaidStand = Maid.GetSitState() != 0
    ObservePatronStand = Patron.GetSitState() != 0
    If clicked && !ObserveMaidStand && !ObservePatronStand
        ; Both passed social eligibility after goodbye. Begin still validates and acquires each reservation.
        MaidPreparation = MMEActorPreparation.Begin(Maid, Owner, False, True)
        Trace("clicked player reservation returned | at=" + Utility.GetCurrentRealTime())
        PatronPreparation = MMEActorPreparation.Begin(Patron, Owner, False, True)
        Trace("clicked patron reservation returned | at=" + Utility.GetCurrentRealTime())
        If MaidPreparation <= 0
            MaidPreparation = MMEActorPreparation.BeginSocial(Maid, Owner, True)
        EndIf
        If PatronPreparation <= 0
            PatronPreparation = MMEActorPreparation.BeginSocial(Patron, Owner, True)
        EndIf
    Else
        MaidPreparation = MMEActorPreparation.BeginSocial(Maid, Owner, True)
        PatronPreparation = MMEActorPreparation.BeginSocial(Patron, Owner, True)
    EndIf
    If MaidPreparation <= 0 || PatronPreparation <= 0
        Finish(False, "ordinary activity preparation declined")
        Return False
    EndIf
    Deadline = Utility.GetCurrentRealTime() + 10.0
    Trace("accepted | preparing ordinary activities | maidSit=" + Maid.GetSitState() + " | patronSit=" + Patron.GetSitState() + " | dispatchSeconds=" + (Utility.GetCurrentRealTime() - prepareAt))
    Return True
EndFunction
Bool Function QueueApproachRetry(Bool tryStand, String reason)
    Actor replacement = Patron
    If AutomaticPatron && !AlternateUsed
        AlternateUsed = True
        replacement = FindNearestPatron(Maid, Patron)
    ElseIf tryStand && !AutomaticPatron && !StandRetryUsed
        StandRetryUsed = True
    Else
        Return False
    EndIf
    If replacement == None || (PlayerSource && AutomaticPatron && (Maid.GetDistance(replacement) > 300.0 || replacement.GetSitState() != 0))
        Return False
    EndIf
    Trace("approach retry | reason=" + reason + " | distance=" + Maid.GetDistance(Patron) + " | maidSit=" + Maid.GetSitState() + " | patronSit=" + Patron.GetSitState() + " | next=" + replacement)
    RetryPatron = replacement
    Phase = "retrying"
    Deadline = Utility.GetCurrentRealTime() + 10.0
    ApproachGate.SetValue(0.0)
    Scene travel = GetTravelScene()
    If travel.IsPlaying()
        travel.Stop()
    EndIf
    ReleasePose()
    ReleasePreparation()
    MMEFullnessState.Block(Patron, Owner, False)
    PatronAlias.Clear()
    Return True
EndFunction
Package Function PlayerTravelPackage()
    If PlayerTravel != None
        Return PlayerTravel
    EndIf
    Return Game.GetFormFromFile(0x811, "MME Extensions - Patron Encounters.esp") as Package
EndFunction

Bool Function DialoguePairInRange(Actor source, Actor receiver)
    Return source != None && receiver != None && source.GetParentCell() == receiver.GetParentCell() && source.GetDistance(receiver) <= 180.0
EndFunction

Actor TravelRunner
Package ObservedPackage
Float TravelAt
Float LastSample
Float LastMotion
Float PreviousX
Float PreviousY
Float PreviousZ
Float Closest
Float LongestStill
Float LargestGap
Float ArrivalAt
Float HoldsConfirmedAt
Bool ObserveMaidStand
Bool ObservePatronStand
Bool Moved
Bool EnteredRange

Function ObserveStanding()
    If ObserveMaidStand && Maid.GetSitState() == 0
        ObserveMaidStand = False
        Trace("maid first observed standing | seconds=" + (Utility.GetCurrentRealTime() - RequestedAt))
    EndIf
    If ObservePatronStand && Patron.GetSitState() == 0
        ObservePatronStand = False
        Trace("patron first observed standing | seconds=" + (Utility.GetCurrentRealTime() - RequestedAt))
    EndIf
EndFunction

Function StartTravelTiming(Actor runner, Package expected)
    TravelRunner = None
    If JsonUtil.GetIntValue(Settings, "enablePapyrusTrace", 0) != 1
        Return
    EndIf
    TravelRunner = runner
    TravelAt = Utility.GetCurrentRealTime()
    LastSample = TravelAt
    LastMotion = TravelAt
    PreviousX = runner.GetPositionX()
    PreviousY = runner.GetPositionY()
    PreviousZ = runner.GetPositionZ()
    Closest = Maid.GetDistance(Patron)
    LargestGap = 0.0
    LongestStill = 0.0
    Moved = False
    EnteredRange = False
    ObservedPackage = runner.GetCurrentPackage()
    Trace("run assigned | runner=" + runner + " | expected=" + expected + " | active=" + ObservedPackage + " | distance=" + Closest)
EndFunction

Function SampleTravel()
    If TravelRunner == None
        Return
    EndIf
    Float now = Utility.GetCurrentRealTime()
    Float gap = now - LastSample
    If gap > LargestGap
        LargestGap = gap
    EndIf
    LastSample = now
    Package active = TravelRunner.GetCurrentPackage()
    If active != ObservedPackage
        ObservedPackage = active
        Trace("travel package changed | active=" + active + " | seconds=" + (now - TravelAt))
    EndIf
    Float x = TravelRunner.GetPositionX()
    Float y = TravelRunner.GetPositionY()
    Float z = TravelRunner.GetPositionZ()
    Float dx = x - PreviousX
    Float dy = y - PreviousY
    Float dz = z - PreviousZ
    Float displacement = dx*dx + dy*dy + dz*dz
    If displacement >= 64.0
        If !Moved
            Moved = True
            Trace("first observed motion | displacement=" + Math.Sqrt(displacement) + " | seconds=" + (now - TravelAt))
        EndIf
        LastMotion = now
        PreviousX = x
        PreviousY = y
        PreviousZ = z
    ElseIf now - LastMotion > LongestStill
        LongestStill = now - LastMotion
    EndIf
    Float distance = Maid.GetDistance(Patron)
    If distance < Closest
        Closest = distance
    EndIf
    If !EnteredRange && distance <= 180.0
        EnteredRange = True
        Trace("first within range | distance=" + distance + " | maid sees patron=" + Maid.HasLOS(Patron) + " | patron sees maid=" + Patron.HasLOS(Maid) + " | seconds=" + (now - TravelAt))
    EndIf
EndFunction

Function EndTravelTiming(String outcome)
    If TravelRunner != None
        Trace("travel summary | outcome=" + outcome + " | elapsed=" + (Utility.GetCurrentRealTime() - TravelAt) + " | closest sampled=" + Closest + " | movement observed=" + Moved + " | longest still observed=" + LongestStill + " | largest update gap=" + LargestGap)
        TravelRunner = None
        ObservedPackage = None
    EndIf
EndFunction

Function BeginApproach()
    If DirectDialogue
        If DialoguePairInRange(Maid, Patron)
            BeginOffer()
        Else
            Finish(False, "dialogue pair moved out of range")
        EndIf
        Return
    EndIf
    If PlayerSource
        If Maid.GetDistance(Patron) <= 180.0 && Patron.HasLOS(Maid)
            BeginOffer()
            Return
        EndIf
        Phase = "approaching"
        ApproachGate.SetValue(1.0)
        If !MMEActorPreparation.BeginPatronTravel(Patron, Owner, PlayerTravelPackage())
            Finish(False, "patron preparation handoff failed")
            Return
        EndIf
        Deadline = Utility.GetCurrentRealTime() + 10.0
        StartTravelTiming(Patron, PlayerTravelPackage())
        Trace("player approach | owned run assigned")
        Return
    EndIf
    ; Only the maid needs the travel package. Keep the patron standing until the offer.
    PoseHeld = True
    PatronHeld = True
    StorageUtil.SetStringValue(Patron, "MMEExtensions.MinorAnimation.MovementOwner", Owner)
    Patron.SetDontMove(True)
    Patron.EvaluatePackage()
    Float distance = Maid.GetDistance(Patron)
    If distance <= 180.0 && (Maid.HasLOS(Patron) || Patron.HasLOS(Maid)) && Maid.GetCurrentScene() == None && Patron.GetCurrentScene() == None && !Maid.IsInDialogueWithPlayer() && !Patron.IsInDialogueWithPlayer()
        Trace("close-range offer | travel=False | distance=" + distance + " | elapsed=" + (Utility.GetCurrentRealTime() - RequestedAt))
        BeginOffer()
        Return
    EndIf
    Phase = "approaching"
    ApproachGate.SetValue(1.0)
    Package route = NPCTravel
    If route == None
        route = Game.GetFormFromFile(0x802, "MME Extensions - Patron Encounters.esp") as Package
    EndIf
    If !MMEActorPreparation.BeginPatronTravel(Maid, Owner, route)
        Alarm("NPC run package could not be reserved")
        Finish(False, "preparation approach handoff failed")
        Return
    EndIf
    Deadline = Utility.GetCurrentRealTime() + 10.0
    StartTravelTiming(Maid, route)
    Trace("preparation ready | both standing | travel=True | distance=" + distance + " | elapsed=" + (Utility.GetCurrentRealTime() - RequestedAt))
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
Bool Function EnsurePresentationHold(Actor target, Int preparation)
    ; BeginSocial already installed the hold for a standing pair that skipped travel.
    If Phase == "preparing" && preparation == 2147483647 && MMEActorPreparation.GetReadiness(target, Owner, preparation) == 1
        Return True
    EndIf
    Return MMEActorPreparation.HoldForSocialPresentation(target, Owner)
EndFunction

Function TraceHandoffWait(String detail)
    If detail != LastHandoffWait
        LastHandoffWait = detail
        Trace("handoff timing | " + detail + " | seconds=" + (Utility.GetCurrentRealTime() - RequestedAt))
    EndIf
EndFunction

Function BeginOffer()
    EndTravelTiming("normal arrival: in range and sight confirmed")
    ArrivalAt = Utility.GetCurrentRealTime()
    If Maid.GetSitState() != 0 || Patron.GetSitState() != 0
        If !QueueApproachRetry(True, "actor returned to furniture")
            Finish(False, "actor returned to furniture before offer")
        EndIf
        Return
    EndIf
    If !MMEAnimationSafety.Owns(Maid, Owner) || !MMEAnimationSafety.Owns(Patron, Owner)
        Finish(False, "reservation changed during approach")
        Return
    EndIf
    If !EnsurePresentationHold(Maid, MaidPreparation) || !EnsurePresentationHold(Patron, PatronPreparation)
        Alarm("presentation package could not be reserved")
        Finish(False, "presentation ownership failed")
        Return
    EndIf
    ApproachGate.SetValue(0.0)
    Scene travel = GetTravelScene()
    If travel.IsPlaying()
        travel.Stop()
    EndIf
    If PlayerSource
        PatronHeld = True
        StorageUtil.SetStringValue(Patron, "MMEExtensions.MinorAnimation.MovementOwner", Owner)
        Patron.SetDontMove(True)
    Else
        PoseHeld = True
        StorageUtil.SetStringValue(Maid, "MMEExtensions.MinorAnimation.MovementOwner", Owner)
        Maid.SetDontMove(True)
    EndIf
    Phase = "ready_offer"
    Deadline = Utility.GetCurrentRealTime() + 10.0
    If PlayerSource || (Maid.GetCurrentScene() == None && Patron.GetCurrentScene() == None)
        Phase = "settling_offer"
        Deadline = Utility.GetCurrentRealTime() + 5.0
    EndIf
    If PlayerSource && DirectDialogue && Maid.GetCurrentScene() == None && Patron.GetCurrentScene() == None && Patron.GetCurrentPackage() == MMEActorPreparation.HoldPackage() && Maid.GetSitState() == 0 && Patron.GetSitState() == 0
        HoldsConfirmedAt = Utility.GetCurrentRealTime()
        Phase = "offering"
        Deadline = HoldsConfirmedAt + 65.0
        Scene clickedReply = GetReplyScene()
        clickedReply.Start()
        Trace("clicked reply started immediately | standing hold confirmed")
        Return
    EndIf
    Trace("pair ready | waiting for scene ownership release")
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
    If Phase == "clicked_closing" && turn == 2
        Trace("clicked closing line began | at=" + Utility.GetCurrentRealTime())
    ElseIf turn == 0 || (PlayerSource && DirectDialogue && turn == 2)
        Trace("first line | request to dialogue seconds=" + (Utility.GetCurrentRealTime() - RequestedAt) + " | arrival to line=" + (Utility.GetCurrentRealTime() - ArrivalAt) + " | confirmed holds to line=" + (Utility.GetCurrentRealTime() - HoldsConfirmedAt))
    EndIf
    If turn == 1
        Trace("reply cue | speaker idle=IdleLaugh")
    EndIf
    If PoseHeld || PlayerSource
        If turn == 1
            ; Clear the opening pose during the reply, before the invitation is sent.
            If !StopOfferPose()
                Alarm("opening pose reset blocked")
                Finish(False, "pose cleanup could not be completed")
            EndIf
        ElseIf turn == 0 || turn == 2
            PlayOfferPose(turn)
            If PlayerSource && turn == 2
                ; Player scene lines can fire their INFO without painting the HUD subtitle.
                String line = MMELocalization.Text("Then drink deep, darling! These girls have plenty to share!")
                ClosingSubtitle = speaker.GetDisplayName() + ": " + line
                UI.InvokeString("HUD Menu", "_root.HUDMovieBaseInstance.ShowSubtitle", ClosingSubtitle)
                MMEAlertsSkyrimNet.VoicePatronClosingLine(line)
                Trace("player closing dialogue | HUD subtitle matches=" + (UI.GetString("HUD Menu", "_root.HUDMovieBaseInstance.SubtitleText.text") == ClosingSubtitle))
            EndIf
        EndIf
    EndIf
EndFunction
Function PlayOfferPose(Int turn)
    String eventName = "ELVHandsBehindPose"
    String clip = "HandsBehindPose.hkx"
    If turn == 2
        eventName = "ELVAintIHot"
        clip = "AintIHot.hkx"
    EndIf
    PoseTurn = turn
    PoseRequestedAt = Utility.GetCurrentRealTime()
    PoseStartConfirmed = False
    If MiscUtil.FileExists("Data/meshes/actors/character/animations/CP_Elsie/" + clip) && MiscUtil.FileExists("Data/meshes/actors/character/behaviors/FNIS_CP_Elsie_Behavior.hkx")
        PoseEvent = eventName
        Bool subscribed = RegisterForAnimationEvent(Maid, PoseEvent)
        Trace("pose requested | event=" + PoseEvent + " | turn=" + turn + " | subscribed=" + subscribed)
        Debug.SendAnimationEvent(Maid, PoseEvent)
        Return
    EndIf
    PoseEvent = "IdleHandsBehindBack"
    Idle fallbackPose = Game.GetFormFromFile(0x0B240A, "Skyrim.esm") as Idle
    If PlayerSource
        PoseEvent = "IdleWave"
        fallbackPose = Game.GetFormFromFile(0x03EA32, "Skyrim.esm") as Idle
    EndIf
    Trace("pose requested | event=" + PoseEvent + " | turn=" + turn + " | Elsie assets unavailable")
    If fallbackPose == None || !Maid.PlayIdle(fallbackPose)
        Trace("pose request rejected | event=" + PoseEvent + " | turn=" + turn)
    EndIf
EndFunction
Function CloseClickObservers()
    If ClickListener
        UnregisterForAnimationEvent(ClickListener, "IdleLaugh")
        UnregisterForAnimationEvent(ClickPlayer, "ELVHandsBehindPose")
        Trace("click observers closed | opening event seen=" + ClickPoseSeen + " | laugh event seen=" + ClickLaughSeen)
        ClickListener = None
        ClickPlayer = None
    EndIf
EndFunction

Event OnAnimationEvent(ObjectReference source, String eventName)
    If source == ClickPlayer && eventName == "ELVHandsBehindPose"
        ClickPoseSeen = True
        Trace("clicked opening animation event observed | seconds from INFO=" + (Utility.GetCurrentRealTime() - ClickOrigin))
    ElseIf source == ClickListener && eventName == "IdleLaugh"
        ClickLaughSeen = True
        Trace("clicked reply animation event observed | seconds from INFO=" + (Utility.GetCurrentRealTime() - ClickOrigin))
    EndIf
    If source == Maid && eventName == PoseEvent && PoseEvent != ""
        PoseStartConfirmed = True
        Trace("pose start confirmed | event=" + PoseEvent + " | turn=" + PoseTurn + " | elapsed=" + (Utility.GetCurrentRealTime() - PoseRequestedAt))
    ElseIf source == Patron && PatronGestureActive && eventName == "IdleLaugh"
        PatronGestureConfirmed = True
        Trace("pose start confirmed | event=IdleLaugh | actor=" + Patron + " | turn=1 | elapsed=" + (Utility.GetCurrentRealTime() - PatronGestureAt))
    EndIf
EndEvent
Function ObservePatronGesture()
    PatronGestureActive = True
    PatronGestureConfirmed = False
    PatronGestureAt = Utility.GetCurrentRealTime()
    Bool subscribed = RegisterForAnimationEvent(Patron, "IdleLaugh")
    Trace("reply pose observer | event=IdleLaugh | actor=" + Patron + " | subscribed=" + subscribed)
EndFunction
Bool Function StopPatronGesture()
    If !PatronGestureActive
        Return True
    EndIf
    PatronGestureActive = False
    UnregisterForAnimationEvent(Patron, "IdleLaugh")
    Float elapsed = Utility.GetCurrentRealTime() - PatronGestureAt
    If !PatronGestureConfirmed
        Trace("pose start unconfirmed | event=IdleLaugh | actor=" + Patron + " | turn=1 | elapsed=" + elapsed)
    EndIf
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    String blocked = MMEAnimationSafety.GetResetBlockReason(Patron, milk, Owner)
    If blocked == ""
        Debug.SendAnimationEvent(Patron, "IdleForceDefaultState")
        Trace("pose end unconfirmed | reset sent | event=IdleLaugh | actor=" + Patron + " | turn=1 | elapsed=" + elapsed)
        Return True
    EndIf
    Trace("pose reset blocked | event=IdleLaugh | actor=" + Patron + " | turn=1 | reason=" + blocked)
    Return False
EndFunction
Bool Function StopOfferPose()
    If PoseEvent == ""
        Return True
    EndIf
    Float elapsed = Utility.GetCurrentRealTime() - PoseRequestedAt
    If !PoseStartConfirmed
        Trace("pose start unconfirmed | event=" + PoseEvent + " | turn=" + PoseTurn + " | elapsed=" + elapsed)
    EndIf
    UnregisterForAnimationEvent(Maid, PoseEvent)
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    String blocked = MMEAnimationSafety.GetResetBlockReason(Maid, milk, Owner)
    If blocked == ""
        Debug.SendAnimationEvent(Maid, "IdleForceDefaultState")
        Trace("pose end unconfirmed | reset sent | event=" + PoseEvent + " | turn=" + PoseTurn + " | elapsed=" + elapsed)
    Else
        Trace("pose reset blocked | event=" + PoseEvent + " | turn=" + PoseTurn + " | reason=" + blocked)
    EndIf
    PoseEvent = ""
    PoseTurn = -1
    Return blocked == ""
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
    If turn == 2
        ClearClosingSubtitle()
    EndIf
    ExpectedTurn += 1
    ActiveTurn = -1
    Trace("line complete | turn=" + turn)
EndFunction
Function ClearClosingSubtitle()
    If ClosingSubtitle != ""
        If UI.GetString("HUD Menu", "_root.HUDMovieBaseInstance.SubtitleText.text") == ClosingSubtitle
            UI.Invoke("HUD Menu", "_root.HUDMovieBaseInstance.HideSubtitle")
        EndIf
        ClosingSubtitle = ""
    EndIf
EndFunction

Function ReleasePose()
    ClearClosingSubtitle()
    StopPatronGesture()
    StopOfferPose()
    If PatronHeld
        MMEMinorAnimations.ReleaseMovement(Patron, Owner)
        MMEAnimationSafety.Release(Patron, Owner)
        PatronHeld = False
    EndIf
    If PoseHeld
        MMEMinorAnimations.ReleaseMovement(Maid, Owner)
        MMEAnimationSafety.Release(Maid, Owner)
        PoseHeld = False
    EndIf
EndFunction
Event OnUpdate()
    If !Busy()
        Return
    EndIf
    If CancelRequested
        Finish(False, "cancelled by caller")
        Return
    EndIf
    If !Enabled()
        Finish(False, "patron offers disabled")
        Return
    EndIf
    If Epoch != MMEExtensionsNative.GetMovementSlapSession()
        Finish(False, "save loaded")
        Return
    EndIf
    If !Safe(Maid)
        Finish(False, "maid became unavailable")
        Return
    EndIf
    If !Safe(Patron)
        Finish(False, "patron became unavailable")
        Return
    EndIf
    If Maid.IsHostileToActor(Patron) || Patron.IsHostileToActor(Maid)
        Finish(False, "actors became hostile")
        Return
    EndIf
    MMEDebug feed = FeedingService()
    If AutoEpisode > 0 && !AutoFeedingObserved
        Bool alreadyStarted = False
        If FeedRequest > 0 && feed != None
            String currentFeed = feed.GetBreastfeedingRequestState(FeedRequest)
            alreadyStarted = currentFeed == "started" || currentFeed == "completed"
        EndIf
        If !alreadyStarted
            If !MMESelfMilking.IsAutoEnabled()
                Finish(False, "automatic relief disabled")
                Return
            EndIf
            If FeedRequest <= 0
                String unavailable = MMESelfMilking.GetInvalidReason(Maid, False, True, True)
                If unavailable != ""
                    Finish(False, "automatic source changed: " + unavailable)
                    Return
                EndIf
            EndIf
        EndIf
    EndIf
    Scene travel = GetTravelScene()
    Scene reply = GetReplyScene()
    If Phase == "retrying"
        If !travel.IsPlaying() && Maid.GetCurrentScene() != travel && Patron.GetCurrentScene() != travel
            Actor nextPatron = RetryPatron
            RetryPatron = None
            If !Candidate(nextPatron, Maid) || Maid.GetCurrentScene() != None || Maid.IsInDialogueWithPlayer()
                Finish(False, "actors became unavailable during retry")
                Return
            EndIf
            If !PreparePair(nextPatron)
                Return
            EndIf
        EndIf
    ElseIf Phase == "preparing"
        ObserveStanding()
        String maidBlock = MMEActorPreparation.SocialBlockReason(Maid, Owner)
        String patronBlock = MMEActorPreparation.SocialBlockReason(Patron, Owner)
        Int maidReady = MMEActorPreparation.GetReadiness(Maid, Owner, MaidPreparation)
        Int patronReady = MMEActorPreparation.GetReadiness(Patron, Owner, PatronPreparation)
        TraceHandoffWait("preparation | maid readiness=" + maidReady + " | patron readiness=" + patronReady + " | maid block=" + maidBlock + " | patron block=" + patronBlock)
        If maidBlock != "" || patronBlock != "" || maidReady < 0 || patronReady < 0
            Trace("preparation interrupted | maid=" + maidBlock + " | patron=" + patronBlock)
            Finish(False, "preparation interrupted")
            Return
        ElseIf maidReady == 1 && patronReady == 1
            Trace("timing | pair preparation ready | seconds=" + (Utility.GetCurrentRealTime() - (Deadline - 10.0)))
            BeginApproach()
        EndIf
    ElseIf Phase == "approaching"
        SampleTravel()
        If Maid.GetSitState() != 0 || Patron.GetSitState() != 0
            Finish(False, "actor returned to furniture before offer")
            Return
        ElseIf Maid.GetDistance(Patron) <= 180.0 && (Maid.HasLOS(Patron) || Patron.HasLOS(Maid))
            BeginOffer()
        ElseIf Utility.GetCurrentRealTime() >= Deadline
            Actor runner = Maid
            Actor waiting = Patron
            If PlayerSource
                runner = Patron
                waiting = Maid
            EndIf
            If runner == Game.GetPlayer() || runner.GetParentCell() != waiting.GetParentCell() || !Safe(runner) || !Safe(waiting) || !MMEAnimationSafety.Owns(runner, Owner) || !MMEAnimationSafety.Owns(waiting, Owner)
                Finish(False, "approach destination unavailable")
                Return
            EndIf
            Float facing = waiting.GetAngleZ()
            EndTravelTiming("teleport fallback")
            runner.MoveTo(waiting, 70.0 * Math.Sin(facing), 70.0 * Math.Cos(facing), 0.0, False)
            Trace("approach fallback | runner=" + runner + " | distance=" + runner.GetDistance(waiting))
            If !DialoguePairInRange(runner, waiting)
                Finish(False, "approach fallback failed")
                Return
            EndIf
            BeginOffer()
        EndIf
    ElseIf Phase == "ready_offer"
        If Maid.GetCurrentScene() == None && Patron.GetCurrentScene() == None
            Phase = "settling_offer"
            Deadline = Utility.GetCurrentRealTime() + 5.0
        ElseIf (Maid.GetCurrentScene() != None && Maid.GetCurrentScene() != travel) || (Patron.GetCurrentScene() != None && Patron.GetCurrentScene() != travel)
            Finish(False, "another scene took over the actors")
            Return
        EndIf
    ElseIf Phase == "settling_offer" || Phase == "opening_offer"
        If Maid.GetCurrentScene() != None || Patron.GetCurrentScene() != None || !MMEAnimationSafety.Owns(Maid, Owner) || !MMEAnimationSafety.Owns(Patron, Owner)
            Alarm("actor ownership changed before presentation")
            Finish(False, "presentation ownership failed")
            Return
        EndIf
        Package hold = MMEActorPreparation.HoldPackage()
        Bool maidStanding = Maid.GetSitState() == 0
        Bool patronStanding = Patron.GetSitState() == 0
        Bool maidHeld = PlayerSource || Maid.GetCurrentPackage() == hold
        Bool patronHeldNow = PlayerReceives || Patron.GetCurrentPackage() == hold
        TraceHandoffWait("standing hold | maid standing=" + maidStanding + " | maid hold ready=" + maidHeld + " | patron standing=" + patronStanding + " | patron hold ready=" + patronHeldNow)
        If maidStanding && patronStanding && maidHeld && patronHeldNow
            If Phase == "settling_offer"
                HoldsConfirmedAt = Utility.GetCurrentRealTime()
                Trace("timing | standing hold confirmed | seconds=" + (Utility.GetCurrentRealTime() - (Deadline - 5.0)))
            EndIf
            Phase = "offering"
            Deadline = Utility.GetCurrentRealTime() + 65.0
            If !PlayerReceives && !(PlayerSource && DirectDialogue)
                ObservePatronGesture()
            EndIf
            reply.Start()
            Trace("offer scene requested | standing package active | package=" + hold)
        ElseIf Utility.GetCurrentRealTime() > Deadline
            Alarm("standing presentation package did not take control")
            Finish(False, "presentation ownership failed")
            Return
        EndIf
    ElseIf Phase == "clicked_closing"
        Scene maidScene = Maid.GetCurrentScene()
        Scene patronScene = Patron.GetCurrentScene()
        If (maidScene != None && maidScene != reply) || (patronScene != None && patronScene != reply) || !DialoguePairInRange(Maid, Patron) || !MMEAnimationSafety.Owns(Maid, Owner) || !MMEAnimationSafety.Owns(Patron, Owner)
            Finish(False, "clicked pair changed during closing")
            Return
        EndIf
        If ExpectedTurn == 3 && ActiveTurn == -1 && !reply.IsPlaying() && maidScene == None && patronScene == None
            Int sourceReady = MMEActorPreparation.GetReadiness(Maid, Owner, MaidPreparation)
            Int receiverReady = MMEActorPreparation.GetReadiness(Patron, Owner, PatronPreparation)
            TraceHandoffWait("closing complete | readiness=" + sourceReady + "/" + receiverReady)
            If sourceReady < 0 || receiverReady < 0 || MMEActorPreparation.SocialBlockReason(Maid, Owner) != "" || MMEActorPreparation.SocialBlockReason(Patron, Owner) != ""
                Finish(False, "clicked pair unavailable after closing")
                Return
            EndIf
            If sourceReady == 1 && receiverReady == 1 && Patron.GetCurrentPackage() == MMEActorPreparation.HoldPackage()
                Phase = "offering"
                Trace("clicked closing and preparation complete | at=" + Utility.GetCurrentRealTime())
            EndIf
        EndIf
    ElseIf Phase == "offering" && reply.IsPlaying()
        If !MMEAnimationSafety.Owns(Maid, Owner) || !MMEAnimationSafety.Owns(Patron, Owner) || Maid.GetSitState() != 0 || Patron.GetSitState() != 0
            Alarm("actor ownership changed during presentation")
            Finish(False, "presentation ownership failed")
            Return
        EndIf
    ElseIf Phase == "offering"
        If ((PlayerReceives && ExpectedTurn == 1) || (!PlayerReceives && ExpectedTurn == 3)) && ActiveTurn == -1
            TraceHandoffWait("pose cleanup started")
            Bool maidReset = StopOfferPose()
            Bool patronReset = StopPatronGesture()
            TraceHandoffWait("pose cleanup returned | maid reset=" + maidReset + " | patron reset=" + patronReset)
            If !maidReset || !patronReset
                Alarm("pose reset blocked before breastfeeding handoff")
                Finish(False, "pose cleanup could not be completed")
                Return
            EndIf
            ReleasePose()
            ReleasePreparation()
            ReleasePlayerMovement()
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
                If AutoEpisode > 0 && !AutoFeedingObserved
                    AutoFeedingObserved = True
                    PublishAutomatic(Maid, AutoEpisode, AutoEpoch, Current, "started", True, "backend confirmed")
                EndIf
            EndIf
        ElseIf feedState == "completed"
            If AutoEpisode > 0 && !AutoFeedingObserved
                AutoFeedingObserved = True
                PublishAutomatic(Maid, AutoEpisode, AutoEpoch, Current, "started", True, "completion proves feeding")
            EndIf
            If PlayerSource || PlayerReceives
                Finish(True, "player encounter completed")
                Return
            EndIf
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
    ScheduleEncounterUpdate()
EndEvent
Function ScheduleEncounterUpdate()
    If Phase == "clicked_closing" || Phase == "preparing" || Phase == "settling_offer" || Phase == "ready_offer"
        RegisterForSingleUpdate(0.25)
    Else
        RegisterForSingleUpdate(1.0)
    EndIf
EndFunction

Function Finish(Bool success, String reason)
    If Cleaning
        Return
    EndIf
    Cleaning = True
    Actor automaticSource = Maid
    Int clientEpisode = AutoEpisode
    Int clientEpoch = AutoEpoch
    Int automaticToken = Current
    Bool feedingObserved = AutoFeedingObserved
    EndTravelTiming(reason)
    CancelRequested = False
    String oldPhase = Phase
    Phase = "cancelled"
    If success
        Phase = "completed"
    Else
        Failure = reason
        If reason != "save loaded" && reason != "cancelled by caller"
            If reason == "patron offers disabled"
                Debug.Notification(MMELocalization.Text("Patron offers are disabled."))
            ElseIf reason == "actors became hostile"
                Debug.Notification(MMELocalization.Text("The patron offer ended because the actors became hostile."))
            ElseIf reason == "maid became unavailable"
                Debug.Notification(MMELocalization.Text("This Milk Maid is unavailable right now."))
            ElseIf oldPhase == "preparing" || oldPhase == "retrying" || oldPhase == "approaching"
                Debug.Notification(MMELocalization.Text("The Milk Maid couldn't reach an available patron."))
            Else
                Debug.Notification(MMELocalization.Text("The patron offer was interrupted."))
            EndIf
        EndIf
    EndIf
    UnregisterForUpdate()
    If ApproachGate != None
        ApproachGate.SetValue(0.0)
    EndIf
    Scene travel = GetTravelScene()
    Scene reply = GetReplyScene()
    If travel != None && travel.IsPlaying()
        travel.Stop()
    EndIf
    If reply != None && reply.IsPlaying()
        reply.Stop()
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
    ReleasePlayerMovement()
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
    PlayerSource = False
    PlayerReceives = False
    DirectDialogue = False
    Patron = None
    RetryPatron = None
    Owner = ""
    AutoEpisode = 0
    AutoEpoch = 0
    AutoFeedingObserved = False
    Cleaning = False
    String outcome = "cancelled"
    If success
        outcome = "completed"
    EndIf
    ; Notify only AFTER our holds/scenes/aliases have been released.
    PublishAutomatic(automaticSource, clientEpisode, clientEpoch, automaticToken, outcome, feedingObserved, reason)
EndFunction
Function Recover()
    ; Remove the legacy listener on existing saves before recovering the new queue.
    UnregisterForMenu("Dialogue Menu")
    Quest ownerQuest = Self
    MMEPatronDialogue dialogue = ownerQuest as MMEPatronDialogue
    If dialogue != None
        dialogue.ClearQueue()
    EndIf
    RequestBusy = False
    DispatchBusy = False
    Cleaning = False
    If Busy()
        Finish(False, "save loaded")
    EndIf
    If PrivateBackend != None
        PrivateBackend.RecoverGroupAfterLoad()
    Else
        MMEActorPreparation.RecoverPatronHolds()
    EndIf
    ReleasePlayerMovement()
    CancelRequested = False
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
    CancelRequested = True
    Trace("cancellation queued | request=" + token)
    Return True
EndFunction
