Scriptname MMETimedArmorLock Hidden

; Standalone, DD-free timed protection for explicitly registered slot-32 armor.
; JSON owns reusable definitions; StorageUtil owns per-save actor state.

String Function GetSettingsFile() Global
    Return "/MMEAlerts/Settings"
EndFunction

String Function GetRuntimeRegistryFile() Global
    Return "/MMEAlerts/TimedArmorRegistry"
EndFunction

String Function GetActorListKey() Global
    Return "MMEExtensions.TimedArmor.Actors"
EndFunction

String Function GetLockedKey() Global
    Return "MMEExtensions.TimedArmor.Locked"
EndFunction

String Function GetArmorKey() Global
    Return "MMEExtensions.TimedArmor.Armor"
EndFunction

String Function GetDeadlineKey() Global
    Return "MMEExtensions.TimedArmor.Deadline"
EndFunction

String Function GetGuardKey() Global
    Return "MMEExtensions.TimedArmor.Guard"
EndFunction

String Function GetEntryKey() Global
    Return "timed_armor_forms"
EndFunction

String Function GetNotificationFile() Global
    Return "/MMEAlerts/TimedArmorNotifications"
EndFunction

Spell Function GetPlayerIndicator() Global
    Return Game.GetFormFromFile(0x00089E, "MMEAlert.esp") as Spell
EndFunction

Function Trace(String reportText) Global
    MMELog.MasterDiagnostic("[MME Extensions Timed Armor] " + reportText)
EndFunction

Function Alarm(String reportText) Global
    MMELog.Alarm("[MME Extensions Timed Armor] " + reportText)
EndFunction

String Function GetActorName(Actor target) Global
    If target == None
        Return "<missing actor>"
    EndIf
    String actorName = target.GetDisplayName()
    If actorName == ""
        actorName = target.GetLeveledActorBase().GetName()
    EndIf
    Return actorName
EndFunction

Bool Function CatalogContains(String configFile, Armor targetArmor) Global
    If targetArmor == None || !JsonUtil.JsonExists(configFile) || !JsonUtil.IsGood(configFile)
        Return False
    EndIf
    String[] entries = JsonUtil.PathStringElements(configFile, "." + GetEntryKey())
    Int index = 0
    While index < entries.Length
        String[] parts = StringUtil.Split(entries[index], "|")
        If parts.Length >= 2 && parts[0] != "" && parts[1] != "" && Game.IsPluginInstalled(parts[0])
            Armor configuredArmor = Game.GetFormFromFile(parts[1] as Int, parts[0]) as Armor
            If configuredArmor != None && configuredArmor == targetArmor
                Return True
            EndIf
        EndIf
        index += 1
    EndWhile
    Return False
EndFunction

Bool Function IsRegisteredArmor(Armor targetArmor) Global
    Return CatalogContains("/MMEAlerts/TimedArmor_Mora", targetArmor) \
        || CatalogContains("/MMEAlerts/TimedArmor_C5Kev", targetArmor) \
        || CatalogContains("/MMEAlerts/TimedArmor_Dwemer", targetArmor) \
        || CatalogContains(GetRuntimeRegistryFile(), targetArmor)
EndFunction

Int Function GetRegisteredArmorClass(Armor targetArmor) Global
    Int armorClass = GetCatalogArmorClass("/MMEAlerts/TimedArmor_Mora", targetArmor)
    If armorClass == 0
        armorClass = GetCatalogArmorClass("/MMEAlerts/TimedArmor_C5Kev", targetArmor)
    EndIf
    If armorClass == 0
        armorClass = GetCatalogArmorClass("/MMEAlerts/TimedArmor_Dwemer", targetArmor)
    EndIf
    If armorClass == 0
        armorClass = GetCatalogArmorClass(GetRuntimeRegistryFile(), targetArmor)
    EndIf
    Return armorClass
EndFunction

