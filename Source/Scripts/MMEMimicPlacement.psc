Scriptname MMEMimicPlacement Hidden

; Save-persistent original/proxy pairs. Original inventory is never moved.
Bool Function WinsRoll(Int roll, Int chance) Global
    Return roll >= 1 && roll <= chance
EndFunction

Function Scan(Cell area) Global
    MMEMimicAlerts.Visit(area)
    String settings = "/MMEAlerts/Settings"
    If (!MMEChestEventPool.ChestEnabled(False) && !MMEChestEventPool.ChestEnabled(True)) || area == None || !MMEChestEventPool.ResourcesAvailable() || !MMEAlertsController.IsExtensionsEnabled() || JsonUtil.GetIntValue(settings, "enableDungeonMimic", 1) != 1
        Return
    EndIf
    If ExternalEnabled("oshit-mimics", "O Skyrim Has Insane Traps.esp")
        MMEOSHITMimics.Scan(area)
        Return
    EndIf
    If ExternalEnabled("omnoms-mimics", "GR_MimicPlacer.esp")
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
            Bool reviewed = chest.GetKey() == None && MMEExtensionsNative.IsSafeMimicChest(chest, developer, False)
            Bool ordinary = !reviewed && JsonUtil.GetIntValue(settings, "includeOrdinaryChests", 1) == 1 && chest.GetKey() == None && MMEExtensionsNative.IsOrdinaryMimicChest(chest, False)
            If (reviewed || ordinary) && MMEChestEventPool.ScopeAllows(chest)
                Bool bonus = reviewed && MMEChestTrapTargets.PlayerEnabled() && JsonUtil.GetIntValue(settings, "enableChestPoolFirstBonus", 1) == 1 && !MMEExtensionsAPI.IsMilkMaid(Game.GetPlayer()) && StorageUtil.GetIntValue(Game.GetPlayer(), "MMEExtensions.ChestPool.FirstUsed", 0) == 0 && StorageUtil.GetFormValue(None, "MME.Mimic.BonusReserved") == None
                Int chance = JsonUtil.GetIntValue(settings, "dungeonMimicChance", 50)
                If (reviewed && developer) || bonus
                    chance = 100
                EndIf
                Int roll = Utility.RandomInt(1, 100)
                StorageUtil.SetIntValue(chest, "MME.Mimic.Rolled", 1)
                MMELog.MasterDiagnostic("[MME Mimic Placement] roll | chest=" + chest + " | chance=" + chance + " | roll=" + roll + " | bonus=" + bonus)
                If WinsRoll(roll, chance)
                    ; This exact developer reference is deliberately locked once for the lockpick test.
                    If developer && chest == Game.GetFormFromFile(0x0C89C5, "Skyrim.esm")
                        chest.SetLockLevel(25)
                        chest.Lock(True)
                    EndIf
                    Bool placed
                    If ordinary
                        placed = PlaceExternal(chest, "Ordinary", None)
                    Else
                        placed = Place(chest)
                    EndIf
                    If placed && bonus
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
    Return PlaceExternal(original, "", None)
EndFunction

Bool Function ExternalEnabled(String config, String plugin) Global
    Return Game.IsPluginInstalled(plugin) && JsonUtil.GetIntValue("/MMEAlerts/" + config, "installed", 0) == 1
EndFunction

Bool Function CanReplace() Global
    Return MMEAlertsController.IsExtensionsEnabled() && MMEChestEventPool.ResourcesAvailable() && (MMEChestEventPool.ChestEnabled(False) || MMEChestEventPool.ChestEnabled(True)) && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonMimic", 1) == 1
EndFunction

Bool Function ChooseExternal(ObjectReference original, String source) Global
    If StorageUtil.GetIntValue(original, "MME.Mimic.ExternalRoll", 0) != 0
        Return False
    EndIf
    ; Cell-load and restore callbacks can arrive on different Papyrus stacks.
    If StorageUtil.AdjustIntValue(original, "MME.Mimic.ExternalRoll", 1) != 1
        Return False
    EndIf
    Int chance = JsonUtil.GetIntValue("/MMEAlerts/Settings", "externalMimicShare", 50)
    Int roll = Utility.RandomInt(1, 100)
    MMELog.MasterDiagnostic("[MME Mimic Compatibility] selection | source=" + source + " | original=" + original + " | chance=" + chance + " | roll=" + roll)
    Return roll <= chance
EndFunction

Bool Function TryOmnoms(ObjectReference original) Global
    If original == None || original.IsDisabled() || original.GetKey() || !CanReplace()
        Return False
    EndIf
    If !MMEExtensionsNative.IsSafeMimicChest(original, False, JsonUtil.GetIntValue("/MMEAlerts/Settings", "enablePapyrusTrace", 0) == 1)
        Return False
    EndIf
    If ChooseExternal(original, "OMNOMS")
        Return PlaceExternal(original, "OMNOMS", None)
    EndIf
    Return False
