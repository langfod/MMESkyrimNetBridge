Scriptname MMETrapMilking Hidden

; Bounded adapter for externally animated encounters. Never starts MilkSelf or
; MilkingCycle: those own their own duration/controls. MME remains authoritative
; for registration, resource bounds, scaling and post-milking buffs.
Int Function Prepare(Actor target) Global
    If target == None || target.IsChild() || !MMEAlertsController.IsExtensionsEnabled()
        Return 0
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapMilk", 1) != 1
        Return 0
    EndIf
    If MMEExtensionsAPI.IsMilkMaid(target)
        Return 1
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapConversion", 1) != 1 || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMilkMaidCurseTrap", 1) != 1
        Return 0
    EndIf
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milk == None || !MMEChestEventPool.HasCapacity(target)
        Return 0
    EndIf
    milk.AssignSlotMaid(target)
    If !MMEExtensionsAPI.IsMilkMaid(target)
        MMELog.MasterDiagnostic("[MME Trap Milk] registration declined | actor=" + target)
        Return 0
    EndIf
    Return 2
EndFunction

Float Function Drain(Actor target, Float fraction) Global
    If !MMEAlertsController.IsExtensionsEnabled() || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapMilk", 1) != 1 || !MMEExtensionsAPI.IsMilkMaid(target)
        Return 0.0
    EndIf
    If fraction <= 0.0
        Return 0.0
    ElseIf fraction > 1.0
        fraction = 1.0
    EndIf
    Float before = MME_Storage.getMilkCurrent(target)
    If before <= 0.0
        Return 0.0
    EndIf
    MME_Storage.setMilkCurrent(target, before * (1.0 - fraction), False)
    Float removed = before - MME_Storage.getMilkCurrent(target)
    If removed < 0.0
        Return 0.0
    EndIf
    Return removed
EndFunction

Function Complete(Actor target, Float removed) Global
    If target == None || !MMEAlertsController.IsExtensionsEnabled() || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapMilk", 1) != 1 || !MMEExtensionsAPI.IsMilkMaid(target)
        Return
    EndIf
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milk == None
        Return
    EndIf
    ; Completion only, never on abort. No bottles: the creature consumed it.
    MME_Storage.setLactacidCurrent(target, 10.0)
    If removed > 0.0
        StorageUtil.AdjustFloatValue(target, "MME.MilkMaid.TimesMilked", removed)
        milk.MaidLevelCheck(target)
        milk.CurrentSize(target)
        milk.PostMilk(target)
    EndIf
    MMELog.MasterDiagnostic("[MME Trap Milk] completed | actor=" + target + " | removed=" + removed + " | lactacid=10")
EndFunction


; One actor-local session owns resource ticks and sound handles together.
; Caller owns its bounded timer and must Stop on release, abort or load recovery.
Int Function Start(Actor target) Global
    If target == None || target.IsChild() || !MMEAlertsController.IsExtensionsEnabled()
        Return 0
    EndIf
    Stop(target)
    Int milkStatus = Prepare(target)
    ; Audio is presentation; only positive milkStatus authorizes resource effects.
    StorageUtil.SetIntValue(target, "MME.TrapMilk.Epoch", MMEExtensionsNative.GetMovementSlapSession())
    StorageUtil.SetIntValue(target, "MME.TrapMilk.Active", 1)
    StorageUtil.SetIntValue(target, "MME.TrapMilk.MilkEffects", milkStatus)
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milk != None && milk.MilkSound != None
        StorageUtil.SetIntValue(target, "MME.TrapMilk.Sound", milk.MilkSound.Play(target))
    EndIf
    StorageUtil.SetFloatValue(target, "MME.TrapMilk.NextVoice", 0.0)
    UpdateVoice(target)
    MMELog.MasterDiagnostic("[MME Trap Milk] started | actor=" + target + " | milkStatus=" + milkStatus)
    Return milkStatus
EndFunction

