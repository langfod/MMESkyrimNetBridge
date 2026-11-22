Scriptname MMEDungeonSurprise extends ObjectReference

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

Event OnActivate(ObjectReference akActionRef)
    If !IsLootChest()
        ; A legacy developer script may remain on the original reference in a save.
        BlockActivation(False)
        Return
    EndIf
    If Phase > 0
        Return
    EndIf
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
    If StorageUtil.GetFormValue(Self, "MME.Mimic.Original") != None
        If !MMEMimicPlacement.CanStart(Self, opener)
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
        If sourceChest != None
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
    String blocked = MMEAnimationSafety.GetStartBlockReason(Subject, MilkController, False)
    If blocked != "" || !MMEAnimationSafety.TryAcquire(Subject, Owner)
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
    MMEDungeonTrapEquipment.Strip(Subject, Owner)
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
    MilkState = MMETrapMilking.Start(Subject)
    Trace("milking start return | phase=" + Phase + " | milkState=" + MilkState)
    If !IsLive() || Phase != 2
        Trace("cleanup requested | caller=Function StartHold | phase=" + Phase + " | reason=" + LiveBlockReason())
        Finish(False)
        Return
    EndIf
    If Subject == Game.GetPlayer() && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapQTE", 0) == 1
        EscapeKey = JsonUtil.GetIntValue("/MMEAlerts/Settings", "dungeonTrapEscapeKey", 17)
        If EscapeKey > 0 && EscapeKey < 282
            RegisterForKey(EscapeKey)
            Debug.Notification(MMELocalization.Text("Escape: tap your configured trap button five times."))
        Else
            EscapeKey = -1
            Alarm("invalid escape binding; timed release selected")
        EndIf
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
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapStories", 1) != 1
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
            Removed += MMETrapMilking.Update(Subject, (now - LastTick) / remaining)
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

Event OnKeyDown(Int keyCode)
    If !StoryPending && Phase == 2 && EscapeKey > 0 && keyCode == EscapeKey && IsLive()
        Presses += 1
        Trace("escape progress=" + Presses + "/5")
        If Presses >= 5
            ReleaseTrap(True)
        EndIf
    EndIf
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
    MMETrapMilking.Finish(Subject, Removed, True)
    PublishReleaseText()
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
    Trace("cleanup enter | phase=" + Phase + " | release=" + ReleaseConfirmed)
    Closing = True
    StoryPending = False
    UnregisterForMenu("MessageBoxMenu")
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
            EndIf
        EndIf
        If completed && IsLive() && MilkState > 0
            MMETrapMilking.Finish(Subject, Removed, True)
        EndIf
        MMEAnimationSafety.Release(Subject, Owner)
    EndIf
    ; Also handle load recovery when the animation owner was already cleared.
    MMEDungeonTrapEquipment.Restore(Subject, Owner, "trap final cleanup")
    ; Completion feedback comes only from confirmed exit, never watchdog/unload.
    If completed
        PublishReleaseText()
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
        MMEDungeonTrapText.PublishWithEffects(Subject, Kind, MilkState == 2, True, MilkState > 0)
    EndIf
EndFunction