Int Function GetCatalogArmorClass(String configFile, Armor targetArmor) Global
    If targetArmor == None || !JsonUtil.JsonExists(configFile) || !JsonUtil.IsGood(configFile)
        Return 0
    EndIf
    String[] entries = JsonUtil.PathStringElements(configFile, "." + GetEntryKey())
    Int index = 0
    While index < entries.Length
        String[] parts = StringUtil.Split(entries[index], "|")
        If parts.Length >= 3 && parts[0] != "" && parts[1] != "" && Game.IsPluginInstalled(parts[0]) \
            && Game.GetFormFromFile(parts[1] as Int, parts[0]) == targetArmor
            Int armorClass = parts[2] as Int
            If armorClass >= 1 && armorClass <= 4
                Return armorClass
            EndIf
            Alarm("registered armor has invalid class | file=" + configFile + " | entry=" + entries[index])
            Return 0
        EndIf
        index += 1
    EndWhile
    Return 0
EndFunction

Bool Function IsSlot32Armor(Armor targetArmor) Global
    Return targetArmor != None && Math.LogicalAnd(targetArmor.GetSlotMask(), Armor.GetMaskForSlot(32)) != 0
EndFunction

Bool Function RegisterArmor(String pluginName, Int localFormID, Int armorClass) Global
    If pluginName == "" || localFormID <= 0 || armorClass < 1 || armorClass > 4
        Trace("register rejected | invalid plugin, form, or class")
        Return False
    EndIf
    Armor targetArmor = Game.GetFormFromFile(localFormID, pluginName) as Armor
    If targetArmor == None || !IsSlot32Armor(targetArmor)
        Trace("register rejected | form missing or not slot 32 | " + pluginName + ":" + localFormID)
        Return False
    EndIf
    String entry = pluginName + "|" + localFormID + "|" + armorClass + "|" + targetArmor.GetName()
    If JsonUtil.StringListFind(GetRuntimeRegistryFile(), GetEntryKey(), entry) >= 0
        Trace("register skipped | already present | " + entry)
        Return False
    EndIf
    If JsonUtil.StringListAdd(GetRuntimeRegistryFile(), GetEntryKey(), entry, False) < 0 || !JsonUtil.Save(GetRuntimeRegistryFile(), False)
        Alarm("registry save failed | " + entry)
        Return False
    EndIf
    Trace("register complete | " + entry)
    Return True
EndFunction

Bool Function UnregisterArmor(String pluginName, Int localFormID) Global
    String[] entries = JsonUtil.PathStringElements(GetRuntimeRegistryFile(), "." + GetEntryKey())
    Int index = 0
    While index < entries.Length
        String[] parts = StringUtil.Split(entries[index], "|")
        If parts.Length >= 2 && parts[0] == pluginName && (parts[1] as Int) == localFormID
            If JsonUtil.StringListRemove(GetRuntimeRegistryFile(), GetEntryKey(), entries[index], True) > 0 && JsonUtil.Save(GetRuntimeRegistryFile(), False)
                Trace("unregister complete | " + entries[index])
                Return True
            EndIf
            Alarm("unregister save failed | " + entries[index])
            Return False
        EndIf
        index += 1
    EndWhile
    Trace("unregister skipped | entry not found | " + pluginName + ":" + localFormID)
    Return False
EndFunction

Bool Function IsLocked(Actor target) Global
    Return target != None && StorageUtil.GetIntValue(target, GetLockedKey(), 0) == 1
EndFunction

Armor Function GetLockedArmor(Actor target) Global
    Return StorageUtil.GetFormValue(target, GetArmorKey(), None) as Armor
EndFunction

Float Function GetDaysRemaining(Actor target) Global
    If !IsLocked(target)
        Return 0.0
    EndIf
    Float remaining = StorageUtil.GetFloatValue(target, GetDeadlineKey(), 0.0) - Utility.GetCurrentGameTime()
    If remaining < 0.0
        Return 0.0
    EndIf
    Return remaining
EndFunction

