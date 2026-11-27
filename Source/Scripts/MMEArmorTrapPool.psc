Scriptname MMEArmorTrapPool Hidden

; 0 living addon, 1 parasite addon, 2 Dwemer addon, 3 Mora addon;
; 4/5/6 living/parasite/Dwemer hidden attachments.
Bool Function Enabled(Int outcome, Actor center, Bool dwemer) Global
    String settings = "/MMEAlerts/Settings"
    If outcome >= 4
        Return JsonUtil.GetIntValue(settings, "enableHiddenArmorTraps", 1) == 1 && JsonUtil.GetIntValue(settings, "enableHiddenArmorTrap" + outcome, 1) == 1
    ElseIf outcome == 0
        Return JsonUtil.GetIntValue(settings, "enableLivingArmorChestTrap", 1) == 1
    ElseIf outcome == 1
        Return JsonUtil.GetIntValue(settings, "enableParasiteArmorChestTrap", 1) == 1
    ElseIf outcome == 2
        Return JsonUtil.GetIntValue(settings, "enableDwemerArmorChestTrap", 1) == 1 && (dwemer || JsonUtil.GetIntValue(settings, "enableDwemerArmorOutsideRuins", 0) == 1)
    EndIf
    Return JsonUtil.GetIntValue(settings, "enableMoraArmorChestTrap", 1) == 1 && (MMEChestArmorTrap.IsMoraRegion(center) || JsonUtil.GetIntValue(settings, "enableMoraArmorOutsideRegion", 0) == 1)
EndFunction

String Function Catalog(Int outcome) Global
    If outcome == 2
        Return MMEChestArmorTrap.GetDwemerCatalog()
    ElseIf outcome == 3
        Return MMEChestArmorTrap.GetMoraCatalog()
    EndIf
    Return MMEChestArmorTrap.GetC5Catalog()
EndFunction

Armor Function Resolve(String entry, Int outcome) Global
    String[] parts = StringUtil.Split(entry, "|")
    Int wanted = outcome + 2
    If outcome == 3
        wanted = 2
    EndIf
    If parts.Length < 3 || parts[2] as Int != wanted
        Return None
    EndIf
    If outcome == 3 && parts[0] != MMEChestArmorTrap.MoraPlugin()
        Return None
    EndIf
    If !Game.IsPluginInstalled(parts[0])
        Return None
    EndIf
    Armor item = Game.GetFormFromFile(parts[1] as Int, parts[0]) as Armor
    If item != None && Math.LogicalAnd(item.GetSlotMask(), Armor.GetMaskForSlot(32)) != 0
        Return item
    EndIf
    Return None
EndFunction

Armor[] Function Pieces(Int outcome) Global
    Armor[] items = new Armor[128]
    String[] entries = JsonUtil.PathStringElements(Catalog(outcome), ".trap_armor_forms")
    Int i = 0
    Int count = 0
    While i < entries.Length && count < 128
        Armor item = Resolve(entries[i], outcome)
        If item != None && items.Find(item) < 0
            items[count] = item
            count += 1
        EndIf
        i += 1
    EndWhile
    Return items
EndFunction

Actor Function Target(Actor center, Int outcome) Global
    Int mode = 1
    If outcome >= 4
        mode = 10 + outcome
    EndIf
    Return MMEChestTrapTargets.SelectTarget(center, mode)
EndFunction

Bool Function Available(Actor center, Bool dwemer) Global
    Int i = 0
    While i < 7
        If Enabled(i, center, dwemer)
            Bool resource = i >= 4
            If !resource
                Armor[] candidates = Pieces(i)
                resource = candidates[0] != None
            EndIf
            If resource && Target(center, i) != None
                Return True
            EndIf
        EndIf
        i += 1
    EndWhile
    Return False
EndFunction

