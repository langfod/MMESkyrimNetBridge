Scriptname MMEChestEventPool Hidden

; Both chest types use one admission roll and one weighted eligible outcome.
Function HandleActivation(Actor opener, String identity, Bool dwemer, Bool boss = False) Global
    String settings = "/MMEAlerts/Settings"
    If !MMEAlertsController.IsExtensionsEnabled() || !ChestEnabled(boss)
        Return
    EndIf
    ObjectReference chest = ResolveChest(identity)
    If chest == None || opener == None
        MMELog.Alarm("[MME Chest Pool] invalid activation | actor=" + opener + " | chest=" + identity)
        Return
    EndIf
    String resolved = "MMEExtensions.ChestPool.Resolved"
    If StorageUtil.GetIntValue(chest, resolved, 0) == 1 || (boss && StorageUtil.GetIntValue(chest, "MME.BossExtras.Attempted", 0) == 1)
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
    Bool bonus = JsonUtil.GetIntValue(settings, "enableChestPoolFirstBonus", 1) == 1 && !MMEExtensionsAPI.IsMilkMaid(Game.GetPlayer()) && StorageUtil.GetIntValue(Game.GetPlayer(), "MMEExtensions.ChestPool.FirstUsed", 0) == 0 && MMEChestTrapTargets.IsEligible(Game.GetPlayer(), opener, 3)
    Actor[] targets = new Actor[5]
    targets[0] = MMEChestTrapTargets.SelectTarget(opener, 1)
    targets[1] = MMEChestTrapTargets.SelectTarget(opener, 2)
    If targets[1] == None && JsonUtil.GetIntValue(settings, "milkMaidCurseSurgePercent", 50) > 0
        targets[1] = MMEChestTrapTargets.SelectTarget(opener, 4)
    EndIf
    If targets[1] != None && !HasCapacity(targets[1]) && JsonUtil.GetIntValue(settings, "milkMaidCurseSurgePercent", 50) > 0
        targets[1] = MMEChestTrapTargets.SelectTarget(opener, 4)
    EndIf
    targets[2] = MMEChestTrapTargets.SelectTarget(opener, 3)
    targets[3] = MMEChestTrapTargets.SelectTarget(opener, 5)
    ; A first-time player bonus must not be redirected to a nearby ally.
    If bonus
        Int i = 0
        While i < 4
            Int mode = 3
            If i == 0
                mode = 1
            ElseIf i == 3
                mode = 5
            ElseIf i == 1
                mode = 2
            EndIf
            If MMEChestTrapTargets.IsEligible(Game.GetPlayer(), opener, mode)
                targets[i] = Game.GetPlayer()
            Else
                targets[i] = None
            EndIf
            i += 1
        EndWhile
    EndIf
    Int[] weights = MixWeights()
    Actor[] suits = new Actor[7]
    Actor[] attachments = new Actor[7]
    If JsonUtil.GetIntValue(settings, "enableChestArmorTrap", 1) == 1 && weights[0] > 0
        suits = MMEArmorTrapPool.Prepare(opener, dwemer, bonus, 0, 4)
        targets[0] = MMEArmorTrapPool.PreparedActor(suits)
    Else
        targets[0] = None
    EndIf
    If weights[4] > 0
        attachments = MMEArmorTrapPool.Prepare(opener, dwemer, bonus, 4, 7)
        targets[4] = MMEArmorTrapPool.PreparedActor(attachments)
    EndIf
    If JsonUtil.GetIntValue(settings, "enableMilkMaidCurseTrap", 1) != 1 || targets[1] == None || !HasCapacity(targets[1])
        targets[1] = None
    EndIf
    If JsonUtil.GetIntValue(settings, "enableChestMilkTrap", 1) != 1 || MMEChestMilkTrap.SelectExoticMilk() == None
        targets[2] = None
    EndIf
    If JsonUtil.GetIntValue(settings, "enableDungeonWorm", 1) != 1 || !ResourcesAvailable() || !WormChestAllowed(chest)
        targets[3] = None
    EndIf
    Int total = 0
    Int category = 0
    While category < 5
        If targets[category] != None
            total += weights[category]
        EndIf
        category += 1
    EndWhile
    Bool success = False
    Int selected = -1
    ; Mimics are prepared on cell load, never spawned from an opening roll.
    If total > 0
        Int chance = JsonUtil.GetIntValue(settings, "chestEventPoolChance", 10)
        If chance < 0
            chance = 0
        ElseIf chance > 100
            chance = 100
        EndIf
        Int ticket = Utility.RandomInt(1, total)
        selected = 0
        While selected < 4 && (targets[selected] == None || ticket > weights[selected])
            If targets[selected] != None
                ticket -= weights[selected]
            EndIf
            selected += 1
        EndWhile
        Trace("selected before roll | chest=" + identity + " | category=" + selected + " | available weight=" + total)
        If targets[selected] != None && MMETrapChance.Roll(chance, targets[selected], "chest trap mix", identity, bonus)
            Int mode = 3
            If selected == 0
                mode = 1
            ElseIf selected == 3
                mode = 5
            ElseIf selected == 1
                mode = 2
                If MMEExtensionsAPI.IsMilkMaid(targets[selected])
                    mode = 4
                EndIf
            EndIf
            If selected != 0 && selected != 4 && !MMEChestTrapTargets.IsEligible(targets[selected], opener, mode)
                Trace("skip | eligibility changed before handoff")
                success = False
            ElseIf selected == 0
                success = MMEArmorTrapPool.DispatchPrepared(opener, identity, dwemer, suits)
            ElseIf selected == 4
                success = MMEArmorTrapPool.DispatchPrepared(opener, identity, dwemer, attachments)
            ElseIf selected == 1
                success = MMEDungeonChestConversion.HandlePoolActivation(opener, identity, targets[1], boss) == 1
            ElseIf selected == 2
                success = MMEChestMilkTrap.HandlePoolActivation(opener, identity, targets[2], boss)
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
        If bonus
            StorageUtil.SetIntValue(Game.GetPlayer(), "MMEExtensions.ChestPool.FirstUsed", 1)
        EndIf
    EndIf
    StorageUtil.UnsetFloatValue(None, "MMEExtensions.ChestPool.Pending")
    Trace("result | chest=" + identity + " | category=" + selected + " | success=" + success + " | one-shot=" + StorageUtil.GetIntValue(chest, resolved, 0))
