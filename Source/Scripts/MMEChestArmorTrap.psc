Scriptname MMEChestArmorTrap Hidden

String Function GetC5Catalog() Global
    Return "/MMEAlerts/TimedArmor_C5Kev"
EndFunction

String Function MoraPlugin() Global
    If Game.IsPluginInstalled("C5Kev's HM Priestess Armor Legenday 3BA NT.esp")
        Return "C5Kev's HM Priestess Armor Legenday 3BA NT.esp"
    EndIf
    If Game.IsPluginInstalled("C5Kev's Herme Mora Priestess Armor Legenday 3BA.esl")
        Return "C5Kev's Herme Mora Priestess Armor Legenday 3BA.esl"
    EndIf
    If Game.IsPluginInstalled("C5Kev's Herme Mora Priestess Armor Legenday 3BA.esp")
        Return "C5Kev's Herme Mora Priestess Armor Legenday 3BA.esp"
    EndIf
    Return ""
EndFunction

String Function GetMoraCatalog() Global
    Return "/MMEAlerts/TimedArmor_Mora"
EndFunction

; Runs only on chest activation; opener shares the activated chest's loaded cell.
; Location.IsChild is called on the root, with the current location as argument.
Bool Function IsMoraRegion(Actor opener) Global
    If opener == None || Game.GetModByName("Dragonborn.esm") == 255
        Return False
    EndIf
    Location here = opener.GetCurrentLocation()
    Location solstheim = Game.GetFormFromFile(0x016E2A, "Dragonborn.esm") as Location
    Location apocrypha = Game.GetFormFromFile(0x016E2B, "Dragonborn.esm") as Location
    If here != None
        If here == solstheim || here == apocrypha
            Return True
        EndIf
        If (solstheim != None && solstheim.IsChild(here)) || (apocrypha != None && apocrypha.IsChild(here))
            Return True
        EndIf
    EndIf
    WorldSpace island = Game.GetFormFromFile(0x000800, "Dragonborn.esm") as WorldSpace
    Return island != None && opener.GetWorldSpace() == island
EndFunction

String Function GetDwemerCatalog() Global
    Return "/MMEAlerts/TimedArmor_Dwemer"
EndFunction

String Function GetTrapArmorKey() Global
    Return "MMEExtensions.ChestArmor.PendingArmor"
EndFunction

String Function GetTrapTimeKey() Global
    Return "MMEExtensions.ChestArmor.PendingTime"
EndFunction

Function MarkTrapEquip(Actor target, Armor targetArmor) Global
    If target == None || targetArmor == None
        Return
    EndIf
    StorageUtil.SetFormValue(target, GetTrapArmorKey(), targetArmor)
    StorageUtil.SetFloatValue(target, GetTrapTimeKey(), Utility.GetCurrentRealTime())
    Trace("trap origin marked | actor=" + GetActorName(target) + " | armor=" + targetArmor.GetName())
EndFunction

Bool Function IsTrapEquipPending(Actor target, Armor targetArmor) Global
    If target == None || targetArmor == None || StorageUtil.GetFormValue(target, GetTrapArmorKey(), None) != targetArmor
        Return False
    EndIf
    Float markedAt = StorageUtil.GetFloatValue(target, GetTrapTimeKey(), -30.0)
    Float now = Utility.GetCurrentRealTime()
    If markedAt > now || now - markedAt > 30.0
        ClearTrapEquip(target, "stale marker")
        Return False
    EndIf
    Return True
EndFunction

Function ClearTrapEquip(Actor target, String reason = "consumed") Global
    If target == None
        Return
    EndIf
    StorageUtil.UnsetFormValue(target, GetTrapArmorKey())
    StorageUtil.UnsetFloatValue(target, GetTrapTimeKey())
    Trace("trap origin cleared | actor=" + GetActorName(target) + " | reason=" + reason)
EndFunction

; Return 1 only after an armor is equipped and synchronously locked. A zero
; lets the controller continue to conversion and milk-drink outcomes.
Int Function HandleActivation(Actor opener, String chestIdentity, Bool inDwemerRuin) Global
    Return HandleActivationInternal(opener, chestIdentity, inDwemerRuin, False, None)
EndFunction

Int Function HandlePoolActivation(Actor opener, String chestIdentity, Bool inDwemerRuin, Actor target) Global
    Return HandleActivationInternal(opener, chestIdentity, inDwemerRuin, True, target)