Function RefreshPlayerIndicator(Actor target) Global
    If target != Game.GetPlayer()
        Return
    EndIf
    Spell indicator = GetPlayerIndicator()
    If indicator == None
        Alarm("player indicator spell is missing from MMEAlert.esp")
        Return
    EndIf
    If IsLocked(target)
        If !target.HasSpell(indicator)
            target.AddSpell(indicator, False)
            Trace("player Active Effects indicator restored")
        EndIf
    ElseIf target.HasSpell(indicator)
        target.RemoveSpell(indicator)
        Trace("player Active Effects indicator removed")
    EndIf
EndFunction

String Function GetItemTag(Actor target) Global
    Return MMELockProtection.ResolveItemTag(target, GetLockedArmor(target))
EndFunction

Bool Function TryLockItem(Actor target, Armor item, Float durationDays = -1.0) Global
    If target == None || item == None || IsLocked(target) || !MMEAlertsController.IsExtensionsEnabled()
        Return False
    EndIf
    String serial = MMEItemAttachments.Tag(target, item)
    If serial == ""
        Return False
    EndIf
    If durationDays < 0.0
        durationDays = JsonUtil.GetFloatValue(GetSettingsFile(), "timedArmorLockDays", 3.0)
    EndIf
    If durationDays < 0.0
        durationDays = 0.0
    ElseIf durationDays > 30.0
        durationDays = 30.0
    EndIf
    StorageUtil.SetIntValue(target, "MMEExtensions.TimedArmor.ItemLock", 1)
    StorageUtil.SetStringValue(target, "MMEExtensions.TimedArmor.ItemTag", serial)
    StorageUtil.SetIntValue(target, GetLockedKey(), 1)
    StorageUtil.SetFormValue(target, GetArmorKey(), item)
    StorageUtil.SetFloatValue(target, GetDeadlineKey(), Utility.GetCurrentGameTime() + durationDays)
    StorageUtil.FormListAdd(None, GetActorListKey(), target, False)
    If MMELockProtection.Apply(target, item) != 1
        ClearState(target)
        Return False
    EndIf
    RefreshPlayerIndicator(target)
    RefreshScheduling()
    Trace("item lock complete | actor=" + target + " | serial=" + serial + " | days=" + durationDays)
    Publish("MMEExtensions_TimedArmorLocked", target, item, durationDays, "Hidden Attachment Trap")
    Return True
EndFunction

