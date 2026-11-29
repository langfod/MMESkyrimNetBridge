Scriptname MMEExhaustion Hidden

; Presentation-only bounded service. StorageUtil registry survives saved stacks;
; epoch and request tokens prevent old timers/cancels adopting a newer hold.
String Function Root() Global
    Return "MMEExtensions.Exhaustion."
EndFunction

Int Function Start(Actor target, Float duration = 10.0, Int pose = -1, String callerOwner = "") Global
    If target == None || duration != duration || duration <= 0.0 || duration > 3600.0 || pose < -1 || pose > 1
        Return 0
    EndIf
    If !MMEAlertsController.IsExtensionsEnabled() || IsActive(target)
        Return 0
    EndIf
    MMEAlertsController controller = Game.GetFormFromFile(0x800, "MMEAlert.esp") as MMEAlertsController
    If controller == None || Game.GetModByName("MME Dungeon Surprises.esp") == 255
        MMELog.MasterDiagnostic("[MME Exhaustion] skipped | optional service/resources unavailable | actor=" + target)
        Return 0
    EndIf
    If StorageUtil.FormListCount(None, Root() + "Actors") >= 32
        MMELog.MasterDiagnostic("[MME Exhaustion] skipped | active request limit | actor=" + target)
        Return 0
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    String blocked = ""
    If callerOwner == ""
        blocked = MMEAnimationSafety.GetStartBlockReason(target, milkController, True)
    Else
        blocked = MMEAnimationSafety.GetResetBlockReason(target, milkController, callerOwner)
    EndIf
    If blocked != ""
        MMELog.MasterDiagnostic("[MME Exhaustion] skipped | actor=" + target + " | reason=" + blocked)
        Return 0
    EndIf
    If pose == -1
        pose = Utility.RandomInt(0, 1)
    EndIf
    Idle selected = Game.GetFormFromFile(0x816 + pose, "MME Dungeon Surprises.esp") as Idle
    If selected == None
        Alarm(target, "missing IDLE | pose=" + pose)
        Return 0
    EndIf
    Int request = StorageUtil.AdjustIntValue(None, Root() + "Serial", 1)
    If request <= 0
        request = 1
        StorageUtil.SetIntValue(None, Root() + "Serial", request)
    EndIf
    String owner = callerOwner
    If owner == ""
        owner = "Exhaustion." + request
        If !MMEAnimationSafety.TryAcquire(target, owner)
            Return 0
        EndIf
    EndIf
    ; Publish reservation before engine playback; duplicate starts cannot enter.
    StorageUtil.SetIntValue(target, Root() + "Request", request)
    StorageUtil.SetIntValue(target, Root() + "Epoch", MMEExtensionsNative.GetMovementSlapSession())
    StorageUtil.SetStringValue(target, Root() + "Owner", owner)
    StorageUtil.SetIntValue(target, Root() + "Owned", (callerOwner == "") as Int)
    StorageUtil.SetFloatValue(target, Root() + "Due", Utility.GetCurrentRealTime() + duration)
    StorageUtil.FormListAdd(None, Root() + "Actors", target, False)
    If !target.PlayIdle(selected)
        Alarm(target, "PlayIdle rejected | IDLE=" + selected + " | pose=" + pose + " | request=" + request)
        Cancel(target, request, "playback rejected")
        Return 0
    EndIf
    If callerOwner == ""
        MMEReactionAnimation.LockMovement(target, owner, "Exhaustion")
    EndIf
    MMELog.MasterDiagnostic("[MME Exhaustion] started | actor=" + target + " | request=" + request + " | pose=" + pose + " | IDLE=" + selected + " | duration=" + duration + " | owner=" + owner)
    controller.ScheduleNextUpdate()
    Return request
EndFunction

Bool Function PauseForStory(Actor target, Int request) Global
    If target == None || request <= 0 || StorageUtil.GetIntValue(target, Root() + "Request", 0) != request
        Return False
    EndIf
    If !StorageUtil.HasFloatValue(target, Root() + "StoryPause")
        StorageUtil.SetFloatValue(target, Root() + "StoryPause", Utility.GetCurrentRealTime())
    EndIf
    Return True
EndFunction

Function ResumeAfterStory(Actor target, Int request) Global
    If target == None || request <= 0 || StorageUtil.GetIntValue(target, Root() + "Request", 0) != request || !StorageUtil.HasFloatValue(target, Root() + "StoryPause")
        Return
    EndIf
    Float paused = Utility.GetCurrentRealTime() - StorageUtil.GetFloatValue(target, Root() + "StoryPause")
    StorageUtil.UnsetFloatValue(target, Root() + "StoryPause")
    If paused > 0.0
        StorageUtil.AdjustFloatValue(target, Root() + "Due", paused)
    EndIf
