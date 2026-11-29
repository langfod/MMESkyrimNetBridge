Scriptname MMEDungeonSurprise extends ObjectReference

ObjectReference VolunteerDestination
Actor VolunteerRunner
Actor WardrobeMaid
Int VolunteerItems
Bool VolunteerSprinted
Bool VolunteerSprintRequested
Actor VolunteerOpener
Int VolunteerTicket
Bool VolunteerTimedOut
Int VolunteerEpoch
Bool VolunteerFeeding
Actor Subject
ObjectReference Anchor
ObjectReference ExitAnchor
MilkQUEST MilkController
Int Kind
Int Phase = 0
Int ExhaustionRequest
Int Epoch
Int EscapeKey = -1
Int Presses
Int MilkState
Float Removed
Float HoldStarted
Float LastTick
Float Deadline
Bool OwnMovement = False
Bool Outcome = False
Bool ReleaseConfirmed = False
Bool Alarmed = False
Bool Closing = False
Int ClosingEpoch = -1
String Owner = "DungeonTrap"
Int MilkSoundInstance = -1
Int MoanSoundInstance = -1
Bool AlignmentMidpoint = False
Bool StoryPending = False
Bool StoryOpened = False
Bool BeginStoryShown = False
Bool EndStoryShown = False
Bool ReleaseTextPublished = False
Float StoryStarted = 0.0
Float CreatureReloadUntil = 0.0

Bool Function IsLootChest()
    Return GetBaseObject() == Game.GetFormFromFile(0x803, "MME Dungeon Surprises.esp")
EndFunction

Event OnInit()
    If IsLootChest()
        BlockActivation(True)
    EndIf
EndEvent

Event OnHit(ObjectReference aggressor, Form source, Projectile akProjectile, Bool powerAttack, Bool sneakAttack, Bool bashAttack, Bool blocked)
    If Phase == 0 && aggressor == Game.GetPlayer() && akProjectile == Game.GetFormFromFile(0xB17, "MMEAlert.esp")
        MMEMimicAlerts.Contact(Self)
    EndIf
EndEvent

String Function ApproachBlocked(Actor maid, Int session)
    If session != MMEExtensionsNative.GetMovementSlapSession()
        Return "session changed"
    ElseIf !MMEMimicAlerts.Live(Self, Game.GetPlayer()) || IsLocked() || Phase != 0 || StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active")
        Return "chest unavailable"
    ElseIf JsonUtil.GetIntValue("/MMEAlerts/Settings", "mimicVolunteer", 1) != 1
        Return "investigation disabled"
    ElseIf maid.IsInCombat() || Game.GetPlayer().IsInCombat()
        Return "combat"
    ElseIf WardrobeMaid == maid
        If !MMEAnimationSafety.Owns(maid, Owner) || !MMEChestTrapTargets.IsEligible(maid, Game.GetPlayer(), 4, MMEMimicAlerts.VolunteerRadius()) || maid.GetDistance(Self) > MMEMimicAlerts.VolunteerRadius() || maid.GetCurrentScene() || maid.IsInDialogueWithPlayer() || maid.GetSleepState() || MMEPatronEncounterCoordinator.Reserved(maid)
            Return "volunteer unavailable"
        EndIf
        Return MMEAnimationSafety.GetPreparationSafetyReason(maid, Quest.GetQuest("MME_MilkQUEST") as MilkQuest, True, True, False, Owner)
    ElseIf !MMEMimicAlerts.Available(maid, Self)
        Return "volunteer busy or out of range"
    EndIf
    Return ""
EndFunction

Event OnVolunteerDeadline(String eventName, String arg, Float ticket, Form sender)
    If sender == Self
        Utility.Wait(7.0)
        If VolunteerTicket == ticket as Int
            VolunteerTimedOut = True
        EndIf
    EndIf
EndEvent

ObjectReference Function LandingMarker()
    If SKSE.GetPluginVersion("powerofthree's Papyrus Extender") < 0
        Return None
    EndIf
    ObjectReference spot = PlaceAtMe(Game.GetFormFromFile(0x34, "Skyrim.esm"), 1, False, False)
    If spot
        Float facing = GetAngleZ()
        Int side = 0
        While side < 4
            spot.MoveTo(Self, -80.0 * Math.Sin(facing), -80.0 * Math.Cos(facing), 100.0)
            Float above = spot.GetPositionZ()
            PO3_SKSEFunctions.MoveToNearestNavmeshLocation(spot)
            ; Reject a failed projection, another floor, or a point inside the chest.
            If spot.GetPositionZ() < above - 10.0 && Math.Abs(spot.GetPositionZ() - GetPositionZ()) <= 48.0 && spot.GetDistance(Self) >= 48.0 && spot.GetDistance(Self) <= 145.0
                Return spot
            EndIf
            side += 1
            facing += 90.0
        EndWhile
        spot.Delete()
    EndIf
    Return None
EndFunction

Function StopVolunteerSprint(Actor maid)
    If VolunteerSprintRequested && MMEAnimationSafety.Owns(maid, Owner)
        MMEExtensionsNative.SetMimicPathSprint(maid, False)
        Package travel = Game.GetFormFromFile(0x821, "MME Dungeon Surprises.esp") as Package
        Quest travelQuest = Game.GetFormFromFile(0x820, "MME Dungeon Surprises.esp") as Quest
        If travel
            ActorUtil.RemovePackageOverride(maid, travel)
            maid.EvaluatePackage()
        EndIf
        If travelQuest
            ReferenceAlias goal = travelQuest.GetAlias(0) as ReferenceAlias
            If goal && goal.GetReference() == VolunteerDestination
                goal.Clear()
            EndIf
        EndIf
        Debug.SendAnimationEvent(maid, "SprintStop")
    EndIf
    VolunteerSprintRequested = False