EndFunction

Int Function HandleActivationInternal(Actor opener, String chestIdentity, Bool inDwemerRuin, Bool poolSelected, Actor poolTarget, String[] results = None) Global
    String settings = "/MMEAlerts/Settings"
    If !MMEAlertsController.IsExtensionsEnabled() || JsonUtil.GetIntValue(settings, "enableChestArmorTrap", 1) != 1
        If results
            results[0] = "disabled"
        EndIf
        Return 0
    EndIf
    If opener == None || chestIdentity == ""
        Alarm("malformed activation: opener or chest identity missing")
        If results
            results[0] = "invalid activation"
        EndIf
        Return 0
    EndIf
    Float nowGame = Utility.GetCurrentGameTime()
    Float nextAllowed = StorageUtil.GetFloatValue(None, "MMEExtensions.ChestArmor.NextAllowedGameDay", -1.0)
    If !poolSelected && nextAllowed > nowGame
        Trace("cooldown active | chest=" + chestIdentity + " | remaining hours=" + ((nextAllowed - nowGame) * 24.0))
        If results
            results[0] = "cooldown"
        EndIf
        Return 0
    EndIf
    Actor target = poolTarget
    If target == None
        target = MMEChestTrapTargets.SelectTarget(opener, 1)
    EndIf
    If target == None
        Trace("no eligible nearby allied female | chest=" + chestIdentity)
        If results
            results[0] = "no eligible target"
        EndIf
        Return 0
    EndIf

    Armor selected = None
    Bool inMoraRegion = IsMoraRegion(opener)
    Trace("region | Solstheim/Apocrypha=" + inMoraRegion + " | Dwemer=" + inDwemerRuin)
    If inMoraRegion && JsonUtil.GetIntValue(settings, "enableMoraArmorChestTrap", 1) == 1
        Int moraChance = ClampChance(JsonUtil.GetIntValue(settings, "moraRegionArmorTrapChance", 25))
        Bool moraPassed = True
        If !poolSelected
            moraPassed = MMETrapChance.Roll(moraChance, target, "boss Mora armor", chestIdentity)
        EndIf
        Trace("Mora regional roll | chance=" + moraChance + " | passed=" + moraPassed)
        If moraPassed
            Int available = CountCandidates(GetMoraCatalog(), False)
            If available > 0
                selected = GetCandidate(GetMoraCatalog(), Utility.RandomInt(0, available - 1), False)
            EndIf
        EndIf
    EndIf
    If selected == None && inDwemerRuin
        Int ruinChance = ClampChance(JsonUtil.GetIntValue(settings, "dwemerRuinArmorTrapChance", 25))
        Bool ruinPassed = True
        If !poolSelected
            ruinPassed = MMETrapChance.Roll(ruinChance, target, "boss Dwemer armor", chestIdentity)
        EndIf
        Trace("Dwemer ruin roll | chance=" + ruinChance + " | passed=" + ruinPassed)
        If ruinPassed
            selected = SelectCandidate(True, False)
        EndIf
    EndIf
    If selected == None
        Int generalChance = ClampChance(JsonUtil.GetIntValue(settings, "chestArmorTrapChance", 5))
        Bool generalPassed = True
        If !poolSelected
            generalPassed = MMETrapChance.Roll(generalChance, target, "boss general armor", chestIdentity)
        EndIf
        Trace("general roll | chance=" + generalChance + " | passed=" + generalPassed)
        If !generalPassed
            If results
                results[0] = "missed roll"
            EndIf
            Return 0
        EndIf
        Bool allowDwemer = inDwemerRuin || JsonUtil.GetIntValue(settings, "enableDwemerArmorOutsideRuins", 0) == 1
        selected = SelectCandidate(False, allowDwemer)
        ; Regional Mora is never rolled a second time in the general fallback.
        If !inMoraRegion && JsonUtil.GetIntValue(settings, "enableMoraArmorChestTrap", 1) == 1 && JsonUtil.GetIntValue(settings, "enableMoraArmorOutsideRegion", 0) == 1
            Int moraCount = CountCandidates(GetMoraCatalog(), False)
            Int otherCount = CountCandidates(GetC5Catalog(), False)
            If allowDwemer
                otherCount += CountCandidates(GetDwemerCatalog(), True)
            EndIf
            If moraCount > 0 && Utility.RandomInt(0, moraCount + otherCount - 1) < moraCount
                selected = GetCandidate(GetMoraCatalog(), Utility.RandomInt(0, moraCount - 1), False)
            EndIf
        EndIf
    EndIf
    If selected == None
        Trace("roll succeeded but no installed eligible armor candidate | chest=" + chestIdentity)
        If results
            results[0] = "no eligible armor installed"
        EndIf
        Return 0
    EndIf

    Int armorClass = GetCatalogClass(selected)
    If armorClass < 2 || armorClass > 4
        Alarm("selected armor has invalid class | armor=" + selected.GetName() + " | class=" + armorClass)
        If results
            results[0] = "invalid armor class"
        EndIf
        Return 0
    EndIf
    EnsureCustomClassification(selected, armorClass)
    If target.GetItemCount(selected) <= 0
        target.AddItem(selected, 1, True)
    EndIf
    MarkTrapEquip(target, selected)
    ; SelectTarget already enforces the nearby-allies toggle. Every selected
    ; wearer therefore receives the same timed trap; disabling that toggle
    ; keeps armor traps player-only and prevents new NPC locks.
    Bool locked = MMETimedArmorLock.TryLock(target, selected, -1.0, "Treasure Chest Trap")
    If !locked || !target.IsEquipped(selected) || !MMETimedArmorLock.IsLocked(target)
        ClearTrapEquip(target, "equip/lock failed")
        Alarm("equip/lock failed | actor=" + GetActorName(target) + " | armor=" + selected.GetName())
        If results
            results[0] = "equip or lock failed"
        EndIf
        Return 0
    EndIf
    Float cooldown = JsonUtil.GetFloatValue(settings, "chestArmorTrapCooldownHours", 4.0)
    If cooldown < 0.0
        cooldown = 0.0
    ElseIf cooldown > 24.0
        cooldown = 24.0
    EndIf
    StorageUtil.SetFloatValue(None, "MMEExtensions.ChestArmor.NextAllowedGameDay", nowGame + (cooldown / 24.0))
    Trace("complete | chest=" + chestIdentity + " | actor=" + GetActorName(target) + " | armor=" + selected.GetName() + " | class=" + armorClass + " | cooldown hours=" + cooldown)
    If results
        results[0] = "equipped and locked"
    EndIf
    Return 1