EndFunction

Bool Function IsActive(Actor target) Global
    Return target != None && StorageUtil.GetIntValue(target, Root() + "Request", 0) > 0
EndFunction

; Allow the trap watchdog to settle its own expired pose even when the shared tick runs late.
Function SettleDue(Actor target, Int request, String owner) Global
    If !target || request <= 0 || request != StorageUtil.GetIntValue(target, Root() + "Request", 0) || StorageUtil.HasFloatValue(target, Root() + "StoryPause")
        Return
    EndIf
    If StorageUtil.GetStringValue(target, Root() + "Owner", "") != owner || StorageUtil.GetIntValue(target, Root() + "Epoch", -1) != MMEExtensionsNative.GetMovementSlapSession() || !MMEAlertsController.IsExtensionsEnabled()
        Return
    EndIf
    If Utility.GetCurrentRealTime() >= StorageUtil.GetFloatValue(target, Root() + "Due", 0.0) && MMEAnimationSafety.GetResetBlockReason(target, Quest.GetQuest("MME_MilkQUEST") as MilkQUEST, owner) == ""
        Cancel(target, request, "duration complete")
    EndIf
EndFunction

Bool Function EndedNormally(Actor target, Int request) Global
    Return target && request > 0 && StorageUtil.GetIntValue(target, Root() + "CompletedRequest", 0) == request
EndFunction

Bool Function Cancel(Actor target, Int request, String reason = "caller cancelled") Global
    If target == None || request <= 0 || StorageUtil.GetIntValue(target, Root() + "Request", 0) != request
        Return False
    EndIf
    String owner = StorageUtil.GetStringValue(target, Root() + "Owner", "")
    Bool owned = StorageUtil.GetIntValue(target, Root() + "Owned", 0) == 1
    ; Close request first; stale callbacks cannot cancel a subsequent hold.
    If reason == "duration complete" && !owned
        StorageUtil.SetIntValue(target, Root() + "CompletedRequest", request)
    EndIf
    StopVoice(target)
    StorageUtil.UnsetIntValue(target, Root() + "Request")
    StorageUtil.UnsetIntValue(target, Root() + "Epoch")
    StorageUtil.UnsetIntValue(target, Root() + "Owned")
    StorageUtil.UnsetFloatValue(target, Root() + "Due")
    StorageUtil.UnsetFloatValue(target, Root() + "StoryPause")
    StorageUtil.UnsetStringValue(target, Root() + "Owner")
    StorageUtil.FormListRemove(None, Root() + "Actors", target, True)
    If owned
        ; Never clear a movement marker or graph now owned by a newer request.
        If MMEAnimationSafety.Owns(target, owner)
            MMEReactionAnimation.Reset(target, owner, "Exhaustion", False)
        EndIf
    EndIf
    ; Borrowed mode leaves graph, movement and lock cleanup to its caller.
    MMELog.MasterDiagnostic("[MME Exhaustion] finished | actor=" + target + " | request=" + request + " | owner=" + owner + " | reason=" + reason)
    Return True
EndFunction

Float Function NextDeadline() Global
    If StorageUtil.FormListCount(None, Root() + "Actors") > 0 || StorageUtil.FormListCount(None, Root() + "PoseChecks") > 0
        Return Utility.GetCurrentRealTime() + 1.0
    EndIf
    Return 0.0
EndFunction

Function Tick() Global
    CheckPoseExits()
    Int index = StorageUtil.FormListCount(None, Root() + "Actors") - 1
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    While index >= 0
        Actor target = StorageUtil.FormListGet(None, Root() + "Actors", index) as Actor
        If target == None
            StorageUtil.FormListRemoveAt(None, Root() + "Actors", index)
        Else
            Int request = StorageUtil.GetIntValue(target, Root() + "Request", 0)
            If request <= 0
                StorageUtil.FormListRemove(None, Root() + "Actors", target, True)
            EndIf
            String owner = StorageUtil.GetStringValue(target, Root() + "Owner", "")
            String reason = MMEAnimationSafety.GetResetBlockReason(target, milkController, owner)
            If StorageUtil.GetIntValue(target, Root() + "Epoch", -1) != MMEExtensionsNative.GetMovementSlapSession()
                reason = "session changed"
            ElseIf !MMEAlertsController.IsExtensionsEnabled()
                reason = "extensions disabled"
            ElseIf reason == "" && !StorageUtil.HasFloatValue(target, Root() + "StoryPause") && Utility.GetCurrentRealTime() >= StorageUtil.GetFloatValue(target, Root() + "Due", 0.0)
                reason = "duration complete"
            EndIf
            If reason != ""
                Cancel(target, request, reason)
            Else
                UpdateVoice(target)
            EndIf
        EndIf
        index -= 1
    EndWhile