EndFunction

ObjectReference Function NearestOmnoms(Float radius) Global
    Actor player = Game.GetPlayer()
    ObjectReference nearest
    Int i = StorageUtil.FormListCount(None, "MME.Mimic.Proxies")
    While i > 0
        i -= 1
        ObjectReference proxy = StorageUtil.FormListGet(None, "MME.Mimic.Proxies", i) as ObjectReference
        If proxy && !proxy.IsDisabled() && proxy.GetParentCell() == player.GetParentCell() && StorageUtil.GetStringValue(proxy, "MME.Mimic.Source") == "OMNOMS"
            Float distance = player.GetDistance(proxy)
            If distance <= radius
                radius = distance
                nearest = proxy
            EndIf
        EndIf
    EndWhile
    Return nearest
EndFunction

Function RestoreOmnoms() Global
    Int i = StorageUtil.FormListCount(None, "MME.Mimic.Proxies")
    While i > 0
        i -= 1
        ObjectReference proxy = StorageUtil.FormListGet(None, "MME.Mimic.Proxies", i) as ObjectReference
        If proxy && StorageUtil.GetStringValue(proxy, "MME.Mimic.Source") == "OMNOMS" && proxy != StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active")
            Restore(proxy)
        EndIf
    EndWhile
EndFunction

Bool Function PlaceExternal(ObjectReference original, String source, ObjectReference linkedBox) Global
    Return CreateProxy(original, source, linkedBox, True) != None
EndFunction

ObjectReference Function CreateProxy(ObjectReference original, String source, ObjectReference linkedBox, Bool roomWarning) Global
    If !original || !MMEChestEventPool.ScopeAllows(original)
        Return None
    EndIf
    If StorageUtil.AdjustIntValue(original, "MME.Mimic.Placing", 1) != 1
        Return None
    EndIf
    ObjectReference result = FinishPlacement(original, source, linkedBox, roomWarning)
    StorageUtil.UnsetIntValue(original, "MME.Mimic.Placing")
    Return result
EndFunction

ObjectReference Function FinishPlacement(ObjectReference original, String source, ObjectReference linkedBox, Bool roomWarning) Global
    Form base = Game.GetFormFromFile(0x803, "MME Dungeon Surprises.esp")
    If base == None || original == None || original.IsDisabled()
        Return None
    EndIf
    ; Spawn disabled: capture the original before anything can activate the proxy.
    ObjectReference proxy = original.PlaceAtMe(base, 1, True, True)
    If proxy == None
        MMELog.Alarm("[MME Mimic Placement] placement failed | chest=" + original)
        Return None
    EndIf
    StorageUtil.SetFormValue(proxy, "MME.Mimic.Original", original)
    StorageUtil.FormListAdd(None, "MME.Mimic.Proxies", proxy, False)
    If source != ""
        StorageUtil.SetStringValue(proxy, "MME.Mimic.Source", source)
    EndIf
    If linkedBox
        StorageUtil.SetFormValue(proxy, "MME.Mimic.Trigger", linkedBox)
        linkedBox.Disable()
    EndIf
    proxy.RemoveAllItems(None, False, True)
    proxy.MoveTo(original)
    proxy.SetAngle(0.0, 0.0, original.GetAngleZ())
    proxy.SetScale(original.GetScale())
    proxy.SetLockLevel(original.GetLockLevel())
    proxy.Lock(original.IsLocked())
    original.Disable()
    If !original.IsDisabled() || (linkedBox && !linkedBox.IsDisabled())
        MMELog.Alarm("[MME Mimic Placement] unable to disable original trap | source=" + source + " | original=" + original)
        Restore(proxy)
        Return None
    EndIf
    If source != "OSHIT"
        StorageUtil.SetIntValue(original, "MME.Mimic.Claimed", 1)
        StorageUtil.SetIntValue(original, "MMEExtensions.ChestPool.Resolved", 1)
    EndIf
    ; One inventory owner at a time. Existing saves can still have source-owned loot.
    StorageUtil.SetIntValue(proxy, "MME.Mimic.HoldsLoot", 1)
    original.RemoveAllItems(proxy, True, False)
    MMELog.MasterDiagnostic("[MME Mimic Placement] loot moved | original=" + original + " | proxy stacks=" + proxy.GetNumItems())
    proxy.Enable()
    If roomWarning
        MMEMimicAlerts.Placed(proxy)
    EndIf
    MMELog.MasterDiagnostic("[MME Mimic Placement] placed | original=" + original + " | proxy=" + proxy + " | locked=" + proxy.IsLocked())
    Return proxy
EndFunction

Bool Function CanStart(ObjectReference proxy, Actor opener) Global
    Return StartBlockReason(proxy, opener) == ""
EndFunction