EndFunction

Int Function ClampChance(Int value) Global
    If value < 0
        Return 0
    ElseIf value > 100
        Return 100
    EndIf
    Return value
EndFunction

Armor Function SelectCandidate(Bool dwemerOnly, Bool includeDwemer) Global
    Int c5Count = 0
    If !dwemerOnly
        c5Count = CountCandidates(GetC5Catalog(), False)
    EndIf
    Int dwemerCount = 0
    If dwemerOnly || includeDwemer
        dwemerCount = CountCandidates(GetDwemerCatalog(), True)
    EndIf
    Int total = c5Count + dwemerCount
    Trace("candidate pool | dwemerOnly=" + dwemerOnly + " | C5=" + c5Count + " | Dwemer=" + dwemerCount)
    If total <= 0
        Return None
    EndIf
    Int pick = Utility.RandomInt(0, total - 1)
    If pick < c5Count
        Return GetCandidate(GetC5Catalog(), pick, False)
    EndIf
    Return GetCandidate(GetDwemerCatalog(), pick - c5Count, True)
EndFunction

Int Function CountCandidates(String catalog, Bool requireDwemer) Global
    If !JsonUtil.JsonExists(catalog) || !JsonUtil.IsGood(catalog)
        Return 0
    EndIf
    String[] entries = JsonUtil.PathStringElements(catalog, ".trap_armor_forms")
    Int count = 0
    Int index = 0
    While index < entries.Length
        If ResolveEntry(entries[index], requireDwemer) != None
            count += 1
        EndIf
        index += 1
    EndWhile
    Return count
EndFunction

Armor Function GetCandidate(String catalog, Int wanted, Bool requireDwemer) Global
    String[] entries = JsonUtil.PathStringElements(catalog, ".trap_armor_forms")
    Int found = 0
    Int index = 0
    While index < entries.Length
        Armor candidate = ResolveEntry(entries[index], requireDwemer)
        If candidate != None
            If found == wanted
                Return candidate
            EndIf
            found += 1
        EndIf
        index += 1
    EndWhile
    Return None
EndFunction