EndFunction

Function CancelVolunteerWardrobe(Actor maid, String reason)
    If maid && WardrobeMaid == maid
        StopVolunteerSprint(maid)
        WardrobeMaid = None
        VolunteerOpener = None
        MMEDungeonTrapEquipment.Restore(maid, Owner, reason)
        MMEAnimationSafety.Release(maid, Owner)
    EndIf
EndFunction

Function Approach(Actor maid, Int session)
    String reason = ApproachBlocked(maid, session)
    If reason != ""
        Return
    EndIf
    Owner = "DungeonTrap." + Self
    If !MMEAnimationSafety.TryAcquire(maid, Owner)
        Return
    EndIf
    WardrobeMaid = maid
    MMEMimicAlerts.NarrateSelection(maid)
    VolunteerSprinted = False
    VolunteerSprintRequested = False
    VolunteerTicket += 1
    VolunteerTimedOut = False
    VolunteerRunner = maid
    VolunteerEpoch = session
    EffectShader glow = Game.GetFormFromFile(0xFA4, "MMEAlert.esp") as EffectShader
    If glow
        glow.Play(maid, 7.0)
    Else
        Alarm("volunteer pink shader missing | actor=" + maid)
    EndIf
    Int soundInstance = -1
    If MMEReactionSounds.Enabled("enableMimicSounds")
        Sound cue = MMEReactionSounds.Resolve(maid, 0x854)
        If cue
            soundInstance = cue.Play(maid)
            If soundInstance > 0
                Sound.SetInstanceVolume(soundInstance, JsonUtil.GetFloatValue("/MMEAlerts/Settings", "reactionSoundVolume", 100.0) / 100.0)
            EndIf
        Else
            Alarm("volunteer low sound missing | actor=" + maid)
        EndIf
    EndIf
    MMELog.MasterDiagnostic("[MME Mimic Alerts] glow strip | actor=" + maid + " | worn chest=" + maid.GetWornForm(Armor.GetMaskForSlot(32)))
    VolunteerItems = MMEDungeonTrapEquipment.Strip(maid, Owner)
    reason = ApproachBlocked(maid, session)
    MMELog.MasterDiagnostic("[MME Mimic Alerts] before run | actor=" + maid + " | removed=" + VolunteerItems + " | blocked=" + reason)
    Float elapsed = 0.0
    String route = "run"
    String eventName = "MMEMimicVolunteerRun" + GetFormID()
    MMELog.MasterDiagnostic("[MME Mimic Alerts] run started | actor=" + maid + " | shader=" + glow + " | moan instance=" + soundInstance + " | distance=" + maid.GetDistance(Self))
    ObjectReference spot
    If reason == "" && maid.GetDistance(Self) > 160.0
        spot = LandingMarker()
        VolunteerDestination = spot
        If !spot
            VolunteerDestination = Self
        EndIf
        Quest travelQuest = Game.GetFormFromFile(0x820, "MME Dungeon Surprises.esp") as Quest
        Package travel = Game.GetFormFromFile(0x821, "MME Dungeon Surprises.esp") as Package
        If travelQuest && !travelQuest.IsRunning()
            travelQuest.Start()
        EndIf
        ReferenceAlias goal
        If travelQuest
            goal = travelQuest.GetAlias(0) as ReferenceAlias
        EndIf
        If goal && travel && travelQuest.IsRunning()
            goal.ForceRefTo(VolunteerDestination)
            ActorUtil.AddPackageOverride(maid, travel, 51, 1)
            VolunteerSprintRequested = True
            maid.EvaluatePackage()
            MMEExtensionsNative.SetMimicPathSprint(maid, True)
            Debug.SendAnimationEvent(maid, "SprintStart")
            MMELog.MasterDiagnostic("[MME Mimic Alerts] sprint package | actor=" + maid + " | worn chest=" + maid.GetWornForm(Armor.GetMaskForSlot(32)) + " | current=" + maid.GetCurrentPackage() + " | expected=" + travel)
        Else
            Alarm("volunteer travel package unavailable")
        EndIf
        RegisterForModEvent(eventName + "Timer", "OnVolunteerDeadline")
        SendModEvent(eventName + "Timer", "", VolunteerTicket as Float)
    EndIf
    While reason == "" && MMEMimicAlerts.ApproachStep(maid.GetDistance(Self), elapsed) == 0
        Utility.Wait(0.25)
        If VolunteerSprintRequested && !VolunteerSprinted && elapsed >= 0.25 && elapsed < 0.50 && !maid.IsSprinting()
            MMEExtensionsNative.SetMimicPathSprint(maid, True)
            Debug.SendAnimationEvent(maid, "SprintStart")
        EndIf
        If !VolunteerSprinted && maid.IsSprinting()
            VolunteerSprinted = True
            MMELog.MasterDiagnostic("[MME Mimic Alerts] sprint observed | actor=" + maid + " | distance=" + maid.GetDistance(Self))
        EndIf
        elapsed += 0.25
        If VolunteerTimedOut
            elapsed = 7.0
        EndIf
        reason = ApproachBlocked(maid, session)
    EndWhile
    VolunteerTicket += 1
    UnregisterForModEvent(eventName + "Timer")
    StopVolunteerSprint(maid)
    VolunteerRunner = None
    If reason == ""
        reason = MMEMimicPlacement.StartBlockReason(Self, maid, True)
    EndIf
    If reason == "" && MMEMimicAlerts.ApproachStep(maid.GetDistance(Self), elapsed) == 2
        MMELog.MasterDiagnostic("[MME Mimic Alerts] before fallback | distance=" + maid.GetDistance(Self) + " | actor=" + maid)
        If !spot
            spot = LandingMarker()
        EndIf
        If spot
            reason = ApproachBlocked(maid, session)
            If reason == ""
                route = "teleport"
                maid.MoveTo(spot)
            EndIf
        Else
            reason = "no safe landing"
        EndIf
    EndIf
    VolunteerDestination = None
    If spot
        spot.Delete()
    EndIf
    If reason == ""
        reason = ApproachBlocked(maid, session)
    EndIf
    If reason == "" && maid.GetDistance(Self) <= 160.0 && MMEMimicPlacement.StartBlockReason(Self, maid, True) == ""
        VolunteerOpener = maid
        MMELog.MasterDiagnostic("[MME Mimic Alerts] volunteer activates | actor=" + maid + " | route=" + route + " | distance=" + maid.GetDistance(Self))
        Activate(maid)
        ; Activation may be declined before Begin takes ownership.
        Int attempts = 0
        While WardrobeMaid == maid && attempts < 16
            Utility.Wait(0.25)
            attempts += 1
        EndWhile
        CancelVolunteerWardrobe(maid, "activation did not start")
    Else
        CancelVolunteerWardrobe(maid, reason)
        If glow
            glow.Stop(maid)
        EndIf
        If reason == ""
            reason = "final reach or encounter check"
        EndIf
        MMELog.MasterDiagnostic("[MME Mimic Alerts] volunteer canceled | actor=" + maid + " | reason=" + reason + " | distance=" + maid.GetDistance(Self))
    EndIf
