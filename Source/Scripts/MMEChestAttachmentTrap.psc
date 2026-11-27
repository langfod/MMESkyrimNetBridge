Scriptname MMEChestAttachmentTrap Hidden

Bool Function IsEligible(Actor target) Global
    If target == None || MMETimedArmorLock.IsLocked(target)
        Return False
    EndIf
    Armor item = target.GetWornForm(Armor.GetMaskForSlot(32)) as Armor
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If item == None || milk == None || item.GetEnchantment() != None || MMEItemAttachments.GetClassFast(target, item) > 0
        Return False
    EndIf
    If MMEAnimationSafety.GetStartBlockReason(target, milk, False) != "" || MMEArmorScript.GetMMEArmorProtectionReason(milk, item, "hidden chest trap", target) != ""
        Return False
    EndIf
    ; Prime a bounded, exact worn-item snapshot; native commit rechecks enchantment.
    String ticket = MMEItemAttachments.Identity(target, item)
    Return MMEExtensionsNative.IsWornAttachmentTrapEligible(target, item)
EndFunction

Bool Function Apply(Actor target, Int armorClass, String chestIdentity) Global
    If armorClass < 2 || armorClass > 4 || !IsEligible(target)
        Return False
    EndIf
    Int epoch = MMEExtensionsNative.GetMovementSlapSession()
    Armor item = target.GetWornForm(Armor.GetMaskForSlot(32)) as Armor
    String identity = MMEItemAttachments.Capture(target, item)
    If identity == "" || !IsEligible(target)
        Return False
    EndIf
    MMELog.MasterDiagnostic("[MME Attachment Trap] entry | chest=" + chestIdentity + " | actor=" + target + " | class=" + armorClass + " | identity=" + identity)
    String result = MMEItemAttachments.Request(target, item, 8, identity, MME_Storage.getMaidLevel(target), armorClass)
    If StringUtil.Find(result, "ok|") != 0
        Return False
    EndIf
    If epoch != MMEExtensionsNative.GetMovementSlapSession()
        Return False
    EndIf
    If !MMETimedArmorLock.TryLockItem(target, item)
        If !MMEItemAttachments.Remove(target, item, identity, armorClass)
            Alarm(target, "rollback failed after lock rejection")
        EndIf
        Return False
    EndIf
    Bool wasMaid = MMEExtensionsAPI.IsMilkMaid(target)
    RegisterTrapWearer(target)
    Bool milkEffects = MMEExtensionsAPI.IsMilkMaid(target)
    If milkEffects
        MMECustomArmorRegistry.HandleCustomArmorEquipped(target, item)
    EndIf
    MMELog.MasterDiagnostic("[MME Attachment Trap] committed | actor=" + target + " | serial=" + MMETimedArmorLock.GetItemTag(target) + " | wasMaid=" + wasMaid + " | milkEffects=" + milkEffects)
    Present(target, armorClass, milkEffects)
    Return True
EndFunction

Function RegisterTrapWearer(Actor target) Global
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Bool wasMaid = MMEExtensionsAPI.IsMilkMaid(target)
    If !wasMaid && milk != None && !(target == Game.GetPlayer() && milk.PlayerCantBeMilkmaid) && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapConversion", 1) == 1 && MMEChestEventPool.HasCapacity(target)
        milk.AssignSlotMaid(target)
    EndIf
EndFunction

Function Present(Actor target, Int armorClass, Bool milkEffects) Global
    String storyPool = "living_attachment"
    String fallback = "{ActorName}'s cuirass acquires a warm, clingy lining. The chest has supplied a wardrobe companion with terrible boundaries."
    String eventText = target.GetDisplayName() + " acquires hidden living tendrils beneath her armor, an unexpectedly affectionate fitting."
    If armorClass == 3
        storyPool = "parasite_attachment"
        fallback = "A hungry little stowaway settles beneath {ActorName}'s armor. Apparently, the treasure chest thought her outfit needed company."
        eventText = target.GetDisplayName() + " acquires hidden parasitic tendrils beneath her armor, a clingy new wardrobe companion."
    ElseIf armorClass == 4
        storyPool = "dwemer_attachment"
        fallback = "Concealed Dwemer fittings click into place beneath {ActorName}'s cuirass. Impressive engineering; questionable manners."
        eventText = target.GetDisplayName() + " acquires hidden Dwemer milking fittings beneath her armor. The machinery settles snugly into place."
    EndIf
    String owner = "HiddenArmorTrap"
    Bool animation = MMEReactionAnimation.StartPresentationKneeling(target, owner, "Hidden Armor Trap", True)
    If animation
        If MMEDungeonTrapReactions.EffectEnabled(3, "Stories")
            MMEStoryPopup.ShowRandomStoryPopup(target, "/MMEAlerts/ArmorIntroductionStories", storyPool, fallback, "Hidden Armor Trap")
        EndIf
        MMEReactionSounds.PlayPresentationHighMoan(target, "Hidden Armor Trap")
    EndIf
    MMEAlertsSkyrimNet.PublishHiddenArmorTrap(target, eventText)
    MMEAlertsSkyrimNet.NarrateDungeonTrap(target, "Narrator: " + eventText + " Give one brief reaction. Do not claim milk extraction or a new conversion.", False, 3)
    MMEReactionAnimation.Finish(target, animation, owner, 10.0, "Hidden Armor Trap", True)
    MMELog.MasterDiagnostic("[MME Attachment Trap] cleanup | actor=" + target + " | animation=" + animation + " | milkEffects=" + milkEffects)
EndFunction

Function Alarm(Actor target, String reason) Global
    Int epoch = MMEExtensionsNative.GetMovementSlapSession()
    If StorageUtil.GetIntValue(target, "MME.AttachmentTrap.Alarm", -1) != epoch
        StorageUtil.SetIntValue(target, "MME.AttachmentTrap.Alarm", epoch)
        MMELog.Alarm("[MME Attachment Trap] failure | actor=" + target + " | " + reason)
    EndIf
EndFunction
