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
    String mora = MMEChestArmorTrap.MoraPlugin()
    If mora == ""
        Return
    EndIf
    If mora == "C5Kev's Herme Mora Priestess Armor Legenday 3BA.esl"
        GrantItem(target, mora, 0x810)
        GrantItem(target, mora, 0x811)
        GrantItem(target, mora, 0x812)
        GrantItem(target, mora, 0x813)
        GrantItem(target, mora, 0x814)
        GrantItem(target, mora, 0x815)
        GrantItem(target, mora, 0x816)
        GrantItem(target, mora, 0x817)
        GrantItem(target, mora, 0x82d)
        GrantItem(target, mora, 0x82e)
        GrantItem(target, mora, 0x82f)
        GrantItem(target, mora, 0x83d)
    Else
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
    EndIf
EndFunction

Function GrantItem(Actor target, String pluginName, Int localID) Global
    String grantKey = "MMEExtensions.DevQuickStart." + pluginName + "." + localID
    If StorageUtil.GetIntValue(None, grantKey, 0) != 0
        Return
    EndIf
    If !Game.IsPluginInstalled(pluginName)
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

; Legacy function/event names remain stable; AP developer test now selects the worm.
; Optional single-reference troubleshooting hook. Never changes the chest base,
; inventory, AP quests, normal chest history, or a user's regular trap cooldown.
ObjectReference Function GetMimicTestChest() Global
    If !Enabled() || Game.GetModByName("AlternatePerspective.esp") == 255
        Return None
    EndIf
    Return Game.GetFormFromFile(0x317E7D, "AlternatePerspective.esp") as ObjectReference
EndFunction

Function ReportMimicReadiness() Global
    If !Enabled()
        If GetQuickStartChest() != None
            MMELog.MasterDiagnostic("[MME Quick Start Chest] ready | AP starter chest uses normal trap pool")
        EndIf
        Return
    EndIf
    ObjectReference chest = GetMimicTestChest()
    If chest == None
        MMELog.MasterDiagnostic("[MME Dev Worm] skip | optional Alternate Perspective chest unavailable")
        Return
    EndIf
    MMELog.MasterDiagnostic("[MME Dev Worm] ready | chest=" + chest + " | resource module=" + MMEChestEventPool.ResourcesAvailable())
EndFunction

; The native exact-reference event is shared by both optional startup choices.
; Developer wins when both choices are installed; normal Quick Start keeps all
; production probability, eligibility, one-shot and cooldown rules.
Function HandleMimicTest(Actor opener, String identity) Global
    If !Enabled()
        HandleQuickStartChest(opener, identity)
        Return
    EndIf
    ObjectReference chest = GetMimicTestChest()
    If chest == None
        Return
    EndIf
    If chest != MMEChestEventPool.ResolveChest(identity) || opener == None
        MMELog.MasterDiagnostic("[MME Dev Worm] skip | unrelated or invalid activation")
        Return
    EndIf
    If !MMEAlertsController.IsExtensionsEnabled() || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonWorm", 1) != 1
        MMELog.MasterDiagnostic("[MME Dev Worm] skip | main or worm toggle disabled | actor=" + opener)
        Return
    EndIf
    If !MMEChestEventPool.ResourcesAvailable()
        If StorageUtil.GetIntValue(chest, "MME.Dev.AP.MissingResource", 0) == 0
            StorageUtil.SetIntValue(chest, "MME.Dev.AP.MissingResource", 1)
            MMELog.Alarm("[MME Dev Worm] start failed | actor=" + opener + " | optional Dungeon Surprises component not installed")
        EndIf
        Return
    EndIf
    If StorageUtil.GetIntValue(chest, "MME.Dev.AP.Worm.Done", 0) == 1
        MMELog.MasterDiagnostic("[MME Dev Worm] skip | test already started; ResetMimicTest permits another opening")
        Return
    EndIf
    If StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active") != None
        MMELog.MasterDiagnostic("[MME Dev Worm] skip | another encounter owns the scene")
        Return
    EndIf
    Float now = Utility.GetCurrentRealTime()
    Float pending = StorageUtil.GetFloatValue(chest, "MME.Dev.AP.Worm.Pending", -1.0)
    If pending >= 0.0 && now >= pending && now - pending < 30.0
        Return
    EndIf
    StorageUtil.SetFloatValue(chest, "MME.Dev.AP.Worm.Pending", now)
    ; Standard Wait pauses in menus: begin after the loot window closes rather
    ; than spending the entry watchdog while the character cannot animate.
    Int session = MMEExtensionsNative.GetMovementSlapSession()
    Utility.Wait(0.1)
    If session != MMEExtensionsNative.GetMovementSlapSession()
        Return
    EndIf
    If !Enabled() || !MMEAlertsController.IsExtensionsEnabled() || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonWorm", 1) != 1
        StorageUtil.UnsetFloatValue(chest, "MME.Dev.AP.Worm.Pending")
        Return
    EndIf
    Bool accepted = MMEChestEventPool.StartCreature(chest, opener, 1)
    StorageUtil.UnsetFloatValue(chest, "MME.Dev.AP.Worm.Pending")
    If accepted
        StorageUtil.SetIntValue(chest, "MME.Dev.AP.Worm.Done", 1)
    EndIf
    MMELog.MasterDiagnostic("[MME Dev Worm] entry result=" + accepted + " | actor=" + opener + " | chest=" + chest + " | fixed contents preserved")
EndFunction

Bool Function ResetMimicTest() Global
    ObjectReference chest = GetMimicTestChest()
    If chest == None || StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active") != None
        Return False
    EndIf
    StorageUtil.UnsetIntValue(chest, "MME.Dev.AP.Worm.Done")
    StorageUtil.UnsetFloatValue(chest, "MME.Dev.AP.Worm.Pending")
    MMELog.MasterDiagnostic("[MME Dev Worm] reset | next eligible opening guaranteed; native 30-second debounce still applies")
    Return True
EndFunction

ObjectReference Function GetQuickStartChest() Global
    If JsonUtil.GetIntValue("/MMEAlerts/QuickStart", "enabled", 0) != 1 || Game.GetModByName("AlternatePerspective.esp") == 255
        Return None
    EndIf
    Return Game.GetFormFromFile(0x317E7D, "AlternatePerspective.esp") as ObjectReference
EndFunction

Function HandleQuickStartChest(Actor opener, String identity) Global
    ObjectReference chest = GetQuickStartChest()
    If chest == None || opener == None
        Return
    EndIf
    If chest != MMEChestEventPool.ResolveChest(identity)
        Return
    EndIf
    Int session = MMEExtensionsNative.GetMovementSlapSession()
    Utility.Wait(0.1)
    If session != MMEExtensionsNative.GetMovementSlapSession()
        Return
    EndIf
    If Enabled() || GetQuickStartChest() != chest
        Return
    EndIf
    MMELog.MasterDiagnostic("[MME Quick Start Chest] normal pool | actor=" + opener + " | chest=" + chest)
    MMEChestEventPool.HandleActivation(opener, identity, False)
EndFunction