EndFunction

Event OnActivate(ObjectReference akActionRef)
    If !IsLootChest()
        ; A legacy developer script may remain on the original reference in a save.
        BlockActivation(False)
        Return
    EndIf
    If Phase > 0
        Return
    EndIf
    VolunteerFeeding = VolunteerOpener && VolunteerOpener == akActionRef && VolunteerEpoch == MMEExtensionsNative.GetMovementSlapSession()
    VolunteerOpener = None
    Actor opener = akActionRef as Actor
    If opener == None
        Return
    EndIf
    If !MMEAlertsController.IsExtensionsEnabled() || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonMimic", 1) != 1 || StorageUtil.GetIntValue(Self, "MME.MimicChest.Used", 0) == 1
        ObjectReference original = MMEMimicPlacement.Restore(Self)
        If original != None
            original.Activate(opener, True)
        Else
            Activate(opener, True)
        EndIf
        Return
    EndIf
    If IsLocked()
        MMELog.MasterDiagnostic("[MME Mimic Placement] locked | chest=" + Self)
        Activate(opener, True)
        Return
    EndIf
    If opener == Game.GetPlayer() && !MMEChestTrapTargets.PlayerEnabled()
        Trace("player targeting off | opening original loot")
        ObjectReference loot = StorageUtil.GetFormValue(Self, "MME.Mimic.Original") as ObjectReference
        If loot && StorageUtil.GetIntValue(Self, "MME.Mimic.HoldsLoot") == 0
            loot.Activate(opener, True)
        Else
            Activate(opener, True)
        EndIf
        Return
    EndIf
    If StorageUtil.GetFormValue(Self, "MME.Mimic.Original") != None
        If (opener != Game.GetPlayer() && !MMEChestTrapTargets.AreNearbyAlliesEnabled(5)) || MMEMimicPlacement.StartBlockReason(Self, opener, VolunteerFeeding) != ""
            ObjectReference original = MMEMimicPlacement.Restore(Self)
            If original != None
                original.Activate(opener, True)
            EndIf
            Return
        EndIf
    EndIf
    ObjectReference sourceChest = StorageUtil.GetFormValue(Self, "MME.Mimic.Original") as ObjectReference
    Closing = False
    If Begin(opener, 2)
        StorageUtil.SetIntValue(Self, "MME.MimicChest.Used", 1)
        Trace("replacement chest accepted | original loot retained")
    Else
        If sourceChest != None && StorageUtil.GetIntValue(Self, "MME.Mimic.HoldsLoot") == 0
            sourceChest.Activate(opener, True)
        Else
            Activate(opener, True)
        EndIf
    EndIf
EndEvent

Function StartMilkingAudio()
    ; Start() now owns both milk extraction and audio.
EndFunction

Function StopMilkingAudio()
    MMETrapMilking.Silence(Subject)
EndFunction

