Scriptname MMEChestEventPool Hidden

; Normal chests only. Existing boss dispatch and public outcome APIs stay intact.
Function HandleActivation(Actor opener, String identity, Bool dwemer) Global
    String settings = "/MMEAlerts/Settings"
    If !MMEAlertsController.IsExtensionsEnabled() || JsonUtil.GetIntValue(settings, "enableChestEventPool", 1) != 1
        Return
    EndIf
    ObjectReference chest = ResolveChest(identity)
    If chest == None || opener == None
        MMELog.Alarm("[MME Chest Pool] invalid activation | actor=" + opener + " | chest=" + identity)
        Return
    EndIf
    String resolved = "MMEExtensions.ChestPool.Resolved"
    If StorageUtil.GetIntValue(chest, resolved, 0) == 1
        Return
    EndIf
    ; Recognize the current legacy conversion key without deleting boss history.
    If StorageUtil.GetIntValue(None, "MMEExtensions.DungeonChest.Resolved." + identity, 0) == 1
        StorageUtil.SetIntValue(chest, resolved, 1)
        Return
    EndIf
    Float now = Utility.GetCurrentRealTime()
    If StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active") != None
        Trace("skip | creature surprise still active")
        Return
    EndIf
    Float pending = StorageUtil.GetFloatValue(None, "MMEExtensions.ChestPool.Pending", -1.0)
    If pending >= 0.0 && now >= pending && now - pending < 45.0
        Trace("skip | pending encounter | chest=" + identity)
        Return
    EndIf
    Float gameNow = Utility.GetCurrentGameTime()
    Float nextAllowed = StorageUtil.GetFloatValue(None, "MMEExtensions.ChestArmor.NextAllowedGameDay", -1.0)
    Float drinkNext = StorageUtil.GetFloatValue(None, "MMEExtensions.ChestDrink.NextAllowedGameDay", -1.0)
    If drinkNext > nextAllowed
        nextAllowed = drinkNext
    EndIf
    If nextAllowed > gameNow
        Trace("skip | shared cooldown | chest=" + identity)
        Return
    EndIf
    StorageUtil.SetFloatValue(None, "MMEExtensions.ChestPool.Pending", now)
    Int token = StorageUtil.AdjustIntValue(None, "MMEExtensions.ChestPool.Token", 1)
    Int epoch = MMEExtensionsNative.GetMovementSlapSession()
    Bool testMimic = IsTestChest(chest)
    Bool bonus = JsonUtil.GetIntValue(settings, "enableChestPoolFirstBonus", 1) == 1 && !MMEExtensionsAPI.IsMilkMaid(Game.GetPlayer()) && StorageUtil.GetIntValue(Game.GetPlayer(), "MMEExtensions.ChestPool.FirstUsed", 0) == 0 && MMEChestTrapTargets.IsEligible(Game.GetPlayer(), opener, 3, 1500.0)
    Actor[] targets = new Actor[4]
    targets[0] = MMEChestTrapTargets.SelectTarget(opener, 1, 1500.0)
    targets[1] = MMEChestTrapTargets.SelectTarget(opener, 2, 1500.0)
    If targets[1] == None && JsonUtil.GetIntValue(settings, "milkMaidCurseSurgePercent", 50) > 0
        targets[1] = MMEChestTrapTargets.SelectTarget(opener, 4, 1500.0)
    EndIf
    If targets[1] != None && !HasCapacity(targets[1]) && JsonUtil.GetIntValue(settings, "milkMaidCurseSurgePercent", 50) > 0
        targets[1] = MMEChestTrapTargets.SelectTarget(opener, 4, 1500.0)
    EndIf
    targets[2] = MMEChestTrapTargets.SelectTarget(opener, 3, 1500.0)
    targets[3] = targets[2]
    ; A first-time player bonus must not be redirected to a nearby ally.
    If bonus
        Int i = 0
        While i < 4
            Int mode = 3
            If i == 0
                mode = 1
            ElseIf i == 1
                mode = 2
            EndIf
            If MMEChestTrapTargets.IsEligible(Game.GetPlayer(), opener, mode, 1500.0)
                targets[i] = Game.GetPlayer()
            Else
                targets[i] = None
            EndIf
            i += 1
        EndWhile
    EndIf
    Int[] categories = new Int[4]
    Int count = 0
    If JsonUtil.GetIntValue(settings, "enableChestArmorTrap", 1) == 1 && MMEArmorTrapPool.Available(opener, dwemer)
        categories[count] = 0
        count += 1
    EndIf
    If targets[1] != None && JsonUtil.GetIntValue(settings, "enableMilkMaidCurseTrap", 1) == 1 && JsonUtil.GetIntValue(settings, "enableRegularChestMilkMaid", 1) == 1 && HasCapacity(targets[1])
        categories[count] = 1
        count += 1
    EndIf
    If targets[2] != None && JsonUtil.GetIntValue(settings, "enableChestMilkTrap", 1) == 1 && MMEChestMilkTrap.SelectExoticMilk() != None
        categories[count] = 2
        count += 1
    EndIf
    If targets[3] != None && JsonUtil.GetIntValue(settings, "enableDungeonWorm", 1) == 1 && ResourcesAvailable() && WormChestAllowed(chest)
        categories[count] = 3
        count += 1
    EndIf
    Bool success = False
    Int selected = -1
    ; Mimics are prepared on cell load, never spawned from an opening roll.
    If count > 0
        Int chance = JsonUtil.GetIntValue(settings, "chestEventPoolChance", 10)
        If chance < 0
            chance = 0
        ElseIf chance > 100
            chance = 100
        EndIf
        selected = categories[Utility.RandomInt(0, count - 1)]
        Actor[] preparedArmor = new Actor[7]
        If selected == 0
            preparedArmor = MMEArmorTrapPool.Prepare(opener, dwemer, bonus)
            targets[0] = MMEArmorTrapPool.PreparedActor(preparedArmor)
        EndIf
        Trace("selected before roll | chest=" + identity + " | category=" + selected + " | actor=" + targets[selected] + " | eligible=" + count)
        If targets[selected] != None && MMETrapChance.Roll(chance, targets[selected], "normal chest pool", identity, bonus)
            Int mode = 3
            If selected == 0
                mode = 1
            ElseIf selected == 1
                mode = 2
                If MMEExtensionsAPI.IsMilkMaid(targets[selected])
                    mode = 4
                EndIf
            EndIf
            If selected != 0 && !MMEChestTrapTargets.IsEligible(targets[selected], opener, mode, 1500.0)
                Trace("skip | eligibility changed before handoff")
                success = False
            ElseIf selected == 0
                success = MMEArmorTrapPool.DispatchPrepared(opener, identity, dwemer, preparedArmor)
            ElseIf selected == 1
                success = MMEDungeonChestConversion.HandlePoolActivation(opener, identity, targets[1]) == 1
            ElseIf selected == 2
                success = MMEChestMilkTrap.HandlePoolActivation(opener, identity, targets[2])
            ElseIf selected == 3
                success = StartCreature(chest, targets[3], 1)
            EndIf
        ElseIf targets[selected] != None
            StorageUtil.SetIntValue(chest, resolved, 1)
        EndIf
    EndIf
    If token != StorageUtil.GetIntValue(None, "MMEExtensions.ChestPool.Token", 0) || epoch != MMEExtensionsNative.GetMovementSlapSession()
        Trace("skip | stale admission discarded")
        Return
    EndIf
    If success
        StorageUtil.SetIntValue(chest, resolved, 1)
        Float cooldown = JsonUtil.GetFloatValue(settings, "chestArmorTrapCooldownHours", 4.0)
        If cooldown < 0.0
            cooldown = 0.0
        ElseIf cooldown > 24.0
            cooldown = 24.0
        EndIf
        StorageUtil.SetFloatValue(None, "MMEExtensions.ChestArmor.NextAllowedGameDay", Utility.GetCurrentGameTime() + cooldown / 24.0)
        If bonus && selected < 4
            StorageUtil.SetIntValue(Game.GetPlayer(), "MMEExtensions.ChestPool.FirstUsed", 1)
        EndIf
    EndIf
    StorageUtil.UnsetFloatValue(None, "MMEExtensions.ChestPool.Pending")
    Trace("result | chest=" + identity + " | category=" + selected + " | success=" + success + " | one-shot=" + StorageUtil.GetIntValue(chest, resolved, 0))