Bool Function TryLock(Actor target, Armor targetArmor, Float durationDays = -1.0, String source = "API") Global
    If !MMEAlertsController.IsExtensionsEnabled()
        Trace("lock skipped | Extensions disabled | source=" + source)
        Return False
    EndIf
    If target == None || targetArmor == None || !IsRegisteredArmor(targetArmor) || !IsSlot32Armor(targetArmor)
        Trace("lock rejected | source=" + source + " | actor/armor invalid or unregistered")
        Return False
    EndIf
    If IsLocked(target)
        If GetLockedArmor(target) == targetArmor
            MMELockProtection.EnsureActor(target)
            Trace("duplicate lock ignored | actor=" + GetActorName(target) + " | armor=" + targetArmor.GetName())
        Else
            Trace("lock rejected | actor already owns another timed chest lock | actor=" + GetActorName(target))
        EndIf
        Return False
    EndIf
    If durationDays < 0.0
        durationDays = JsonUtil.GetFloatValue(GetSettingsFile(), "timedArmorLockDays", 3.0)
    EndIf
    If durationDays < 0.0
        durationDays = 0.0
    ElseIf durationDays > 30.0
        durationDays = 30.0
    EndIf
    Float deadline = Utility.GetCurrentGameTime() + durationDays
    StorageUtil.SetIntValue(target, GetLockedKey(), 1)
    StorageUtil.SetFormValue(target, GetArmorKey(), targetArmor)
    StorageUtil.SetFloatValue(target, GetDeadlineKey(), deadline)
    StorageUtil.FormListAdd(None, GetActorListKey(), target, False)
    ; Establish framework protection before a trap/API equip can start reactions.
    ; A stale request must not clear lock data belonging to a newer save/session.
    Int protectionResult = MMELockProtection.Apply(target, targetArmor)
    If protectionResult != 1
        If protectionResult != -2 && GetLockedArmor(target) == targetArmor
            ClearState(target)
        EndIf
        Return False
    EndIf
    If !MMEAlertsController.IsExtensionsEnabled() || !IsLocked(target) || GetLockedArmor(target) != targetArmor
        Return False
    EndIf
    ; Do not use abPreventRemoval here. Skyrim owns its generic rejection text
    ; and emits no unequip event when it blocks the attempt. The native equip
    ; sink instead observes a real removal and this service restores the piece.
    If !target.IsEquipped(targetArmor)
        StorageUtil.SetIntValue(target, GetGuardKey(), 1)
        Int epoch = MMEExtensionsNative.GetMovementSlapSession()
        target.EquipItem(targetArmor, False, True)
        ; NPC equipment changes may arrive on a later frame. Keep the guard until confirmed.
        Int polls = 0
        ; Count unpaused time: equipment updates stop during story and inventory menus.
        While !target.IsEquipped(targetArmor) && polls < 32
            Utility.Wait(0.25)
            If epoch != MMEExtensionsNative.GetMovementSlapSession() || GetLockedArmor(target) != targetArmor
                Return False
            EndIf
            polls += 1
        EndWhile
        Trace("equip confirmation | actor=" + GetActorName(target) + " | armor=" + targetArmor.GetName() + " | polls=" + polls + " | worn=" + target.IsEquipped(targetArmor))
        StorageUtil.UnsetIntValue(target, GetGuardKey())
    EndIf
    If !target.IsEquipped(targetArmor)
        Alarm("protected equip failed | actor=" + GetActorName(target) + " | armor=" + targetArmor.GetName())
        ClearState(target)
        Return False
    EndIf
    RefreshPlayerIndicator(target)
    Int shownDays = durationDays as Int
    If durationDays > shownDays
        shownDays += 1
    EndIf
    If target == Game.GetPlayer()
        Debug.Notification(MMEFlavorText.Text("armor_lock_player", "The armor magically wraps around you. Enjoy it for the next " + shownDays + " days!", target, "days", shownDays as String))
    Else
        Debug.Notification(MMEFlavorText.Text("armor_lock_npc", GetActorName(target) + " is trapped in the armor for " + shownDays + " days!", target, "actor", GetActorName(target), "days", shownDays as String))
    EndIf
    Trace("lock complete | source=" + source + " | actor=" + GetActorName(target) + " | armor=" + targetArmor.GetName() + " | days=" + durationDays + " | deadline=" + deadline)
    Publish("MMEExtensions_TimedArmorLocked", target, targetArmor, durationDays, source)
    RefreshScheduling()
    Return True
EndFunction

Bool Function TryLockRegisteredEquip(Actor target, Armor targetArmor) Global
    If !IsRegisteredArmor(targetArmor)
        Return False
    EndIf
    If target != Game.GetPlayer()
        If !MMEChestTrapTargets.AreNearbyAlliesEnabled(1)
            Trace("automatic NPC lock bypassed by nearby-allies toggle | actor=" + GetActorName(target) + " | armor=" + targetArmor.GetName())
            Return False
        ElseIf MMEChestArmorTrap.IsTrapEquipPending(target, targetArmor)
            ; The chest transaction owns the synchronous lock. Its later native
            ; equip event must not attempt a second lock or duplicate feedback.
            Trace("automatic lock bypassed after NPC chest transaction | actor=" + GetActorName(target) + " | armor=" + targetArmor.GetName())
            Return False
        EndIf
    EndIf
    Return TryLock(target, targetArmor, -1.0, "Automatic Equip")
EndFunction