Bool Function Begin(Actor target, Int creatureKind)
    Bool preStripped = creatureKind == 2 && VolunteerFeeding && WardrobeMaid == target && MMEAnimationSafety.Owns(target, Owner)
    If Phase != 0 || StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active") != None
        Trace("cleanup requested | caller=Bool Function Begin | phase=" + Phase + " | reason=" + LiveBlockReason())
        Finish(False)
        Return False
    EndIf
    AlignmentMidpoint = False
    BeginStoryShown = False
    EndStoryShown = False
    ReleaseTextPublished = False
    StoryPending = False
    Owner = "DungeonTrap." + Self
    Subject = target
    If preStripped
        WardrobeMaid = None
    EndIf
    Kind = creatureKind
    If !MMEAlertsController.IsExtensionsEnabled() || (Kind == 1 && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonWorm", 1) != 1) || (Kind == 2 && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonMimic", 1) != 1)
        Trace("cleanup requested | caller=Bool Function Begin | phase=" + Phase + " | reason=" + LiveBlockReason())
        Finish(False)
        Return False
    EndIf
    Epoch = MMEExtensionsNative.GetMovementSlapSession()
    MilkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If Subject == None || Subject.IsChild() || (Kind != 1 && Kind != 2)
        Trace("cleanup requested | caller=Bool Function Begin | phase=" + Phase + " | reason=" + LiveBlockReason())
        Finish(False)
        Return False
    EndIf
    ActorBase baseInfo = Subject.GetLeveledActorBase()
    If !MMEForcedMilkDrink.IsEligibleActor(Subject) || baseInfo == None || baseInfo.GetSex() != 1
        Trace("skip | actor is not a supported adult woman")
        Trace("cleanup requested | caller=Bool Function Begin | phase=" + Phase + " | reason=" + LiveBlockReason())
        Finish(False)
        Return False
    EndIf
    String blocked
    Bool acquired = preStripped
    If preStripped
        blocked = MMEAnimationSafety.GetPreparationSafetyReason(Subject, MilkController, False, False, False, Owner)
    Else
        blocked = MMEAnimationSafety.GetStartBlockReason(Subject, MilkController, False)
        If blocked == ""
            acquired = MMEAnimationSafety.TryAcquire(Subject, Owner)
        EndIf
    EndIf
    If blocked != "" || !acquired
        Trace("skip | reason=" + blocked)
        Trace("cleanup requested | caller=Bool Function Begin | phase=" + Phase + " | reason=" + LiveBlockReason())
        Finish(False)
        Return False
    EndIf
    StorageUtil.SetFormValue(None, "MMEExtensions.DungeonSurprise.Active", Self)
    Int attempts = 0
    While !Is3DLoaded() && attempts < 20
        Utility.Wait(0.1)
        attempts += 1
    EndWhile
    If !Is3DLoaded() || !MMEAnimationSafety.Owns(Subject, Owner) || StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active") != Self
        Fail("creature graph unavailable")
        Return False
    EndIf
    Idle start = GetIdle(0)
    If start == None || GetIdle(1) == None || GetIdle(2) == None
        Fail("paired idle records missing; reinstall resource component")
        Return False
    EndIf
    Form marker = Game.GetFormFromFile(0x34, "Skyrim.esm")
    If marker != None
        Anchor = PlaceAtMe(marker, 1, False, False)
    EndIf
    If Anchor == None
        Fail("position marker creation failed")
        Return False
    EndIf
    If IsLootChest()
        ExitAnchor = Subject.PlaceAtMe(marker, 1, False, False)
        If ExitAnchor == None
            Fail("exit marker creation failed")
            Return False
        EndIf
        ExitAnchor.MoveTo(Subject)
        ExitAnchor.SetAngle(0.0, 0.0, Subject.GetAngleZ())
    Else
        SetAngle(0.0, 0.0, Subject.GetAngleZ())
    EndIf
    Anchor.MoveTo(Self)
    Anchor.SetAngle(0.0, 0.0, GetAngleZ())
    If Kind == 2
        Float mimicHeadingDegrees = GetAngleZ()
        Anchor.MoveTo(Self, Math.Sin(mimicHeadingDegrees) * -60.0, Math.Cos(mimicHeadingDegrees) * -60.0, -10.0)
    EndIf
    ; One feature owns one actor. Never clear someone else's package overrides.
    OwnMovement = True
    If Subject == Game.GetPlayer()
        Game.SetPlayerAIDriven(True)
    Else
        Subject.SetRestrained(True)
        Subject.SetDontMove(True)
    EndIf
    Subject.SetVehicle(Anchor)
    Subject.MoveTo(Anchor)
    Subject.SetAngle(0.0, 0.0, Anchor.GetAngleZ())
    If !RegisterForAnimationEvent(Self, EntryEvent()) || !RegisterForAnimationEvent(Self, ExitEvent())
        Fail("animation event registration failed")
        Return False
    EndIf
    If !preStripped
        MMEDungeonTrapEquipment.Strip(Subject, Owner, Kind)
    EndIf
    If !IsLive()
        Trace("cleanup requested | caller=Bool Function Begin | phase=" + Phase + " | reason=" + LiveBlockReason())
        Finish(False)
        Return False
    EndIf
    TraceAlignment("positioned")
    Phase = 1
    Deadline = Utility.GetCurrentRealTime() + 20.0
    RegisterForSingleUpdate(1.0)
    If !PlayAnimation(EntryTrigger()) || !Subject.PlayIdle(start)
        Fail("paired entry rejected; verify generated actor behaviors")
        Return False
    EndIf
    Trace("entry accepted | kind=" + Kind)
    Return True
EndFunction

Idle Function GetIdle(Int offset)
    Int id = 0x810 + offset
    If Kind == 2
        id = 0x813 + offset
    EndIf
    Return Game.GetFormFromFile(id, "MME Dungeon Surprises.esp") as Idle
EndFunction

String Function EntryEvent()
    If Kind == 2
        Return "TransVoreStart"
    EndIf
    Return "Trans02"
EndFunction

String Function ExitEvent()
    If Kind == 2
        Return "TransVoreEndFail"
    EndIf
    Return "Trans02Spit"
EndFunction