String Function StartBlockReason(ObjectReference proxy, Actor opener, Bool shoutVolunteer = False) Global
    ObjectReference original = StorageUtil.GetFormValue(proxy, "MME.Mimic.Original") as ObjectReference
    If original == None
        Return "missing original chest"
    EndIf
    If opener == None
        Return "missing opener"
    EndIf
    If proxy.IsLocked()
        Return "chest locked"
    EndIf
    If !MMEChestEventPool.ScopeAllows(original)
        Return "chest scope disabled"
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonMimic", 1) != 1
        Return "mimics disabled"
    EndIf
    If !MMEAlertsController.IsExtensionsEnabled()
        Return "extensions disabled"
    EndIf
    If (StorageUtil.GetStringValue(proxy, "MME.Mimic.Source") == "Ordinary" && !MMEExtensionsNative.IsOrdinaryMimicChest(original, False))
        Return "ordinary chest safety check failed"
    EndIf
    If (StorageUtil.GetStringValue(proxy, "MME.Mimic.Source") != "Ordinary" && StorageUtil.GetStringValue(proxy, "MME.Mimic.Source") != "OSHIT" && !MMEExtensionsNative.IsSafeMimicChest(original, MMEDevQuickStart.Enabled(), JsonUtil.GetIntValue("/MMEAlerts/Settings", "enablePapyrusTrace", 0) == 1))
        Return "chest safety check failed"
    EndIf
    Float nextAllowed = StorageUtil.GetFloatValue(None, "MMEExtensions.ChestArmor.NextAllowedGameDay", -1.0)
    Float drinkNext = StorageUtil.GetFloatValue(None, "MMEExtensions.ChestDrink.NextAllowedGameDay", -1.0)
    If drinkNext > nextAllowed
        nextAllowed = drinkNext
    EndIf
    Float now = Utility.GetCurrentGameTime()
    If !shoutVolunteer && now < nextAllowed
        Return "shared trap cooldown | remaining game hours=" + ((nextAllowed - now) * 24.0)
    EndIf
    If proxy.IsDisabled()
        Return "mimic disabled"
    EndIf
    Return ""
EndFunction

Function Accepted(ObjectReference proxy, Actor opener) Global
    Float cooldown = JsonUtil.GetFloatValue("/MMEAlerts/Settings", "chestArmorTrapCooldownHours", 4.0)
    If cooldown < 0.0
        cooldown = 0.0
    ElseIf cooldown > 24.0
        cooldown = 24.0
    EndIf
    StorageUtil.SetFloatValue(None, "MMEExtensions.ChestArmor.NextAllowedGameDay", Utility.GetCurrentGameTime() + cooldown / 24.0)
    If opener == Game.GetPlayer() && MMEChestTrapTargets.PlayerEnabled() && !MMEExtensionsAPI.IsMilkMaid(opener) && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableChestPoolFirstBonus", 1) == 1
        StorageUtil.SetIntValue(opener, "MMEExtensions.ChestPool.FirstUsed", 1)
    EndIf
EndFunction

ObjectReference Function Restore(ObjectReference proxy) Global
    ObjectReference original = StorageUtil.GetFormValue(proxy, "MME.Mimic.Original") as ObjectReference
    If original == None
        Return None
    EndIf
    If StorageUtil.AdjustIntValue(proxy, "MME.Mimic.Restoring", 1) != 1
        Return None
    EndIf
    If StorageUtil.GetIntValue(proxy, "MME.Mimic.HoldsLoot") == 1
        proxy.RemoveAllItems(original, True, True)
        If proxy.GetNumItems() > 0
            StorageUtil.UnsetIntValue(proxy, "MME.Mimic.Restoring")
            MMELog.Alarm("[MME Mimic Placement] loot return incomplete | retained proxy=" + proxy)
            Return None
        EndIf
        StorageUtil.UnsetIntValue(proxy, "MME.Mimic.HoldsLoot")
        MMELog.MasterDiagnostic("[MME Mimic Placement] remaining loot returned | original=" + original + " | stacks=" + original.GetNumItems())
    EndIf
    If !proxy.IsLocked()
        original.Lock(False)
    EndIf
    proxy.Disable()
    original.Enable()
    ObjectReference linkedBox = StorageUtil.GetFormValue(proxy, "MME.Mimic.Trigger") as ObjectReference
    If linkedBox
        linkedBox.Enable()
        StorageUtil.UnsetFormValue(proxy, "MME.Mimic.Trigger")
    EndIf
    StorageUtil.UnsetStringValue(proxy, "MME.Mimic.Source")
    StorageUtil.FormListRemove(None, "MME.Mimic.Proxies", proxy, True)
    StorageUtil.UnsetFormValue(proxy, "MME.Mimic.Original")
    If StorageUtil.GetFormValue(None, "MME.Mimic.BonusReserved") == original
        StorageUtil.UnsetFormValue(None, "MME.Mimic.BonusReserved")
    EndIf
    proxy.Delete()
    StorageUtil.UnsetIntValue(proxy, "MME.Mimic.Restoring")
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
