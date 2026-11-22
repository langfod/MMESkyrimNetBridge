Scriptname MMEMimicPlacement Hidden

; Save-persistent original/proxy pairs. Original inventory is never moved.
Function Scan(Cell area) Global
    String settings = "/MMEAlerts/Settings"
    If JsonUtil.GetIntValue(settings, "enableChestEventPool", 1) != 1 || area == None || !MMEChestEventPool.ResourcesAvailable() || !MMEAlertsController.IsExtensionsEnabled() || JsonUtil.GetIntValue(settings, "enableDungeonMimic", 1) != 1
        Return
    EndIf
    If StorageUtil.GetIntValue(None, "MME.Mimic.ScanSession", -1) == MMEExtensionsNative.GetMovementSlapSession()
        Return
    EndIf
    StorageUtil.SetIntValue(None, "MME.Mimic.ScanSession", MMEExtensionsNative.GetMovementSlapSession())
    Int count = area.GetNumRefs(28)
    MMELog.MasterDiagnostic("[MME Mimic Placement] scan | cell=" + area + " | containers=" + count)
    ObjectReference[] snapshot = new ObjectReference[128]
    Int total = count
    If total > 128
        total = 128
    EndIf
    Int i = 0
    While i < total
        snapshot[i] = area.GetNthRef(i, 28)
        i += 1
    EndWhile
    i = 0
    While i < total
        ObjectReference chest = snapshot[i]
        If chest != None && !chest.IsDisabled() && StorageUtil.GetIntValue(chest, "MME.Mimic.Rolled", 0) == 0
            Bool developer = MMEDevQuickStart.Enabled()
            If chest.GetKey() == None && MMEExtensionsNative.IsSafeMimicChest(chest, developer, JsonUtil.GetIntValue(settings, "enablePapyrusTrace", 0) == 1)
                Bool bonus = JsonUtil.GetIntValue(settings, "enableChestPoolFirstBonus", 1) == 1 && !MMEExtensionsAPI.IsMilkMaid(Game.GetPlayer()) && StorageUtil.GetIntValue(Game.GetPlayer(), "MMEExtensions.ChestPool.FirstUsed", 0) == 0 && StorageUtil.GetFormValue(None, "MME.Mimic.BonusReserved") == None
                Int chance = JsonUtil.GetIntValue(settings, "dungeonMimicChance", 10)
                If developer || bonus
                    chance = 100
                EndIf
                Int roll = Utility.RandomInt(1, 100)
                StorageUtil.SetIntValue(chest, "MME.Mimic.Rolled", 1)
                MMELog.MasterDiagnostic("[MME Mimic Placement] roll | chest=" + chest + " | chance=" + chance + " | roll=" + roll + " | bonus=" + bonus)
                If roll <= chance
                    ; This exact developer reference is deliberately locked once for the lockpick test.
                    If developer && chest == Game.GetFormFromFile(0x0C89C5, "Skyrim.esm")
                        chest.SetLockLevel(25)
                        chest.Lock(True)
                    EndIf
                    If Place(chest) && bonus
                        StorageUtil.SetFormValue(None, "MME.Mimic.BonusReserved", chest)
                    EndIf
                EndIf
            ElseIf MMEChestEventPool.IsCompatibleMimicChest(chest) || (developer && chest == Game.GetFormFromFile(0x0C89C5, "Skyrim.esm"))
                MMELog.MasterDiagnostic("[MME Mimic Placement] safety skip | chest=" + chest + " | keyed=" + (chest.GetKey() != None) + " | developer=" + developer)
            EndIf
        EndIf
        i += 1
    EndWhile
    StorageUtil.UnsetIntValue(None, "MME.Mimic.ScanSession")
EndFunction

Bool Function Place(ObjectReference original) Global
    Form base = Game.GetFormFromFile(0x803, "MME Dungeon Surprises.esp")
    If base == None || original == None
        Return False
    EndIf
    ; Spawn disabled: capture the original before anything can activate the proxy.
    ObjectReference proxy = original.PlaceAtMe(base, 1, True, True)
    If proxy == None
        MMELog.Alarm("[MME Mimic Placement] placement failed | chest=" + original)
        Return False
    EndIf
    StorageUtil.SetFormValue(proxy, "MME.Mimic.Original", original)
    StorageUtil.FormListAdd(None, "MME.Mimic.Proxies", proxy, False)
    proxy.RemoveAllItems(None, False, True)
    proxy.MoveTo(original)
    proxy.SetAngle(0.0, 0.0, original.GetAngleZ())
    proxy.SetScale(original.GetScale())
    proxy.SetLockLevel(original.GetLockLevel())
    proxy.Lock(original.IsLocked())
    StorageUtil.SetIntValue(original, "MME.Mimic.Claimed", 1)
    StorageUtil.SetIntValue(original, "MMEExtensions.ChestPool.Resolved", 1)
    original.Disable()
    proxy.Enable()
    MMELog.MasterDiagnostic("[MME Mimic Placement] placed | original=" + original + " | proxy=" + proxy + " | locked=" + proxy.IsLocked())
    Return True