String Function EntryTrigger()
    If Kind == 2
        Return "TriggerVoreStart"
    EndIf
    Return "Trigger02"
EndFunction

Event OnAnimationEvent(ObjectReference source, String eventName)
    If source != Self || !IsLive()
        Return
    EndIf
    If Phase == 1 && eventName == EntryEvent()
        TraceAlignment("entry event")
        StartHold()
    ElseIf Phase == 3 && eventName == ExitEvent()
        BeginAftermath()
    EndIf
EndEvent

Function StartHold()
    ; Claim the phase before any calls can yield. Duplicate graph events ignored.
    Phase = 2
    If !Subject.PlayIdle(GetIdle(1))
        Fail("paired loop rejected")
        Return
    EndIf
    HoldStarted = Utility.GetCurrentRealTime()
    LastTick = HoldStarted
    Deadline = HoldStarted + 10.0
    If !IsLive() || Phase != 2
        Trace("cleanup requested | caller=Function StartHold | phase=" + Phase + " | reason=" + LiveBlockReason())
        Finish(False)
        Return
    EndIf
    If Kind == 1 && GetDistance(Subject) > 1.0
        ; TNTR BakaTrapDeathWormVore.FireVoreSexTrap realigns the worm after the actor enters its loop.
        ; Keep the vehicle marker fixed; move only the creature, once, without a guessed offset.
        TraceAlignment("before loop realignment")
        CreatureReloadUntil = Utility.GetCurrentRealTime() + 3.0
        MoveTo(Subject)
        Trace("worm loop aligned | creature moved to actor after paired loop")
    EndIf
    TraceAlignment("loop start")
    If IsLootChest() && StorageUtil.GetFormValue(Self, "MME.Mimic.Original") != None
        MMEMimicPlacement.Accepted(Self, Subject)
    EndIf
    Trace("milking start enter | phase=" + Phase)
    MilkState = MMETrapMilking.Start(Subject, Kind)
    Trace("milking start return | phase=" + Phase + " | milkState=" + MilkState)
    If !IsLive() || Phase != 2
        Trace("cleanup requested | caller=Function StartHold | phase=" + Phase + " | reason=" + LiveBlockReason())
        Finish(False)
        Return
    EndIf
    StartMilkingAudio()
    Trace("hold | duration=10 | key=" + EscapeKey + " | milkState=" + MilkState)
    ; Optional text is dispatched through an event; generation never blocks release.
    RegisterForModEvent("MMEExtensions_DungeonTrapText", "OnTextRequest")
    QueueText(False)
    ShowEncounterStory(False)
    RegisterForSingleUpdate(1.0)
EndFunction

Function QueueText(Bool complete)
    Int handle = ModEvent.Create("MMEExtensions_DungeonTrapText")
    If handle
        ModEvent.PushForm(handle, Self)
        ModEvent.PushBool(handle, complete)
        ModEvent.Send(handle)
    EndIf
EndFunction

Event OnTextRequest(Form sequence, Bool complete)
    If sequence != Self || Subject == None || Epoch != MMEExtensionsNative.GetMovementSlapSession()
        Return
    EndIf
    If !complete && Phase != 2
        Return
    EndIf
    If VolunteerFeeding && !complete && Kind == 2 && MilkState > 0
        VolunteerFeeding = False
        Trace("volunteer feeding opening | opener=" + Subject)
        MMEMimicAlerts.VolunteerOpeningWithApproach(Subject, VolunteerItems, VolunteerSprinted)
        Return
    EndIf
    MMEDungeonTrapText.PublishWithEffects(Subject, Kind, MilkState == 2, complete, MilkState > 0)
EndEvent

Bool Function ShowEncounterStory(Bool complete)
    If !IsLive() || (complete && (Phase != 4 || !ReleaseConfirmed || EndStoryShown)) || (!complete && (Phase != 2 || BeginStoryShown))
        Return False
    EndIf
    ; Consume the stage even when toggled off; never replay it on a refresh/reload.
    If complete
        EndStoryShown = True
    Else
        BeginStoryShown = True
    EndIf
    If !MMEDungeonTrapReactions.EffectEnabled(Kind, "Stories")
        Trace("story skipped | toggle off | complete=" + complete)
        Return False
    EndIf
    If UI.IsMenuOpen("MessageBoxMenu")
        Trace("story skipped | another message box is open | complete=" + complete)
        Return False
    EndIf
    RegisterForMenu("MessageBoxMenu")
    StoryPending = True
    StoryOpened = False
    StoryStarted = Utility.GetCurrentRealTime()
    If complete
        MMEExhaustion.PauseForStory(Subject, ExhaustionRequest)
    EndIf
    Bool displayed = MMEDungeonTrapText.ShowStory(Subject, Kind, MilkState, complete, Removed)
    If !displayed
        ResumeStoryClock()
    EndIf
    Trace("story submitted | complete=" + complete + " | displayed=" + displayed)
    Return displayed
EndFunction

Event OnMenuOpen(String menuName)
    If menuName == "MessageBoxMenu" && StoryPending
        StoryOpened = True
    EndIf
EndEvent

Event OnMenuClose(String menuName)
    If menuName == "MessageBoxMenu" && StoryPending
        ResumeStoryClock()
    EndIf
EndEvent

