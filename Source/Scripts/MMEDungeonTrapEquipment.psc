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

Int Function Strip(Actor target, String owner, Int kind = 2) Global
    If target == None || target.IsDead()
        Trace(target, "strip skipped | missing or dead actor")
        Return 0
    EndIf
    If !MMEAnimationSafety.Owns(target, owner)
        Trace(target, "strip skipped | encounter ownership lost")
        Return 0
    EndIf
    If !MMEDungeonTrapReactions.EffectEnabled(kind, "Stripping")
        Trace(target, "strip skipped | stripping disabled")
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
                reason = "item count is not one"
                Trace(target, "inventory count=" + target.GetItemCount(item) + " | item=" + item)
            EndIf
            If reason == "" && Current(target, owner)
                ; Save before removal so interruption/load recovery can restore the item.
                StorageUtil.FormListAdd(target, Root() + "Removed", item, False)
                target.UnequipItem(item, False, True)
                If target.IsEquipped(item)
                    ; NPC outfits can update after UnequipItem returns. Restore reconciles what is actually worn.
                    Trace(target, "unequip pending | retained for restore | item=" + item)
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
    If target == None
        Return
    EndIf
    String savedOwner = StorageUtil.GetStringValue(target, Root() + "Owner", "")
    If savedOwner == "" && StorageUtil.FormListHas(None, Root() + "Actors", target) && StorageUtil.FormListCount(target, Root() + "Removed") > 0
        ; Old co-saves can retain the exact item list but lose its owner string.
        ; Only recover an orphan when the actor has no active animation owner.
        If MMEAnimationSafety.GetOwner(target) != ""
            Return
        EndIf
        owner = "WardrobeRecovery"
        savedOwner = owner
        StorageUtil.SetStringValue(target, Root() + "Owner", owner)
        Trace(target, "adopted saved wardrobe | items=" + StorageUtil.FormListCount(target, Root() + "Removed"))
    EndIf
    If owner == "" || savedOwner != owner
        Trace(target, "restore skipped | missing or different wardrobe owner | caller=" + owner)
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
            If reason == "wardrobe retry"
                ; SKSE can equip an NPC outfit entry that vanilla EquipItem declined.
                target.EquipItemEx(item, 0, False, False)
            Else
                target.EquipItem(item, False, True)
            EndIf
            If target.IsEquipped(item)
                StorageUtil.FormListRemoveAt(target, Root() + "Removed", index)
                Trace(target, "restored | item=" + item)
            Else
                ; The initial readback can lag the outfit change. Keep the ledger for recovery.
                Trace(target, "equip requested | awaiting readback | item=" + item)
            EndIf
        EndIf
        index -= 1
    EndWhile
    If StorageUtil.FormListCount(target, Root() + "Removed") == 0
        StorageUtil.UnsetStringValue(target, Root() + "Owner")
        StorageUtil.UnsetIntValue(target, Root() + "Epoch")
        StorageUtil.FormListRemove(None, Root() + "Actors", target, True)
    EndIf
    If reason != "wardrobe retry" && StorageUtil.FormListCount(target, Root() + "Removed") > 0
        QueueRetry(target)
    EndIf
    Trace(target, "restore finished | reason=" + reason + " | pending=" + StorageUtil.FormListCount(target, Root() + "Removed"))
EndFunction

Function Recover() Global
    If StorageUtil.FormListCount(None, Root() + "RetryActors") > 0
        StorageUtil.SetFloatValue(None, Root() + "RetryDue", Utility.GetCurrentRealTime() + 2.0)
    EndIf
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

; Only actors with unresolved pieces enter this short queue. The controller
; supplies the clock, so a retry never holds up the trap's final cleanup.
Function QueueRetry(Actor target) Global
    If StorageUtil.FormListHas(None, Root() + "RetryActors", target)
        Return
    EndIf
    StorageUtil.SetIntValue(target, Root() + "Retries", 0)
    StorageUtil.FormListAdd(None, Root() + "RetryActors", target, False)
    StorageUtil.SetFloatValue(None, Root() + "RetryDue", Utility.GetCurrentRealTime() + 2.0)
    MMEAlertsController controller = Game.GetFormFromFile(0x800, "MMEAlert.esp") as MMEAlertsController
    If controller
        controller.ScheduleNextUpdate()
    EndIf
EndFunction

Float Function RetryDeadline() Global
    Return StorageUtil.GetFloatValue(None, Root() + "RetryDue", 0.0)
EndFunction

Function TickRetries() Global
    Float due = RetryDeadline()
    If due <= 0.0 || Utility.GetCurrentRealTime() < due
        Return
    EndIf
    StorageUtil.SetFloatValue(None, Root() + "RetryDue", Utility.GetCurrentRealTime() + 2.0)
    Int i = StorageUtil.FormListCount(None, Root() + "RetryActors")
    While i > 0
        i -= 1
        Actor target = StorageUtil.FormListGet(None, Root() + "RetryActors", i) as Actor
        If target
            String owner = StorageUtil.GetStringValue(target, Root() + "Owner", "")
            Int tries = StorageUtil.AdjustIntValue(target, Root() + "Retries", 1)
            If owner != "" && !MMEAnimationSafety.Owns(target, owner)
                Restore(target, owner, "wardrobe retry")
            EndIf
            If StorageUtil.FormListCount(target, Root() + "Removed") == 0 || tries >= 3
                If tries >= 3 && StorageUtil.FormListCount(target, Root() + "Removed") > 0
                    Alarm(target, "wardrobe retry limit | remaining=" + StorageUtil.FormListCount(target, Root() + "Removed") + " | item=" + StorageUtil.FormListGet(target, Root() + "Removed", 0))
                EndIf
                StorageUtil.FormListRemove(None, Root() + "RetryActors", target, True)
                StorageUtil.UnsetIntValue(target, Root() + "Retries")
            EndIf
        Else
            StorageUtil.FormListRemoveAt(None, Root() + "RetryActors", i)
        EndIf
    EndWhile
    If StorageUtil.FormListCount(None, Root() + "RetryActors") == 0
        StorageUtil.UnsetFloatValue(None, Root() + "RetryDue")
    EndIf
EndFunction