Actor[] Function Prepare(Actor center, Bool dwemer, Bool playerOnly = False, Int first = 0, Int end = 7) Global
    Int[] outcomes = new Int[7]
    Actor[] actors = new Actor[7]
    Int count = 0
    Int i = first
    Bool regional = False
    While i < end
        If Enabled(i, center, dwemer)
            Bool resource = i >= 4
            If !resource
                Armor[] options = Pieces(i)
                resource = options[0] != None
            EndIf
            Actor targetActor = None
            If resource
                If playerOnly
                    Int mode = 1
                    If i >= 4
                        mode = 10 + i
                    EndIf
                    If MMEChestTrapTargets.IsEligible(Game.GetPlayer(), center, mode)
                        targetActor = Game.GetPlayer()
                    EndIf
                Else
                    targetActor = Target(center, i)
                EndIf
            EndIf
            Bool preferred = False
            If first == 0 && end == 4
                preferred = (i == 2 && dwemer && JsonUtil.GetIntValue("/MMEAlerts/Settings", "preferDwemerInRuins", 1) == 1) || (i == 3 && MMEChestArmorTrap.IsMoraRegion(center) && JsonUtil.GetIntValue("/MMEAlerts/Settings", "preferMoraInRegion", 1) == 1)
            EndIf
            If targetActor != None && preferred && !regional
                count = 0
                regional = True
            EndIf
            If targetActor != None && (!regional || preferred)
                outcomes[count] = i
                actors[count] = targetActor
                count += 1
            EndIf
            MMELog.MasterDiagnostic("[MME Armor Pool] eligibility | outcome=" + i + " | resource=" + resource + " | actor=" + targetActor)
        EndIf
        i += 1
    EndWhile
    Actor[] prepared = new Actor[7]
    If count > 0
        Int selected = Utility.RandomInt(0, count - 1)
        prepared[outcomes[selected]] = actors[selected]
    EndIf
    Return prepared
EndFunction

Actor Function PreparedActor(Actor[] prepared) Global
    If prepared.Length != 7
        Return None
    EndIf
    Int i = 0
    While i < 7
        If prepared[i] != None
            Return prepared[i]
        EndIf
        i += 1
    EndWhile
    Return None
EndFunction

; Keep the public wrapper; the normal pool uses the retained preparation directly.
Bool Function Dispatch(Actor center, String identity, Bool dwemer, Bool playerOnly = False) Global
    Actor[] prepared = Prepare(center, dwemer, playerOnly)
    Return DispatchPrepared(center, identity, dwemer, prepared)
EndFunction

Bool Function DispatchPrepared(Actor center, String identity, Bool dwemer, Actor[] prepared) Global
    If prepared.Length != 7
        PreparationAlarm("malformed prepared outcome", identity)
        Return False
    EndIf
    Int outcome = -1
    Int i = 0
    While i < 7
        If prepared[i] != None
            If outcome >= 0
                PreparationAlarm("multiple prepared victims", identity)
                Return False
            EndIf
            outcome = i
        EndIf
        i += 1
    EndWhile
    If outcome < 0
        Return False
    EndIf
    Actor wearer = prepared[outcome]
    Int mode = 1
    If outcome >= 4
        mode = 10 + outcome
    EndIf
    If !Enabled(outcome, center, dwemer) || !MMEChestTrapTargets.IsEligible(wearer, center, mode)
        MMELog.MasterDiagnostic("[MME Armor Pool] prepared victim no longer eligible | actor=" + wearer + " | chest=" + identity)
        Return False
    EndIf
    MMELog.MasterDiagnostic("[MME Armor Pool] selected | chest=" + identity + " | outcome=" + outcome + " | actor=" + wearer)
    If outcome >= 4
        Return MMEChestAttachmentTrap.Apply(wearer, outcome - 2, identity)
    EndIf
    Armor[] variants = Pieces(outcome)
    Int count = 0
    While count < variants.Length && variants[count] != None
        count += 1
    EndWhile
    If count == 0 || !MMEChestTrapTargets.IsEligible(wearer, center, 1)
        Return False
    EndIf
    Armor item = variants[Utility.RandomInt(0, count - 1)]
    MMEChestArmorTrap.EnsureCustomClassification(item, MMEChestArmorTrap.GetCatalogClass(item))
    If wearer.GetItemCount(item) == 0
        wearer.AddItem(item, 1, True)
    EndIf
    MMEChestArmorTrap.MarkTrapEquip(wearer, item)
    If !MMETimedArmorLock.TryLock(wearer, item, -1.0, "Balanced Chest Armor")
        MMEChestArmorTrap.ClearTrapEquip(wearer, "equip/lock failed")
        Return False
    EndIf
    MMEChestAttachmentTrap.RegisterTrapWearer(wearer)
    Return True
EndFunction

Function PreparationAlarm(String reason, String identity) Global
    Int epoch = MMEExtensionsNative.GetMovementSlapSession()
    String alarmKey = "MME.TrapChance.PreparationAlarm." + reason
    If StorageUtil.GetIntValue(None, alarmKey, -1) != epoch
        MMELog.Alarm("[MME Armor Pool] FAILURE: " + reason + " | chest=" + identity)
        StorageUtil.SetIntValue(None, alarmKey, epoch)
    EndIf
EndFunction