Float Function Update(Actor target, Float fraction) Global
    If target == None || StorageUtil.GetIntValue(target, "MME.TrapMilk.Active", 0) != 1 || StorageUtil.GetIntValue(target, "MME.TrapMilk.Epoch", -1) != MMEExtensionsNative.GetMovementSlapSession()
        Return 0.0
    EndIf
    If !MMEAlertsController.IsExtensionsEnabled() || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapMilk", 1) != 1
        Stop(target)
        Return 0.0
    EndIf
    UpdateVoice(target)
    If StorageUtil.GetIntValue(target, "MME.TrapMilk.MilkEffects", 0) > 0
        Return Drain(target, fraction)
    EndIf
    Return 0.0
EndFunction

Function UpdateVoice(Actor target) Global
    Float now = Utility.GetCurrentRealTime()
    Bool enabled = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableReactionSounds", 1) == 1 && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMilkingMoans", 1) == 1
    If !enabled || now >= StorageUtil.GetFloatValue(target, "MME.TrapMilk.NextVoice", 0.0)
        Int prior = StorageUtil.GetIntValue(target, "MME.TrapMilk.Voice", -1)
        If prior > 0
            Sound.StopInstance(prior)
        EndIf
        StorageUtil.SetIntValue(target, "MME.TrapMilk.Voice", -1)
        If !enabled
            Return
        EndIf
        ; SOUN descriptor selects a random bundled clip. Stop-before-replace
        ; prevents overlap without assuming every clip has the same duration.
        Sound voice = MMEReactionSounds.Resolve(target, 0x856)
        If voice != None
            Int instance = voice.Play(target)
            StorageUtil.SetIntValue(target, "MME.TrapMilk.Voice", instance)
            If instance > 0
                Sound.SetInstanceVolume(instance, JsonUtil.GetFloatValue("/MMEAlerts/Settings", "reactionSoundVolume", 100.0) / 100.0)
            EndIf
            MMELog.MasterDiagnostic("[MME Trap Milk] voice | actor=" + target + " | instance=" + instance)
        EndIf
        StorageUtil.SetFloatValue(target, "MME.TrapMilk.NextVoice", now + Utility.RandomFloat(3.0, 4.0))
    EndIf
EndFunction

Function Silence(Actor target) Global
    If target == None
        Return
    EndIf
    ; Sound IDs belong to the current process; never stop a saved stale ID.
    If StorageUtil.GetIntValue(target, "MME.TrapMilk.Epoch", -1) == MMEExtensionsNative.GetMovementSlapSession()
        Int milkSound = StorageUtil.GetIntValue(target, "MME.TrapMilk.Sound", -1)
        Int voiceSound = StorageUtil.GetIntValue(target, "MME.TrapMilk.Voice", -1)
        If milkSound > 0
            Sound.StopInstance(milkSound)
        EndIf
        If voiceSound > 0
            Sound.StopInstance(voiceSound)
        EndIf
    EndIf
    StorageUtil.SetIntValue(target, "MME.TrapMilk.Sound", -1)
    StorageUtil.SetIntValue(target, "MME.TrapMilk.Voice", -1)
EndFunction

Function Stop(Actor target) Global
    If target == None
        Return
    EndIf
    Silence(target)
    StorageUtil.UnsetIntValue(target, "MME.TrapMilk.Active")
    StorageUtil.UnsetIntValue(target, "MME.TrapMilk.MilkEffects")
    StorageUtil.UnsetIntValue(target, "MME.TrapMilk.Sound")
    StorageUtil.UnsetIntValue(target, "MME.TrapMilk.Voice")
    StorageUtil.UnsetIntValue(target, "MME.TrapMilk.Epoch")
    StorageUtil.UnsetFloatValue(target, "MME.TrapMilk.NextVoice")
EndFunction

Function Finish(Actor target, Float removed, Bool completed = False) Global
    Bool active = target != None && StorageUtil.GetIntValue(target, "MME.TrapMilk.Active", 0) == 1 && StorageUtil.GetIntValue(target, "MME.TrapMilk.MilkEffects", 0) > 0 && StorageUtil.GetIntValue(target, "MME.TrapMilk.Epoch", -1) == MMEExtensionsNative.GetMovementSlapSession()
    Stop(target)
    If completed && active
        Complete(target, removed)
    EndIf
EndFunction
