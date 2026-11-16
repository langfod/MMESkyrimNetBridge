Scriptname MMEFullnessState Hidden

; Derived status only: original MME remains the sole milk/capacity authority.
Function Configure() Global
    Bool enabled = MMEAlertsController.IsExtensionsEnabled() && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMilkFullnessIdles", 1) == 1
    MMEExtensionsNative.SetMilkFullnessIdlesEnabled(enabled)
EndFunction

Function Reset() Global
    MMEExtensionsNative.ResetFullnessState()
    Configure()
EndFunction

Bool Function IsAddonInstalled() Global
    Return JsonUtil.JsonExists("/MMEAlerts/FullnessIdleAddon")
EndFunction

Function Block(Actor target, String owner, Bool blocked) Global
    MMEExtensionsNative.BlockFullnessIdle(target, MMEExtensionsNative.GetFullnessEpoch(), owner, blocked)
EndFunction

Function Refresh(Actor target) Global
    If target == None
        Return
    EndIf
    Int epoch = MMEExtensionsNative.GetFullnessEpoch()
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Float current = -1.0
    Float maximum = -1.0
    Bool safe = False
    If MMEAlertsController.IsExtensionsEnabled() && MMEArmorScript.IsValidMilkMaid(target, milk) && target.Is3DLoaded()
        If !StorageUtil.HasFloatValue(target, "MME.MilkMaid.MilkMaximum")
            MME_Storage.getMilkMaximum(target)
        EndIf
        current = StorageUtil.GetFloatValue(target, "MME.MilkMaid.MilkCount", -1.0)
        maximum = StorageUtil.GetFloatValue(target, "MME.MilkMaid.MilkMaximum", -1.0)
        safe = MMEAnimationSafety.GetStartBlockReason(target, milk, True) == ""
        If maximum <= 0.0 || current < 0.0
            If StorageUtil.GetIntValue(target, "MME.Fullness.InvalidAlarm", 0) == 0
                MMELog.Alarm("[MME Fullness] snapshot rejected | actor=" + target + " | invalid milk/capacity=" + current + "/" + maximum)
                StorageUtil.SetIntValue(target, "MME.Fullness.InvalidAlarm", 1)
            EndIf
        Else
            StorageUtil.UnsetIntValue(target, "MME.Fullness.InvalidAlarm")
        EndIf
    EndIf
    Float interval = JsonUtil.GetFloatValue("/MMEAlerts/Settings", "pollingInterval", 15.0)
    If interval < 3.0
        interval = 3.0
    ElseIf interval > 3600.0
        interval = 3600.0
    EndIf
    Int change = MMEExtensionsNative.PublishFullnessState(target, epoch, current, maximum, safe, interval * 2.0 + 5.0)
    If change >= 0
        ; Previous/new states come from one publication, not racing cache getters.
        Int previous = (change / 8) - 1
        Int fullnessState = (change % 8) - 1
        Float percent = -1.0
        If fullnessState >= 0
            percent = (current / maximum) * 100.0
        EndIf
        MMELog.MasterDiagnostic("[MME Fullness] state changed | actor=" + target + " | previous=" + previous + " | state=" + fullnessState + " | percent=" + percent)
        Int eventHandle = ModEvent.Create("MMEExtensions_MilkFullnessChanged")
        If eventHandle
            ModEvent.PushForm(eventHandle, target)
            ModEvent.PushInt(eventHandle, previous)
            ModEvent.PushInt(eventHandle, fullnessState)
            ModEvent.PushFloat(eventHandle, percent)
            ModEvent.Send(eventHandle)
        EndIf
    EndIf
EndFunction

Function Observe(Actor[] nearby) Global
    Configure()
    Int i = 0
    While i < nearby.Length
        Refresh(nearby[i])
        i += 1
    EndWhile
EndFunction

Function RefreshNearby() Global
    Observe(MMEExtensionsNative.GetNearbyActors(2000.0))
EndFunction