EndFunction

Function Recover() Global
    ResumePoseExits()
    Int index = StorageUtil.FormListCount(None, Root() + "Actors") - 1
    While index >= 0
        Actor target = StorageUtil.FormListGet(None, Root() + "Actors", index) as Actor
        If target == None
            StorageUtil.FormListRemoveAt(None, Root() + "Actors", index)
        Else
            Cancel(target, StorageUtil.GetIntValue(target, Root() + "Request", 0), "controller/load recovery")
        EndIf
        index -= 1
    EndWhile
EndFunction

Function Alarm(Actor target, String reason) Global
    If StorageUtil.GetIntValue(target, Root() + "AlarmEpoch", -1) != MMEExtensionsNative.GetMovementSlapSession()
        StorageUtil.SetIntValue(target, Root() + "AlarmEpoch", MMEExtensionsNative.GetMovementSlapSession())
        MMELog.Alarm("[MME Exhaustion] failure | actor=" + target + " | " + reason)
    EndIf
EndFunction

Function StopVoice(Actor target) Global
    If StorageUtil.GetIntValue(target, Root() + "VoiceEpoch", -1) == MMEExtensionsNative.GetMovementSlapSession()
        Int instance = StorageUtil.GetIntValue(target, Root() + "Voice", -1)
        If instance > 0
            Sound.StopInstance(instance)
        EndIf
    EndIf
    StorageUtil.UnsetIntValue(target, Root() + "Voice")
    StorageUtil.UnsetIntValue(target, Root() + "VoiceEpoch")
    StorageUtil.UnsetFloatValue(target, Root() + "NextVoice")
EndFunction

Function UpdateVoice(Actor target) Global
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableReactionSounds", 1) != 1 || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMilkingMoans", 1) != 1
        StopVoice(target)
        Return
    EndIf
    Float now = Utility.GetCurrentRealTime()
    If now < StorageUtil.GetFloatValue(target, Root() + "NextVoice", 0.0)
        Return
    EndIf
    StopVoice(target)
    Sound voice = MMEReactionSounds.Resolve(target, 0x856)
    If voice != None
        Int instance = voice.Play(target)
        If instance > 0
            Sound.SetInstanceVolume(instance, JsonUtil.GetFloatValue("/MMEAlerts/Settings", "reactionSoundVolume", 100.0) / 100.0)
        EndIf
        StorageUtil.SetIntValue(target, Root() + "Voice", instance)
        StorageUtil.SetIntValue(target, Root() + "VoiceEpoch", MMEExtensionsNative.GetMovementSlapSession())
        MMELog.MasterDiagnostic("[MME Exhaustion] voice | actor=" + target + " | instance=" + instance)
    EndIf
    StorageUtil.SetFloatValue(target, Root() + "NextVoice", now + Utility.RandomFloat(3.0, 5.0))
EndFunction

; The trap has finished. Confirm its actor actually left the floor after the
; graph settles. Keep unconfirmed records across saves without idle polling.
Function QueuePoseExit(Actor target, Int request) Global
    StorageUtil.SetIntValue(target, Root() + "ExitToken", request)
    StorageUtil.SetIntValue(target, Root() + "ExitAttempts", 0)
    StorageUtil.SetIntValue(target, Root() + "UprightSamples", 0)
    StorageUtil.SetFloatValue(target, Root() + "VerifyAfter", Utility.GetCurrentRealTime() + 2.0)
    StorageUtil.FormListAdd(None, Root() + "PoseLedger", target, False)
    StorageUtil.FormListAdd(None, Root() + "PoseChecks", target, False)
    MMEAlertsController controller = Game.GetFormFromFile(0x800, "MMEAlert.esp") as MMEAlertsController
    If controller
        controller.ScheduleNextUpdate()
    EndIf
EndFunction

Function ResumePoseExits() Global
    Int i = StorageUtil.FormListCount(None, Root() + "PoseLedger")
    While i > 0
        i -= 1
        Actor target = StorageUtil.FormListGet(None, Root() + "PoseLedger", i) as Actor
        If target
            QueuePoseExit(target, StorageUtil.GetIntValue(target, Root() + "ExitToken", 0))
        Else
            StorageUtil.FormListRemoveAt(None, Root() + "PoseLedger", i)
        EndIf
    EndWhile