Function ResumeStoryClock()
    If !StoryPending
        Return
    EndIf
    StoryPending = False
    UnregisterForMenu("MessageBoxMenu")
    If !IsLive()
        Return
    EndIf
    Float paused = Utility.GetCurrentRealTime() - StoryStarted
    If paused < 0.0
        paused = 0.0
    EndIf
    Deadline += paused
    If Phase == 2
        LastTick += paused
        HoldStarted += paused
    ElseIf Phase == 4
        MMEExhaustion.ResumeAfterStory(Subject, ExhaustionRequest)
    EndIf
    Trace("story clock resumed | phase=" + Phase + " | paused=" + paused)
EndFunction

String Function LiveBlockReason()
    If StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active") != Self
        Return "active reference changed"
    EndIf
    If Subject == None
        Return "actor missing"
    EndIf
    If Epoch != MMEExtensionsNative.GetMovementSlapSession()
        Return "session changed"
    EndIf
    If !MMEAnimationSafety.Owns(Subject, Owner)
        Return "ownership lost"
    EndIf
    If Subject.IsDead()
        Return "actor dead"
    EndIf
    If Subject.IsDisabled()
        Return "actor disabled"
    EndIf
    If !Subject.Is3DLoaded()
        Return "actor 3D unloaded"
    EndIf
    Return MMEAnimationSafety.GetResetBlockReason(Subject, MilkController, Owner)
EndFunction

Bool Function IsLive()
    Return LiveBlockReason() == ""
EndFunction

Event OnUpdate()
    If Phase == 0
        Return
    EndIf
    If !Is3DLoaded()
        If Utility.GetCurrentRealTime() < CreatureReloadUntil
            RegisterForSingleUpdate(1.0)
            Return
        EndIf
        Trace("cleanup requested | caller=OnUpdate | reason=creature remained unloaded | phase=" + Phase)
        Finish(False)
        Return
    EndIf
    If !IsLive() || Subject.IsInCombat()
        Trace("interrupted; restoring owned state")
        Trace("cleanup requested | caller=Event OnUpdate | phase=" + Phase + " | reason=" + LiveBlockReason())
        Finish(False)
        Return
    EndIf
    If StoryPending
        If UI.IsMenuOpen("MessageBoxMenu")
            StoryOpened = True
        ElseIf StoryOpened || Utility.GetCurrentRealTime() - StoryStarted >= 2.0
            ResumeStoryClock()
        EndIf
        RegisterForSingleUpdate(1.0)
        Return
    EndIf
    Float now = Utility.GetCurrentRealTime()
    If Phase == 2
        If !AlignmentMidpoint && now - HoldStarted >= 5.0
            AlignmentMidpoint = True
            TraceAlignment("mid hold")
        EndIf
        If now > LastTick
            Float remaining = Deadline - LastTick
            If remaining < 0.01
                remaining = 0.01
            EndIf
            Removed += MMETrapMilking.Update(Subject, (now - LastTick) / remaining, Kind)
            LastTick = now
        EndIf
        If now >= Deadline
            ReleaseTrap(True)
            Return
        EndIf
    ElseIf Phase == 4
        If ExhaustionRequest > 0 && !MMEExhaustion.IsActive(Subject)
            Trace("cleanup requested | caller=Event OnUpdate | phase=" + Phase + " | reason=" + LiveBlockReason())
            Finish(False)
            Return
        EndIf
        If now >= Deadline
            MMEExhaustion.SettleDue(Subject, ExhaustionRequest, Owner)
            Trace("cleanup requested | caller=Event OnUpdate | phase=" + Phase + " | reason=" + LiveBlockReason())
            Finish(False)
            Return
        EndIf
    ElseIf now >= Deadline
        Fail("animation phase timeout | phase=" + Phase)
        Return
    EndIf
    RegisterForSingleUpdate(1.0)
EndEvent




; Confirm release exactly once, then keep actor ownership through aftermath.
; No latent wait: the existing bounded update owns cancellation and recovery.
Function BeginAftermath()
    If Phase != 3
        Return
    EndIf
    If !Outcome || !IsLive()
        Trace("cleanup requested | caller=Function BeginAftermath | phase=" + Phase + " | reason=" + LiveBlockReason())
        Finish(False)
        Return
    EndIf
    Phase = 4
    ReleaseConfirmed = True
    Subject.SetVehicle(None)
    If ExitAnchor != None
        Subject.MoveTo(ExitAnchor)
        Subject.SetAngle(0.0, 0.0, ExitAnchor.GetAngleZ())
    EndIf
    Debug.SendAnimationEvent(Subject, "IdleForceDefaultState")
    MMETrapMilking.Finish(Subject, Removed, True, Kind)
    If !IsLive() || Phase != 4
        Trace("cleanup requested | caller=Function BeginAftermath | phase=" + Phase + " | reason=" + LiveBlockReason())
        Finish(False)
        Return
    EndIf
    ; Creature conversions share the released/exhausted pose, not the generic new-maid pose.
    ExhaustionRequest = MMEExhaustion.Start(Subject, 10.0, -1, Owner)
    If ExhaustionRequest <= 0
        Trace("exhaustion not accepted; restoring owned state")
        Trace("cleanup requested | caller=Function BeginAftermath | phase=" + Phase + " | reason=" + LiveBlockReason())
        Finish(False)
        Return
    EndIf
    Deadline = Utility.GetCurrentRealTime() + 12.0
    Trace("exhaustion service accepted | request=" + ExhaustionRequest)
    PublishReleaseText()
    ShowEncounterStory(True)
    RegisterForSingleUpdate(1.0)
EndFunction