EndFunction

Bool Function CanStart(ObjectReference proxy, Actor opener) Global
    ObjectReference original = StorageUtil.GetFormValue(proxy, "MME.Mimic.Original") as ObjectReference
    If original == None || opener == None || proxy.IsLocked()
        Return False
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableChestEventPool", 1) != 1 || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonMimic", 1) != 1 || !MMEAlertsController.IsExtensionsEnabled() || !MMEExtensionsNative.IsSafeMimicChest(original, MMEDevQuickStart.Enabled(), JsonUtil.GetIntValue("/MMEAlerts/Settings", "enablePapyrusTrace", 0) == 1)
        Return False
    EndIf
    Float nextAllowed = StorageUtil.GetFloatValue(None, "MMEExtensions.ChestArmor.NextAllowedGameDay", -1.0)
    Float drinkNext = StorageUtil.GetFloatValue(None, "MMEExtensions.ChestDrink.NextAllowedGameDay", -1.0)
    If drinkNext > nextAllowed
        nextAllowed = drinkNext
    EndIf
    Return Utility.GetCurrentGameTime() >= nextAllowed && !proxy.IsDisabled()
EndFunction

Function Accepted(ObjectReference proxy, Actor opener) Global
    Float cooldown = JsonUtil.GetFloatValue("/MMEAlerts/Settings", "chestArmorTrapCooldownHours", 4.0)
    If cooldown < 0.0
        cooldown = 0.0
    ElseIf cooldown > 24.0
        cooldown = 24.0
    EndIf
    StorageUtil.SetFloatValue(None, "MMEExtensions.ChestArmor.NextAllowedGameDay", Utility.GetCurrentGameTime() + cooldown / 24.0)
    If opener == Game.GetPlayer() && !MMEExtensionsAPI.IsMilkMaid(opener) && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableChestPoolFirstBonus", 1) == 1
        StorageUtil.SetIntValue(opener, "MMEExtensions.ChestPool.FirstUsed", 1)
    EndIf
EndFunction

ObjectReference Function Restore(ObjectReference proxy) Global
    ObjectReference original = StorageUtil.GetFormValue(proxy, "MME.Mimic.Original") as ObjectReference
    If original == None
        Return None
    EndIf
    ; Only unlocking is propagated; inventory and reference identity never changed.
    If !proxy.IsLocked()
        original.Lock(False)
    EndIf
    proxy.Disable()
    original.Enable()
    StorageUtil.FormListRemove(None, "MME.Mimic.Proxies", proxy, True)
    StorageUtil.UnsetFormValue(proxy, "MME.Mimic.Original")
    If StorageUtil.GetFormValue(None, "MME.Mimic.BonusReserved") == original
        StorageUtil.UnsetFormValue(None, "MME.Mimic.BonusReserved")
    EndIf
    proxy.Delete()
    MMELog.MasterDiagnostic("[MME Mimic Placement] restored | original=" + original + " | locked=" + original.IsLocked())
    Return original
EndFunction

Function RestoreAll() Global
    JsonUtil.SetIntValue("/MMEAlerts/Settings", "enableDungeonMimic", 0)
    ; Deferred until the active encounter has released movement ownership.
    If StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active") != None
        StorageUtil.SetIntValue(None, "MME.Mimic.RestorePending", 1)
        Return
    EndIf
    Int i = StorageUtil.FormListCount(None, "MME.Mimic.Proxies") - 1
    While i >= 0
        ObjectReference proxy = StorageUtil.FormListGet(None, "MME.Mimic.Proxies", i) as ObjectReference
        If proxy != None
            Restore(proxy)
        EndIf
        i -= 1
    EndWhile
    StorageUtil.UnsetIntValue(None, "MME.Mimic.RestorePending")
EndFunction

Bool Function IsClaimed(String identity) Global
    ObjectReference chest = MMEChestEventPool.ResolveChest(identity)
    Return chest != None && StorageUtil.GetIntValue(chest, "MME.Mimic.Claimed", 0) == 1
EndFunction