EndFunction

Function ClosePoseExit(Actor target) Global
    StorageUtil.FormListRemove(None, Root() + "PoseChecks", target, True)
    StorageUtil.FormListRemove(None, Root() + "PoseLedger", target, True)
    StorageUtil.UnsetIntValue(target, Root() + "ExitToken")
    StorageUtil.UnsetIntValue(target, Root() + "ExitAttempts")
    StorageUtil.UnsetIntValue(target, Root() + "UprightSamples")
    StorageUtil.UnsetFloatValue(target, Root() + "VerifyAfter")
EndFunction

; Use the direction of the torso, independent of actor height and ground level.
; Missing nodes or a collapsed skeleton cannot confirm a successful exit.
Int Function TorsoState(Float dx, Float dy, Float dz) Global
    Float lengthSquared = dx * dx + dy * dy + dz * dz
    If lengthSquared < 1.0
        Return -1
    EndIf
    If dz > 0.0 && dz * dz > lengthSquared * 0.5
        Return 1
    EndIf
    Return 0
EndFunction

Function CheckPoseExits() Global
    Int i = StorageUtil.FormListCount(None, Root() + "PoseChecks")
    While i > 0
        i -= 1
        Actor target = StorageUtil.FormListGet(None, Root() + "PoseChecks", i) as Actor
        If !target
            StorageUtil.FormListRemoveAt(None, Root() + "PoseChecks", i)
        ElseIf Utility.GetCurrentRealTime() >= StorageUtil.GetFloatValue(target, Root() + "VerifyAfter")
            CheckPoseExit(target)
        EndIf
    EndWhile
EndFunction

Function CheckPoseExit(Actor target) Global
    StorageUtil.SetFloatValue(target, Root() + "VerifyAfter", Utility.GetCurrentRealTime() + 2.0)
    If target.IsDead() || IsActive(target) || MMEAnimationSafety.GetOwner(target) != "" || target.GetCurrentScene()
        ; A new encounter supersedes the old recovery.
        ClosePoseExit(target)
        Return
    EndIf
    String blocked = MMEAnimationSafety.GetStartBlockReason(target, Quest.GetQuest("MME_MilkQUEST") as MilkQUEST, False)
    If blocked != "" || target.GetSleepState() != 0 || target.IsBleedingOut() || target.IsSneaking() || target.IsSwimming()
        StorageUtil.FormListRemove(None, Root() + "PoseChecks", target, True)
        MMELog.MasterDiagnostic("[MME Exhaustion] pose check deferred | actor=" + target + " | reason=" + blocked)
        Return
    EndIf
    String head = "NPC Head [Head]"
    String hips = "NPC Pelvis [Pelv]"
    Int posture = -1
    If NetImmerse.HasNode(target, head, False) && NetImmerse.HasNode(target, hips, False)
        Float dx = NetImmerse.GetNodeWorldPositionX(target, head, False) - NetImmerse.GetNodeWorldPositionX(target, hips, False)
        Float dy = NetImmerse.GetNodeWorldPositionY(target, head, False) - NetImmerse.GetNodeWorldPositionY(target, hips, False)
        Float dz = NetImmerse.GetNodeWorldPositionZ(target, head, False) - NetImmerse.GetNodeWorldPositionZ(target, hips, False)
        posture = TorsoState(dx, dy, dz)
    EndIf
    If posture == 1
        If StorageUtil.AdjustIntValue(target, Root() + "UprightSamples", 1) >= 2
            MMELog.MasterDiagnostic("[MME Exhaustion] pose exit confirmed upright | actor=" + target)
            ClosePoseExit(target)
        EndIf
        Return
    EndIf
    StorageUtil.SetIntValue(target, Root() + "UprightSamples", 0)
    Int attempt = StorageUtil.AdjustIntValue(target, Root() + "ExitAttempts", 1)
    If attempt > 3
        StorageUtil.FormListRemove(None, Root() + "PoseChecks", target, True)
        Alarm(target, "pose exit unconfirmed after bounded checks")
    ElseIf posture == 0
        Debug.SendAnimationEvent(target, "IdleForceDefaultState")
        MMELog.MasterDiagnostic("[MME Exhaustion] pose exit requested | actor=" + target + " | attempt=" + attempt)
    EndIf
EndFunction