EndFunction

Bool Function HasCapacity(Actor target) Global
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milk == None
        Return False
    EndIf
    ; Never compare an Actor[] to None: CK emits an invalid None-to-array cast.
    ; OG's typed property length is the safe readiness/physical capacity check.
    If milk.MilkMaid.Length < 1
        Return False
    EndIf
    If MMEExtensionsAPI.IsMilkMaid(target) || target == Game.GetPlayer()
        Return True
    EndIf
    ; Never resize, evict, or add new auto-conversion behavior.
    If milk.MilkMaid.Find(None, 1) < 0
        Return False
    EndIf
    Int occupied = 0
    Int i = 1
    While i < milk.MilkMaid.Length
        If milk.MilkMaid[i] != None
            occupied += 1
        EndIf
        i += 1
    EndWhile
    Return occupied < milk.Milklvl0fix()
EndFunction

Bool Function ArmorAvailable(Actor opener, Bool dwemer) Global
    If MMEChestArmorTrap.CountCandidates(MMEChestArmorTrap.GetC5Catalog(), False) > 0
        Return True
    EndIf
    If dwemer || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDwemerArmorOutsideRuins", 0) == 1
        If MMEChestArmorTrap.CountCandidates(MMEChestArmorTrap.GetDwemerCatalog(), True) > 0
            Return True
        EndIf
    EndIf
    Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMoraArmorChestTrap", 1) == 1 && (MMEChestArmorTrap.IsMoraRegion(opener) || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMoraArmorOutsideRegion", 0) == 1) && MMEChestArmorTrap.CountCandidates(MMEChestArmorTrap.GetMoraCatalog(), False) > 0