; True means ordinary unequip cleanup must be suppressed because the lock
; restored the armor. Release paths clear state before unequipping and return false.
Bool Function HandleUnequip(Actor target, Armor targetArmor) Global
    If target == None || targetArmor == None || !IsLocked(target) || GetLockedArmor(target) != targetArmor
        Return False
    EndIf
    If StorageUtil.GetIntValue(target, GetGuardKey(), 0) == 1
        Trace("unequip callback ignored inside guarded transaction | actor=" + GetActorName(target))
        Return True
    EndIf
    If GetDaysRemaining(target) <= 0.0
        Release(target, "Timer Expired")
        Return False
    EndIf
    If GetItemTag(target) != ""
        String restored = MMEItemAttachments.Request(target, targetArmor, 7, GetItemTag(target))
        If StringUtil.Find(restored, "ok|") != 0
            Alarm("exact locked item unavailable; clearing lock | actor=" + target)
            ClearState(target)
            Return False
        EndIf
        Trace("exact item restored | actor=" + target)
        Return True
    EndIf
    StorageUtil.SetIntValue(target, GetGuardKey(), 1)
    If target.GetItemCount(targetArmor) <= 0
        target.AddItem(targetArmor, 1, True)
        Trace("removed locked armor restored to inventory | actor=" + GetActorName(target))
    EndIf
    target.EquipItem(targetArmor, False, True)
    StorageUtil.UnsetIntValue(target, GetGuardKey())
    If !target.IsEquipped(targetArmor)
        Alarm("premature-removal recovery failed | actor=" + GetActorName(target) + " | armor=" + targetArmor.GetName())
        Publish("MMEExtensions_TimedArmorFailed", target, targetArmor, GetDaysRemaining(target), "Reequip Failed")
    Else
        ShowUnequipResistedNotification(target)
        Trace("premature removal resisted | actor=" + GetActorName(target) + " | armor=" + targetArmor.GetName() + " | days remaining=" + GetDaysRemaining(target))
        Publish("MMEExtensions_TimedArmorReequipped", target, targetArmor, GetDaysRemaining(target), "Removal Resisted")
    EndIf
    Return True
EndFunction

Function ShowUnequipResistedNotification(Actor target) Global
    String configFile = GetNotificationFile()
    String poolName = "unequip_resisted"
    String selected = MMELocalization.Text("The armor gives you a teasing squeeze and refuses to let go.")
    String[] personal = MMENarrationOverrides.PersonalPool(configFile, poolName, target)
    If personal.Length > 0
        selected = personal[Utility.RandomInt(0, personal.Length - 1)]
    ElseIf JsonUtil.JsonExists(configFile) && JsonUtil.IsGood(configFile)
        Int count = JsonUtil.StringListCount(configFile, poolName)
        If count > 0
            selected = JsonUtil.StringListGet(configFile, poolName, Utility.RandomInt(0, count - 1))
        EndIf
    Else
        Alarm("unequip notification JSON is missing or malformed; using fallback")
    EndIf
    If selected == ""
        selected = MMELocalization.Text("The armor gives you a teasing squeeze and refuses to let go.")
    EndIf
    Debug.Notification(selected)
    Trace("playful removal rejection shown | actor=" + GetActorName(target))
EndFunction

Bool Function Release(Actor target, String source = "API") Global
    Return ReleaseInternal(target, source, True)
EndFunction

; Group services use the same exact-form release transaction without producing
; one HUD notification per companion. The caller owns the aggregate summary.
Bool Function ReleaseQuiet(Actor target, String source = "API") Global
    Return ReleaseInternal(target, source, False)
EndFunction

Bool Function ReleaseInternal(Actor target, String source, Bool showNotification) Global
    If target == None || !IsLocked(target)
        Trace("release skipped | no active lock | source=" + source)
        Return False
    EndIf
    Armor targetArmor = GetLockedArmor(target)
    Bool individualPiece = GetItemTag(target) != ""
    ClearState(target)
    If IsLocked(target)
        Return False
    EndIf
    RefreshPlayerIndicator(target)
    If !individualPiece && targetArmor != None && target.IsEquipped(targetArmor)
        target.UnequipItem(targetArmor, False, True)
    EndIf
    ; UnequipItem is asynchronous. The native event can arrive several seconds
    ; later, so an immediate IsEquipped check is not a valid failure signal.
    ; Guarded service calls use MMEArmorRemoval's scheduled verification.
    If showNotification
        Debug.Notification(MMEFlavorText.Text("armor_released", GetActorName(target) + " is released from the armor.", target, "actor", GetActorName(target)))
    EndIf
    Trace("release complete | source=" + source + " | actor=" + GetActorName(target))
    Publish("MMEExtensions_TimedArmorReleased", target, targetArmor, 0.0, source)
    RefreshScheduling()
    Return True