EndFunction

Int Function BossChance(Int category, String settings = "/MMEAlerts/Settings") Global
    If category == 3
        Return JsonUtil.GetIntValue(settings, "bossWormChance", 10)
    ElseIf category == 4
        Return JsonUtil.GetIntValue(settings, "bossAttachmentChance", 10)
    EndIf
    Return 0
EndFunction

; The two extra families get one opportunity per placed chest. Legacy armor,
; curse and drink retain their own settings and history. Only one effect starts.
Bool Function TryBossExtras(Actor opener, String identity, Bool dwemer, String[] results) Global
    ObjectReference chest = ResolveChest(identity)
    String skip = ""
    Float now = Utility.GetCurrentGameTime()
    If opener == None || chest == None
        skip = "missing opener or placed chest"
    ElseIf StorageUtil.GetIntValue(chest, "MME.BossExtras.Attempted", 0) == 1
        skip = "already tried"
    ElseIf StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active") != None
        skip = "creature already active"
    ElseIf StorageUtil.GetFloatValue(None, "MMEExtensions.ChestArmor.NextAllowedGameDay", -1.0) > now || StorageUtil.GetFloatValue(None, "MMEExtensions.ChestDrink.NextAllowedGameDay", -1.0) > now
        skip = "shared cooldown"
    EndIf
    If skip != ""
        If results
            results[3] = skip
            results[4] = skip
        EndIf
        Return False
    EndIf
    Int category = Utility.RandomInt(3, 4)
    Int remaining = 2
    Bool attempted = False
    While remaining > 0
        Actor target = None
        Actor[] prepared
        Int chance = BossChance(category)
        String reason = "disabled or zero chance"
        String route = "boss attachment"
        If category == 3
            route = "boss worm"
            If chance > 0 && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonWorm", 1) == 1
                reason = "worm resources or chest safety"
                If ResourcesAvailable() && WormChestAllowed(chest)
                    target = MMEChestTrapTargets.SelectTarget(opener, 5)
                    reason = "no eligible target"
                EndIf
            EndIf
        ElseIf chance > 0 && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableHiddenArmorTraps", 1) == 1
            prepared = MMEArmorTrapPool.Prepare(opener, dwemer, False, 4, 7)
            target = MMEArmorTrapPool.PreparedActor(prepared)
            reason = "no eligible wearer or attachment"
        EndIf
        If target != None
            If !attempted
                If StorageUtil.AdjustIntValue(chest, "MME.BossExtras.Attempted", 1) != 1
                    Return False
                EndIf
                attempted = True
            EndIf
            reason = "missed roll"
            If MMETrapChance.Roll(chance, target, route, identity)
                Bool started = False
                If category == 4
                    started = MMEArmorTrapPool.DispatchPrepared(opener, identity, dwemer, prepared)
                ElseIf MMEChestTrapTargets.IsEligible(target, opener, 5)
                    started = StartCreature(chest, target, 1)
                EndIf
                If started
                    If results
                        results[category] = "started"
                    EndIf
                    Float hours = JsonUtil.GetFloatValue("/MMEAlerts/Settings", "chestArmorTrapCooldownHours", 4.0)
                    StorageUtil.SetFloatValue(None, "MMEExtensions.ChestArmor.NextAllowedGameDay", now + PapyrusUtil.ClampFloat(hours, 0.0, 24.0) / 24.0)
                    Return True
                EndIf
                reason = "handoff declined"
            EndIf
        EndIf
        If results
            results[category] = reason
        EndIf
        category = 7 - category
        remaining -= 1
    EndWhile
    Return False
EndFunction