Function ReleaseTrap(Bool completed)
    If Phase != 2
        Return
    EndIf
    Phase = 3
    StopMilkingAudio()
    Outcome = completed
    If EscapeKey > 0
        UnregisterForKey(EscapeKey)
        EscapeKey = -1
    EndIf
    Deadline = Utility.GetCurrentRealTime() + 20.0
    RegisterForSingleUpdate(1.0)
    String releaseTrigger = "Trigger02Spit"
    If Kind == 2
        releaseTrigger = "TransVoreLooptoFail"
    EndIf
    If !PlayAnimation(releaseTrigger) || !Subject.PlayIdle(GetIdle(2))
        Fail("paired release rejected")
    Else
        Trace("release | removed=" + Removed)
    EndIf
EndFunction

Event OnLoad()
    If WardrobeMaid && VolunteerEpoch != MMEExtensionsNative.GetMovementSlapSession()
        CancelVolunteerWardrobe(WardrobeMaid, "reload during approach")
    EndIf
    BlockActivation(IsLootChest())
    If StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active") == Self && Epoch != MMEExtensionsNative.GetMovementSlapSession()
        Recover()
    EndIf
EndEvent

Event OnUnload()
    Trace("unload | phase=" + Phase + " | release=" + ReleaseConfirmed)
    If Phase > 0 && !Closing
        ; MoveTo can rebuild the creature's 3D. Validate on the existing watchdog
        ; rather than cancelling an owned encounter inside that transient event.
        RegisterForSingleUpdate(1.0)
    EndIf
EndEvent

; A save can capture the short cleanup guard. Explicit load recovery must clear
; it rather than permanently skipping restoration on the next game session.
Function Recover()
    If Closing && ClosingEpoch == MMEExtensionsNative.GetMovementSlapSession()
        Return
    EndIf
    Closing = False
    Trace("cleanup requested | caller=Function Recover | phase=" + Phase + " | reason=" + LiveBlockReason())
    Finish(False)
EndFunction

Function Fail(String reason)
    Alarm(reason)
    Trace("cleanup requested | caller=Function Fail | phase=" + Phase + " | reason=" + LiveBlockReason())
    Finish(False)
EndFunction

Function Alarm(String reason)
    If !Alarmed
        Alarmed = True
        MMELog.Alarm("[MME Dungeon Trap] actor=" + Subject + " | kind=" + Kind + " | failure=" + reason)
    EndIf
EndFunction

Function Trace(String detail)
    MMELog.MasterDiagnostic("[MME Dungeon Trap] actor=" + Subject + " | " + detail)
EndFunction

Function Finish(Bool completed = False)
    If Closing
        Return
    EndIf
    Bool savedPose = Phase == 4 && ReleaseConfirmed && OwnMovement && Subject != None && Epoch != MMEExtensionsNative.GetMovementSlapSession()
    If savedPose && !Subject.Is3DLoaded() && !Subject.IsDead() && !Subject.IsDisabled()
        ; Keep the saved participant until its animation graph can receive the stop.
        RegisterForSingleUpdate(5.0)
        Return
    EndIf
    ClosingEpoch = MMEExtensionsNative.GetMovementSlapSession()
    If Closing
        Return
    EndIf
    Closing = True
    Trace("cleanup enter | phase=" + Phase + " | release=" + ReleaseConfirmed)
    StoryPending = False
    UnregisterForMenu("MessageBoxMenu")
    Bool narrateRecovery = Phase == 4 && ReleaseConfirmed && IsLive() && MMEExhaustion.EndedNormally(Subject, ExhaustionRequest)
    Bool verifyPose = Phase == 4 && ReleaseConfirmed && OwnMovement && ExhaustionRequest > 0
    Int endedPose = ExhaustionRequest
    MMEExhaustion.Cancel(Subject, ExhaustionRequest, "trap cleanup")
    ExhaustionRequest = 0
    StopMilkingAudio()
    If !completed
        MMETrapMilking.Stop(Subject)
    EndIf
    completed = completed && IsLive()
    ; Close the phase first: graph, input, timer and unload callbacks can race.
    Phase = 0
    UnregisterForUpdate()
    If EscapeKey > 0
        UnregisterForKey(EscapeKey)
    EndIf
    UnregisterForAnimationEvent(Self, EntryEvent())
    UnregisterForAnimationEvent(Self, ExitEvent())
    If savedPose
        ; Old saves can retain the trap phase after losing the cooperative owner.
        If MMEAnimationSafety.GetOwner(Subject) == "" && MMEAnimationSafety.GetStartBlockReason(Subject, MilkController, False) == ""
            MMEAnimationSafety.TryAcquire(Subject, Owner)
        EndIf
        String blocked = MMEAnimationSafety.GetResetBlockReason(Subject, MilkController, Owner)
        Trace("saved exhaustion recovery | owner=" + Owner + " | blocked=" + blocked)
    EndIf
    If Subject != None && MMEAnimationSafety.Owns(Subject, Owner)
        If OwnMovement
            Subject.SetVehicle(None)
            If ExitAnchor != None && Subject.Is3DLoaded()
                Subject.MoveTo(ExitAnchor)
                Subject.SetAngle(0.0, 0.0, ExitAnchor.GetAngleZ())
            EndIf
            If Subject == Game.GetPlayer()
                Game.SetPlayerAIDriven(False)
            Else
                Subject.SetRestrained(False)
                Subject.SetDontMove(False)
            EndIf
            If MMEAnimationSafety.GetResetBlockReason(Subject, MilkController, Owner) == ""
                Debug.SendAnimationEvent(Subject, "IdleForceDefaultState")
                If verifyPose
                    MMEExhaustion.QueuePoseExit(Subject, endedPose)
                EndIf
            EndIf
        EndIf
        If completed && IsLive() && MilkState > 0
            MMETrapMilking.Finish(Subject, Removed, True, Kind)
        EndIf
        MMEAnimationSafety.Release(Subject, Owner)
    EndIf
    ; Also handle load recovery when the animation owner was already cleared.
    MMEDungeonTrapEquipment.Restore(Subject, Owner, "trap final cleanup")
    ; Completion feedback comes only from confirmed exit, never watchdog/unload.
    ; Release text belongs to accepted exhaustion start.
    If narrateRecovery
        Trace("exhaustion completed | requesting release narration")
        MMEDungeonTrapText.NarrateRelease(Subject, Kind, MilkState == 2, MilkState > 0)
    EndIf
    UnregisterForModEvent("MMEExtensions_DungeonTrapText")
    Trace("cleanup | completed=" + completed + " | confirmed release=" + ReleaseConfirmed)
    Subject = None
    MilkController = None
    If Anchor != None
        Anchor.DisableNoWait()
        Anchor.Delete()
        Anchor = None
    EndIf
    If ExitAnchor != None
        ExitAnchor.DisableNoWait()
        ExitAnchor.Delete()
        ExitAnchor = None
    EndIf
    If StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active") == Self
        StorageUtil.UnsetFormValue(None, "MMEExtensions.DungeonSurprise.Active")
    EndIf
    If IsLootChest() && StorageUtil.GetFormValue(Self, "MME.Mimic.Original") != None
        MMEMimicPlacement.Restore(Self)
        If StorageUtil.GetIntValue(None, "MME.Mimic.RestorePending", 0) == 1
            MMEMimicPlacement.RestoreAll()
        EndIf
        Return
    EndIf
    ; Recovery may have been requested while another creature owned the actor.
    If StorageUtil.GetIntValue(None, "MME.Mimic.RestorePending", 0) == 1
        MMEMimicPlacement.RestoreAll()
    EndIf
    If IsLootChest()
        ; Legacy developer replacement: keep cleanup compatible with old saves.
        PlayAnimation("Reset")
        Closing = False
        Trace("replacement chest ready for loot")
        Return
    EndIf
    DisableNoWait()
    Delete()
