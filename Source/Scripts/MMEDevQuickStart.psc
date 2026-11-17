Scriptname MMEDevQuickStart Hidden

Bool Function Enabled() Global
    Return JsonUtil.GetIntValue("/MMEAlerts/DevQuickStart", "enabled", 0) == 1
EndFunction

Function Grant(Actor target) Global
    If target == None || !Enabled()
        Return
    EndIf
    String tentacle = "C5Kev's Tentacled Terrors Of Tamriel 3BA.esp"
    GrantItem(target, tentacle, 0x0012F0)
    GrantItem(target, tentacle, 0x0012F1)
    GrantItem(target, tentacle, 0x0012F2)
    GrantItem(target, tentacle, 0x00131F)
    GrantItem(target, tentacle, 0x001320)
    GrantItem(target, tentacle, 0x001321)
    String mora = "C5Kev's HM Priestess Armor Legenday 3BA NT.esp"
    GrantItem(target, mora, 0x054BF6)
    GrantItem(target, mora, 0x054BF7)
    GrantItem(target, mora, 0x054BF8)
    GrantItem(target, mora, 0x054BFA)
    GrantItem(target, mora, 0x054BFB)
    GrantItem(target, mora, 0x054BFC)
    GrantItem(target, mora, 0x054BFD)
    GrantItem(target, mora, 0x054BFE)
    GrantItem(target, mora, 0x054C20)
    GrantItem(target, mora, 0x054C21)
    GrantItem(target, mora, 0x054C22)
    GrantItem(target, mora, 0x060CB9)
EndFunction

Function GrantItem(Actor target, String pluginName, Int localID) Global
    String grantKey = "MMEExtensions.DevQuickStart." + pluginName + "." + localID
    If StorageUtil.GetIntValue(None, grantKey, 0) != 0
        Return
    EndIf
    If Game.GetModByName(pluginName) == 255
        MMELog.MasterDiagnostic("[MME Extensions Dev QuickStart] skip | missing optional plugin=" + pluginName)
        Return
    EndIf
    Armor item = Game.GetFormFromFile(localID, pluginName) as Armor
    If item == None
        If StorageUtil.GetIntValue(None, grantKey + ".alarm", 0) == 0
            StorageUtil.SetIntValue(None, grantKey + ".alarm", 1)
            MMELog.Alarm("[MME Extensions Dev QuickStart] unresolved armor | actor=" + target + " | plugin=" + pluginName + " | local=" + localID)
        EndIf
        Return
    EndIf
    ; Claim before AddItem's latent call; release on failed verification.
    StorageUtil.SetIntValue(None, grantKey, 1)
    Int before = target.GetItemCount(item)
    target.AddItem(item, 1, False)
    If target.GetItemCount(item) <= before
        StorageUtil.UnsetIntValue(None, grantKey)
        If StorageUtil.GetIntValue(None, grantKey + ".grantAlarm", 0) == 0
            StorageUtil.SetIntValue(None, grantKey + ".grantAlarm", 1)
            MMELog.Alarm("[MME Extensions Dev QuickStart] grant failed | actor=" + target + " | item=" + item)
        EndIf
        Return
    EndIf
    MMELog.MasterDiagnostic("[MME Extensions Dev QuickStart] granted | actor=" + target + " | item=" + item)
EndFunction