EndFunction

Bool Function ResourcesAvailable() Global
    Return Game.GetModByName("MME Dungeon Surprises.esp") != 255
EndFunction

Bool Function IsTestChest(ObjectReference chest) Global
    If !MMEDevQuickStart.Enabled() || !ResourcesAvailable()
        Return False
    EndIf
    FormList tests = Game.GetFormFromFile(0x802, "MME Dungeon Surprises.esp") as FormList
    Return tests != None && tests.HasForm(chest)
EndFunction

Bool Function StartCreature(ObjectReference chest, Actor target, Int kind) Global
    If kind == 1 && !WormChestAllowed(chest)
        Return False
    EndIf
    Int localID = 0x800
    If kind == 2
        localID = 0x801
    EndIf
    Form baseObject = Game.GetFormFromFile(localID, "MME Dungeon Surprises.esp")
    If baseObject == None
        MMELog.Alarm("[MME Chest Pool] resource missing | actor=" + target + " | kind=" + kind)
        Return False
    EndIf
    ObjectReference spawned = chest.PlaceAtMe(baseObject, 1, False, False)
    MMEDungeonSurprise prop = spawned as MMEDungeonSurprise
    If prop == None
        If spawned != None
            spawned.DisableNoWait()
            spawned.Delete()
        EndIf
        MMELog.Alarm("[MME Chest Pool] prop creation failed | actor=" + target + " | kind=" + kind)
        Return False
    EndIf
    ; Original chest stays intact and remains the only loot container.
    If kind == 2
        prop.MoveTo(chest)
    Else
        prop.MoveTo(target)
    EndIf
    Return prop.Begin(target, kind)
EndFunction

ObjectReference Function ResolveChest(String identity) Global
    Int split = StringUtil.Find(identity, ":")
    If split < 0 || StringUtil.GetLength(identity) - split - 1 != 8
        Return None
    EndIf
    String digits = "0123456789abcdefABCDEF"
    Int value = 0
    Int i = split + 1
    While i < StringUtil.GetLength(identity)
        Int digit = StringUtil.Find(digits, StringUtil.GetNthChar(identity, i))
        If digit < 0
            Return None
        EndIf
        If digit >= 16
            digit -= 6
        EndIf
        value = Math.LeftShift(value, 4) + digit
        i += 1
    EndWhile
    ; Dynamic references have no durable placed-chest identity.
    If Math.RightShift(value, 24) == 255
        Return None
    EndIf
    Return Game.GetFormEx(value) as ObjectReference
EndFunction

Function Trace(String detail) Global
    MMELog.MasterDiagnostic("[MME Chest Pool] " + detail)
EndFunction

Bool Function IsCompatibleMimicChest(ObjectReference chest) Global
    If chest == None || chest.GetBaseObject() == None
        Return False
    EndIf
    String model = chest.GetBaseObject().GetWorldModelPath()
    Return model == "Clutter\\Ruins\\Ruins_LargeChest.nif"
EndFunction

Bool Function WormChestAllowed(ObjectReference chest) Global
    If chest == None || chest.GetKey() != None
        Return False
    EndIf
    Bool quick = MMEDevQuickStart.Enabled() || JsonUtil.GetIntValue("/MMEAlerts/QuickStart", "enabled", 0) == 1
    String reason = MMEExtensionsNative.GetWormChestBlockReason(chest, quick, False)
    If reason != ""
        Trace("worm skipped | chest=" + chest + " | reason=" + reason)
    EndIf
    Return reason == ""
EndFunction