EndFunction

Function ClearState(Actor target) Global
    If target == None
        Return
    EndIf
    String itemSerial = GetItemTag(target)
    If itemSerial == "" && StorageUtil.GetIntValue(target, "MMEExtensions.TimedArmor.ItemLock", 0) == 1
        Int epoch = MMEExtensionsNative.GetMovementSlapSession()
        If StorageUtil.GetIntValue(target, "MMEExtensions.TimedArmor.IdentityAlarm", -1) != epoch
            StorageUtil.SetIntValue(target, "MMEExtensions.TimedArmor.IdentityAlarm", epoch)
            Alarm("exact item unlock deferred: saved identity unavailable | actor=" + target)
        EndIf
        Return
    EndIf
    If itemSerial != ""
        String result = MMEItemAttachments.Request(target, GetLockedArmor(target), 6, itemSerial)
        If StringUtil.Find(result, "error|") == 0
            Alarm("exact item unlock failed | actor=" + target + " | " + result)
            Return
        EndIf
    EndIf
    StorageUtil.UnsetStringValue(target, "MMEExtensions.TimedArmor.ItemTag")
    StorageUtil.UnsetIntValue(target, "MMEExtensions.TimedArmor.ItemLock")
    StorageUtil.UnsetIntValue(target, GetLockedKey())
    StorageUtil.UnsetFormValue(target, GetArmorKey())
    StorageUtil.UnsetFloatValue(target, GetDeadlineKey())
    StorageUtil.UnsetIntValue(target, GetGuardKey())
    StorageUtil.FormListRemove(None, GetActorListKey(), target, True)
    ; Release our actor ownership, preserving other wearers and pre-existing tags.
    MMELockProtection.Apply(target, None)
EndFunction

Float Function GetNextDeadline() Global
    Float nextDeadline = 0.0
    Int index = StorageUtil.FormListCount(None, GetActorListKey()) - 1
    While index >= 0
        Actor target = StorageUtil.FormListGet(None, GetActorListKey(), index) as Actor
        If target != None && IsLocked(target)
            Float deadline = StorageUtil.GetFloatValue(target, GetDeadlineKey(), 0.0)
            If deadline > 0.0 && (nextDeadline <= 0.0 || deadline < nextDeadline)
                nextDeadline = deadline
            EndIf
        EndIf
        index -= 1
    EndWhile
    Return nextDeadline
EndFunction

Function ResolveDue(Float now) Global
    Int index = StorageUtil.FormListCount(None, GetActorListKey()) - 1
    While index >= 0
        Actor target = StorageUtil.FormListGet(None, GetActorListKey(), index) as Actor
        If target == None
            StorageUtil.FormListRemoveAt(None, GetActorListKey(), index)
        ElseIf !IsLocked(target)
            StorageUtil.FormListRemoveAt(None, GetActorListKey(), index)
        ElseIf StorageUtil.GetFloatValue(target, GetDeadlineKey(), 0.0) <= now
            Expire(target)
        EndIf
        index -= 1
    EndWhile
EndFunction

Function Expire(Actor target) Global
    If target == None || !IsLocked(target)
        Trace("expiration skipped | no active lock")
        Return
    EndIf
    Armor targetArmor = GetLockedArmor(target)
    If GetItemTag(target) != ""
        Release(target, "Timer Expired")
        Return
    EndIf
    Int armorClass = GetRegisteredArmorClass(targetArmor)
    ; Parasite armor becomes removable at its deadline but remains on its
    ; wearer. Explicit API, vendor and MCM releases still use Release() and
    ; therefore retain their existing immediate-unequip behavior.
    If armorClass == 3
        ClearState(target)
        RefreshPlayerIndicator(target)
        Debug.Notification(MMEFlavorText.Text("parasite_satisfied", GetActorName(target) + "'s armor is satisfied and willing to release its well milked morsel!", target, "actor", GetActorName(target)))
        Trace("parasite timer expired | lock cleared; armor intentionally retained | actor=" + GetActorName(target) + " | armor=" + targetArmor.GetName() + " | equipped=" + target.IsEquipped(targetArmor))
        Publish("MMEExtensions_TimedArmorReleased", target, targetArmor, 0.0, "Timer Expired")
        RefreshScheduling()
    Else
        Release(target, "Timer Expired")
    EndIf