EndFunction

; Preserve the original zero-argument cleanup ABI for existing compiled callers.
Function CleanUp()
    Trace("cleanup requested | caller=Function CleanUp | phase=" + Phase + " | reason=" + LiveBlockReason())
    Finish(False)
EndFunction

; Four bounded snapshots, no new polling. Distinguish reference displacement
; from skeletal/root-motion drift without guessing another alignment offset.
Function TraceAlignment(String point)
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enablePapyrusTrace", 0) != 1 || Subject == None || Anchor == None
        Return
    EndIf
    Float mimicHeadingDegrees = GetAngleZ()
    Float dx = Subject.GetPositionX() - GetPositionX()
    Float dy = Subject.GetPositionY() - GetPositionY()
    Float localX = dx * Math.Cos(mimicHeadingDegrees) - dy * Math.Sin(mimicHeadingDegrees)
    Float localY = dx * Math.Sin(mimicHeadingDegrees) + dy * Math.Cos(mimicHeadingDegrees)
    Trace("alignment " + point + " | phase=" + Phase + " | chestXYZ=" + GetPositionX() + "," + GetPositionY() + "," + GetPositionZ() + " | chestAZ=" + mimicHeadingDegrees + " | chestScale=" + GetScale())
    Trace("alignment " + point + " | anchorXYZ=" + Anchor.GetPositionX() + "," + Anchor.GetPositionY() + "," + Anchor.GetPositionZ() + " | anchorAZ=" + Anchor.GetAngleZ() + " | actorXYZ=" + Subject.GetPositionX() + "," + Subject.GetPositionY() + "," + Subject.GetPositionZ() + " | actorAZ=" + Subject.GetAngleZ() + " | actorScale=" + Subject.GetScale() + " | actorLocalXY=" + localX + "," + localY)
    String mouth = "Mimic_Mouth"
    If Kind == 1
        mouth = "WormMouth01"
        If NetImmerse.HasNode(Self, "WormRootBone", False)
            Trace("alignment " + point + " | wormRootZ=" + NetImmerse.GetNodeWorldPositionZ(Self, "WormRootBone", False))
        EndIf
    EndIf
    If NetImmerse.HasNode(Subject, "NPC Pelvis [Pelv]", False) && NetImmerse.HasNode(Self, mouth, False)
        Trace("alignment " + point + " | pelvisXYZ=" + NetImmerse.GetNodeWorldPositionX(Subject, "NPC Pelvis [Pelv]", False) + "," + NetImmerse.GetNodeWorldPositionY(Subject, "NPC Pelvis [Pelv]", False) + "," + NetImmerse.GetNodeWorldPositionZ(Subject, "NPC Pelvis [Pelv]", False) + " | mouthXYZ=" + NetImmerse.GetNodeWorldPositionX(Self, mouth, False) + "," + NetImmerse.GetNodeWorldPositionY(Self, mouth, False) + "," + NetImmerse.GetNodeWorldPositionZ(Self, mouth, False))
    EndIf
EndFunction

Function PublishReleaseText()
    If ReleaseConfirmed && !ReleaseTextPublished
        ReleaseTextPublished = True
        MMEDungeonTrapText.NotifyRelease(Subject, Kind, MilkState == 2, MilkState > 0)
    EndIf
EndFunction