Bool Function ChestEnabled(Bool boss, String settings = "/MMEAlerts/Settings") Global
    Int legacy = JsonUtil.GetIntValue(settings, "enableChestEventPool", 1)
    If boss
        Return JsonUtil.GetIntValue(settings, "enableBossChestTraps", legacy) == 1
    EndIf
    Return JsonUtil.GetIntValue(settings, "enableNormalChestTraps", legacy) == 1
EndFunction

Bool Function ScopeAllows(ObjectReference chest) Global
    Return chest != None && ChestEnabled(MMEExtensionsNative.IsBossTrapChest(chest))
EndFunction

Bool Function CoolingDown() Global
    Float now = Utility.GetCurrentGameTime()
    Return StorageUtil.GetFloatValue(None, "MMEExtensions.ChestArmor.NextAllowedGameDay", -1.0) > now || StorageUtil.GetFloatValue(None, "MMEExtensions.ChestDrink.NextAllowedGameDay", -1.0) > now
EndFunction

Function StartCooldown() Global
    Float hours = PapyrusUtil.ClampFloat(JsonUtil.GetFloatValue("/MMEAlerts/Settings", "chestArmorTrapCooldownHours", 4.0), 0.0, 24.0)
    StorageUtil.SetFloatValue(None, "MMEExtensions.ChestArmor.NextAllowedGameDay", Utility.GetCurrentGameTime() + hours / 24.0)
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
    If target == Game.GetPlayer() && !MMEChestTrapTargets.PlayerEnabled()
        Trace("creature skipped | player targeting off")
        Return False
    EndIf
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

; Order matches the historic outcome IDs: suits, curse, drink, worm, attachments.
Int[] Function MixWeights() Global
    String settings = "/MMEAlerts/Settings"
    Int[] weights = JsonUtil.IntListToArray(settings, "normalChestMix")
    If weights.Length == 5
        Return weights
    EndIf
    weights = new Int[5]
    ; The old armor master covered both families. Preserve a saved opt-out.
    If JsonUtil.GetIntValue(settings, "enableChestArmorTrap", 1) == 0
        JsonUtil.SetIntValue(settings, "enableHiddenArmorTraps", 0)
    EndIf
    Int suits = 0
    Int attachments = 0
    Int i = 0
    While i < 7
        If MMEArmorTrapPool.Enabled(i, Game.GetPlayer(), True) || (i == 3 && JsonUtil.GetIntValue(settings, "enableMoraArmorChestTrap", 1) == 1)
            If i >= 4
                attachments += 1
            Else
                Armor[] pieces = MMEArmorTrapPool.Pieces(i)
                If pieces[0] != None
                    suits += 1
                EndIf
            EndIf
        EndIf
        i += 1
    EndWhile
    weights[0] = 12
    If suits + attachments > 0
        weights[0] = (25 * suits + (suits + attachments) / 2) / (suits + attachments)
    EndIf
    weights[4] = 25 - weights[0]
    ; Keep a dormant preference for a family that may be installed or enabled later.
    If suits == 0 && attachments > 0
        weights[0] = 12
    ElseIf attachments == 0 && suits > 0
        weights[4] = 13
    EndIf
    weights[1] = 25
    weights[2] = 25
    weights[3] = 25
    JsonUtil.IntListCopy(settings, "normalChestMix", weights)
    JsonUtil.Save(settings, False)
    Return weights
EndFunction

Int[] Function DisplayMix(Int[] weights, Bool[] enabled) Global
    Int[] display = new Int[5]
    Int total = 0
    Int i = 0
    While i < 5
        If enabled[i]
            total += weights[i]
        EndIf
        i += 1
    EndWhile
    If total == 0
        Return display
    EndIf
    Int cumulative = 0
    Int allocated = 0
    i = 0
    While i < 5
        If enabled[i]
            cumulative += weights[i]
            Int next = (100 * cumulative + total / 2) / total
            display[i] = next - allocated
            allocated = next
        EndIf
        i += 1
    EndWhile
    Return display
EndFunction

Function SetMixShare(Int category, Int value, Bool[] enabled) Global
    If category < 0 || category >= 5 || !enabled[category]
        Return
    EndIf
    Int[] weights = MixWeights()
    Int oldTotal = 0
    Int others = 0
    Int i = 0
    While i < 5
        If i != category && enabled[i]
            oldTotal += weights[i]
            others += 1
        EndIf
        i += 1
    EndWhile
    If others == 0 && value > 0
        value = 100
    EndIf
    Int remaining = 100 - value
    Int cumulative = 0
    Int allocated = 0
    i = 0
    While i < 5
        If i != category && enabled[i]
            Int next
            If oldTotal > 0
                cumulative += weights[i]
                next = (remaining * cumulative + oldTotal / 2) / oldTotal
            Else
                cumulative += 1
                next = (remaining * cumulative + others / 2) / others
            EndIf
            weights[i] = next - allocated
            allocated = next
        EndIf
        i += 1
    EndWhile
    weights[category] = value
    JsonUtil.IntListCopy("/MMEAlerts/Settings", "normalChestMix", weights)
    JsonUtil.Save("/MMEAlerts/Settings", False)
EndFunction
