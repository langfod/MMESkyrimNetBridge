Scriptname MMEDungeonTrapEquipment Hidden

; One bounded transaction per encounter. No framework scene, polling, item transfer or global keyword edits.
String Function Root() Global
    Return "MME.DungeonEquipment."
EndFunction

Function Trace(Actor target, String detail) Global
    MMELog.MasterDiagnostic("[MME Dungeon Equipment] actor=" + target + " | " + detail)
EndFunction

Function Alarm(Actor target, String detail) Global
    String alarmKey = Root() + "Alarm"
    Int epoch = MMEExtensionsNative.GetMovementSlapSession()
    If StorageUtil.GetIntValue(target, alarmKey, -1) != epoch
        StorageUtil.SetIntValue(target, alarmKey, epoch)
        MMELog.Alarm("[MME Dungeon Equipment] operation=equipment transaction | actor=" + target + " | reason=" + detail)
    EndIf
EndFunction

Bool Function Current(Actor target, String owner) Global
    Return target != None && owner != "" && MMEAnimationSafety.Owns(target, owner) && StorageUtil.GetStringValue(target, Root() + "Owner", "") == owner && StorageUtil.GetIntValue(target, Root() + "Epoch", -1) == MMEExtensionsNative.GetMovementSlapSession()
EndFunction

Int Function Strip(Actor target, String owner) Global
    If target == None || target.IsDead() || !MMEAnimationSafety.Owns(target, owner) || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapStripping", 1) != 1
        Return 0
    EndIf
    If StorageUtil.FormListCount(target, Root() + "Removed") > 0
        Trace(target, "strip skipped | previous wardrobe restoration pending")
        Return 0
    EndIf
    StorageUtil.SetStringValue(target, Root() + "Owner", owner)
    StorageUtil.SetIntValue(target, Root() + "Epoch", MMEExtensionsNative.GetMovementSlapSession())
    StorageUtil.FormListAdd(None, Root() + "Actors", target, False)
    Armor[] seen = new Armor[32]
    Int total = 0
    Int count = 0
    Int slot = 30
    While slot <= 61 && Current(target, owner)
        Armor item = target.GetWornForm(Armor.GetMaskForSlot(slot)) as Armor
        If item != None && seen.Find(item) < 0
            seen[count] = item
            count += 1
            String reason = MMEArmorScript.GetDungeonStripBlockReason(target, item)
            ; Base-form APIs cannot restore an exact copy once identical-base copies coexist.
            If reason == "" && target.GetItemCount(item) != 1
                reason = "ambiguous item copies"
            EndIf
            If reason == "" && Current(target, owner)
                ; Save before removal so interruption/load recovery can restore the item.
                StorageUtil.FormListAdd(target, Root() + "Removed", item, False)
                target.UnequipItem(item, False, True)
                If target.IsEquipped(item)
                    StorageUtil.FormListRemove(target, Root() + "Removed", item, True)
                    Trace(target, "removal declined | item=" + item)
                Else
                    total += 1
                    Trace(target, "removed | item=" + item)
                EndIf
            Else
                If StringUtil.Find(reason, "unavailable") >= 0
                    Alarm(target, "strip prerequisite | " + reason)
                EndIf
                Trace(target, "protected/skipped | item=" + item + " | reason=" + reason)
            EndIf
        EndIf
        slot += 1
    EndWhile
    Trace(target, "strip finished | removed=" + total + " | owner=" + owner)
    Return total
EndFunction

Bool Function HasConflict(Actor target, Armor item) Global
    Int mask = item.GetSlotMask()
    Int slot = 30
    While slot <= 61
        Int bit = Armor.GetMaskForSlot(slot)
        If Math.LogicalAnd(mask, bit) != 0
            Form worn = target.GetWornForm(bit)
            If worn != None && worn != item
                Return True
            EndIf
        EndIf
        slot += 1
    EndWhile
    Return False
EndFunction

Function Restore(Actor target, String owner, String reason = "encounter ended") Global
    If target == None || owner == "" || StorageUtil.GetStringValue(target, Root() + "Owner", "") != owner
        Return
    EndIf
    If target.IsDead()
        StorageUtil.FormListClear(target, Root() + "Removed")
        StorageUtil.UnsetStringValue(target, Root() + "Owner")
        StorageUtil.UnsetIntValue(target, Root() + "Epoch")
        StorageUtil.FormListRemove(None, Root() + "Actors", target, True)
        Trace(target, "ledger closed | actor died; removed clothes remain in inventory")
        Return
    EndIf
    String currentOwner = MMEAnimationSafety.GetOwner(target)
    If currentOwner != "" && currentOwner != owner
        Trace(target, "restore deferred | newer animation owner=" + currentOwner)
        Return
    EndIf
    If MMEOStimIntegration.IsActorInScene(target) || MMEOStimIntegration.IsActorInSexLab(target) || StorageUtil.GetIntValue(target, "MMEAlerts.IsMilking", 0) == 1
        Trace(target, "restore deferred | another framework scene is active")
        Return
    EndIf
    If !target.Is3DLoaded() || target.IsDisabled()
        Trace(target, "restore deferred | actor unavailable")
        Return
    EndIf
    Int index = StorageUtil.FormListCount(target, Root() + "Removed") - 1
    While index >= 0
        Armor item = StorageUtil.FormListGet(target, Root() + "Removed", index) as Armor
        If item == None || target.GetItemCount(item) <= 0 || target.IsEquipped(item)
            StorageUtil.FormListRemoveAt(target, Root() + "Removed", index)
        ElseIf HasConflict(target, item)
            ; A later outfit choice wins. Never displace equipment supplied during the encounter.
            Trace(target, "restore skipped | occupied slot | item=" + item)
            StorageUtil.FormListRemoveAt(target, Root() + "Removed", index)
        ElseIf target.GetItemCount(item) != 1
            Alarm(target, "exact item became ambiguous | item=" + item)
        Else
            target.EquipItem(item, False, True)
            If target.IsEquipped(item)
                StorageUtil.FormListRemoveAt(target, Root() + "Removed", index)
                Trace(target, "restored | item=" + item)
            Else
                Alarm(target, "equipment restore declined | item=" + item)
            EndIf
        EndIf
        index -= 1
    EndWhile
    If StorageUtil.FormListCount(target, Root() + "Removed") == 0
        StorageUtil.UnsetStringValue(target, Root() + "Owner")
        StorageUtil.UnsetIntValue(target, Root() + "Epoch")
        StorageUtil.FormListRemove(None, Root() + "Actors", target, True)
    EndIf
    Trace(target, "restore finished | reason=" + reason + " | pending=" + StorageUtil.FormListCount(target, Root() + "Removed"))
EndFunction

Function Recover() Global
    Int index = StorageUtil.FormListCount(None, Root() + "Actors") - 1
    While index >= 0
        Actor target = StorageUtil.FormListGet(None, Root() + "Actors", index) as Actor
        If target == None
            StorageUtil.FormListRemoveAt(None, Root() + "Actors", index)
        Else
            String owner = StorageUtil.GetStringValue(target, Root() + "Owner", "")
            If StorageUtil.GetIntValue(target, Root() + "Epoch", -1) != MMEExtensionsNative.GetMovementSlapSession() || !MMEAnimationSafety.Owns(target, owner) || !MMEAlertsController.IsExtensionsEnabled()
                Restore(target, owner, "load/disable recovery")
            EndIf
        EndIf
        index -= 1
    EndWhile
EndFunction