Armor Function ResolveEntry(String entry, Bool requireDwemer) Global
    String[] parts = StringUtil.Split(entry, "|")
    If parts.Length < 3 || parts[0] == "" || parts[1] == ""
        Alarm("malformed installed armor catalog entry | " + entry)
        Return None
    EndIf
    Int armorClass = parts[2] as Int
    If parts.Length >= 4 && parts[3] == "Mora cuirass"
        If parts[0] != MoraPlugin() || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMoraArmorChestTrap", 1) != 1
            Return None
        EndIf
    ElseIf !Game.IsPluginInstalled(parts[0])
        Return None
    EndIf
    If (requireDwemer && armorClass != 4) || (!requireDwemer && (armorClass < 2 || armorClass > 3))
        Return None
    EndIf
    If !IsArmorClassEnabled(armorClass)
        Return None
    EndIf
    Armor targetArmor = Game.GetFormFromFile(parts[1] as Int, parts[0]) as Armor
    If targetArmor == None
        If Game.GetModByName(parts[0]) != 255
            Alarm("installed catalog armor could not resolve | " + entry)
        EndIf
        Return None
    EndIf
    If Math.LogicalAnd(targetArmor.GetSlotMask(), Armor.GetMaskForSlot(32)) == 0
        Alarm("installed trap armor is not slot 32 | " + entry)
        Return None
    EndIf
    Return targetArmor
EndFunction

Bool Function IsArmorClassEnabled(Int armorClass) Global
    String settings = "/MMEAlerts/Settings"
    If armorClass == 2
        Return JsonUtil.GetIntValue(settings, "enableLivingArmorChestTrap", 1) == 1
    ElseIf armorClass == 3
        Return JsonUtil.GetIntValue(settings, "enableParasiteArmorChestTrap", 1) == 1
    ElseIf armorClass == 4
        Return JsonUtil.GetIntValue(settings, "enableDwemerArmorChestTrap", 1) == 1
    EndIf
    Return False
EndFunction

Int Function GetCatalogClass(Armor targetArmor) Global
    Int result = FindClass(GetMoraCatalog(), targetArmor)
    If result == 0
        result = FindClass(GetC5Catalog(), targetArmor)
    EndIf
    If result == 0
        result = FindClass(GetDwemerCatalog(), targetArmor)
    EndIf
    Return result
EndFunction

Int Function FindClass(String catalog, Armor targetArmor) Global
    String[] entries = JsonUtil.PathStringElements(catalog, ".trap_armor_forms")
    Int index = 0
    While index < entries.Length
        String[] parts = StringUtil.Split(entries[index], "|")
        If parts.Length >= 3 && Game.IsPluginInstalled(parts[0]) && Game.GetFormFromFile(parts[1] as Int, parts[0]) == targetArmor
            Return parts[2] as Int
        EndIf
        index += 1
    EndWhile
    Return 0
EndFunction

Function EnsureCustomClassification(Armor targetArmor, Int armorClass) Global
    If MMECustomArmorRegistry.ClassifyCustomArmor(targetArmor) == armorClass
        Return
    EndIf
    ; Provider entries are registered by matching their exact resolved form.
    RegisterMatchingEntry(GetMoraCatalog(), targetArmor, armorClass)
    RegisterMatchingEntry(GetC5Catalog(), targetArmor, armorClass)
    RegisterMatchingEntry(GetDwemerCatalog(), targetArmor, armorClass)
EndFunction

Function RegisterMatchingEntry(String catalog, Armor targetArmor, Int armorClass) Global
    String[] entries = JsonUtil.PathStringElements(catalog, ".trap_armor_forms")
    Int index = 0
    While index < entries.Length
        String[] parts = StringUtil.Split(entries[index], "|")
        If parts.Length >= 3 && Game.IsPluginInstalled(parts[0]) && Game.GetFormFromFile(parts[1] as Int, parts[0]) == targetArmor
            MMECustomArmorRegistry.RegisterArmor(parts[0], parts[1] as Int, armorClass)
            Return
        EndIf
        index += 1
    EndWhile
EndFunction

String Function GetActorName(Actor target) Global
    Return MMEForcedMilkDrink.GetActorName(target)
EndFunction

Function Trace(String detail) Global
    MMELog.MasterDiagnostic("[MME Extensions Chest Armor] " + detail)
EndFunction

Function Alarm(String detail) Global
    MMELog.Alarm("[MME Extensions Chest Armor] FAILURE: " + detail)
EndFunction
