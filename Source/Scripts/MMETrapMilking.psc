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