EndFunction

Function RecoverAfterLoad() Global
    MMEExtensionsNative.ResetLockProtection()
    Float now = Utility.GetCurrentGameTime()
    ResolveDue(now)
    Int index = StorageUtil.FormListCount(None, GetActorListKey()) - 1
    While index >= 0
        Actor target = StorageUtil.FormListGet(None, GetActorListKey(), index) as Actor
        If target != None && IsLocked(target)
            Armor targetArmor = GetLockedArmor(target)
            If targetArmor == None
                Alarm("load recovery cleared unresolved armor | actor=" + GetActorName(target))
                ClearState(target)
            Else
                Bool protected = MMELockProtection.EnsureActor(target)
                ; Reapplying with abPreventRemoval=False also converts locks
                ; created by the previous hard-lock release to the soft path.
                If protected
                    If GetItemTag(target) == ""
                        target.EquipItem(targetArmor, False, True)
                    EndIf
                    Trace("load recovery refreshed lock | actor=" + GetActorName(target) + " | armor=" + targetArmor.GetName() + " | item=" + GetItemTag(target))
                ElseIf GetItemTag(target) != ""
                    Alarm("load recovery cleared unavailable exact item | actor=" + GetActorName(target))
                    ClearState(target)
                Else
                    Trace("load recovery equip skipped | actor=" + GetActorName(target) + " | active lock protection not ready")
                EndIf
                RefreshPlayerIndicator(target)
            EndIf
        EndIf
        index -= 1
    EndWhile
    Trace("load recovery complete | active actors=" + StorageUtil.FormListCount(None, GetActorListKey()))
    RefreshScheduling()
EndFunction

Function AuditCatalog(String configFile) Global
    If !JsonUtil.JsonExists(configFile)
        Return
    EndIf
    If !JsonUtil.IsGood(configFile)
        Alarm("catalog is malformed | " + configFile)
        Return
    EndIf
    String[] entries = JsonUtil.PathStringElements(configFile, "." + GetEntryKey())
    Int index = 0
    While index < entries.Length
        String[] parts = StringUtil.Split(entries[index], "|")
        If parts.Length < 2 || parts[0] == "" || parts[1] == ""
            Alarm("malformed catalog entry | file=" + configFile + " | index=" + index)
        ElseIf Game.IsPluginInstalled(parts[0])
            Armor configuredArmor = Game.GetFormFromFile(parts[1] as Int, parts[0]) as Armor
            If configuredArmor == None || !IsSlot32Armor(configuredArmor)
                Alarm("installed catalog armor is missing or not slot 32 | " + entries[index])
            EndIf
        EndIf
        index += 1
    EndWhile
EndFunction

Function AuditCatalogs() Global
    AuditCatalog("/MMEAlerts/TimedArmor_Mora")
    AuditCatalog("/MMEAlerts/TimedArmor_C5Kev")
    AuditCatalog("/MMEAlerts/TimedArmor_Dwemer")
    AuditCatalog(GetRuntimeRegistryFile())
    Trace("catalog audit complete")
EndFunction

Function RefreshScheduling() Global
    MMEAlertsController controller = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEAlertsController
    If controller != None
        controller.RefreshTimedArmorScheduling()
    EndIf
EndFunction

Bool Function Publish(String eventName, Actor target, Armor targetArmor, Float days, String source) Global
    Int handle = ModEvent.Create(eventName)
    If handle == 0
        Return False
    EndIf
    ModEvent.PushForm(handle, target)
    ModEvent.PushForm(handle, targetArmor)
    ModEvent.PushFloat(handle, days)
    ModEvent.PushString(handle, source)
    Return ModEvent.Send(handle)
EndFunction
