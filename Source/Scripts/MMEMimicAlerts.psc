Scriptname MMEMimicAlerts Hidden

; Placement reports only committed replacements. Milk Chorus reports one result per
; cast, preferring an actual wind impact. Volunteers use ordinary pathing and
; activate the original mimic encounter as themselves, without moving the player.
Bool Function WarnRoom(Bool enabled, Bool alreadyWarned) Global
    Return enabled && !alreadyWarned
EndFunction

Bool Function InCone(Float distance, Float angle) Global
    Return distance >= 0.0 && distance <= 2000.0 && Math.Abs(angle) <= 15.0
EndFunction

Bool Function CanInvestigate(Bool enabled, Bool available) Global
    Return enabled && available
EndFunction

Function Visit(Cell area) Global
    Actor player = Game.GetPlayer()
    If area && area == player.GetParentCell() && StorageUtil.GetFormValue(player, "MME.MimicAlerts.Cell") != area
        StorageUtil.SetFormValue(player, "MME.MimicAlerts.Cell", area)
        StorageUtil.UnsetIntValue(player, "MME.MimicAlerts.Warned")
    EndIf
EndFunction

Function Placed(ObjectReference proxy) Global
    Actor player = Game.GetPlayer()
    If !Live(proxy, player)
        Return
    EndIf
    Visit(proxy.GetParentCell())
    Bool enabled = JsonUtil.GetIntValue("/MMEAlerts/Settings", "mimicRoomWarning", 1) == 1
    If WarnRoom(enabled, StorageUtil.GetIntValue(player, "MME.MimicAlerts.Warned") > 0)
        If StorageUtil.AdjustIntValue(player, "MME.MimicAlerts.Warned", 1) == 1
            Notify("room")
        EndIf
    EndIf
EndFunction

Bool Function Live(ObjectReference proxy, Actor player) Global
    Return proxy && !proxy.IsDisabled() && proxy.GetParentCell() == player.GetParentCell() && StorageUtil.GetFormValue(proxy, "MME.Mimic.Original") && StorageUtil.GetIntValue(proxy, "MME.MimicChest.Used") == 0
EndFunction

Function Notify(String pool) Global
    String path = ".room"
    If pool == "hit"
        path = ".hit"
    ElseIf pool == "miss"
        path = ".miss"
    EndIf
    String[] lines = JsonUtil.PathStringElements("/MMEAlerts/MimicAlerts", path)
    If lines.Length > 0
        Debug.Notification(lines[Utility.RandomInt(0, lines.Length - 1)])
        MMELog.MasterDiagnostic("[MME Mimic Alerts] notification | pool=" + pool)
    Else
        If !StorageUtil.IntListHas(None, "MME.MimicAlerts.DataAlarm", 1)
            StorageUtil.IntListAdd(None, "MME.MimicAlerts.DataAlarm", 1)
            MMELog.Alarm("[MME Mimic Alerts] missing notification pool | pool=" + pool)
        EndIf
    EndIf
EndFunction

Function Contact(ObjectReference chest) Global
    Actor player = Game.GetPlayer()
    If Live(chest, player)
        StorageUtil.SetFormValue(player, "MME.MimicAlerts.Contact", chest)
        StorageUtil.SetFloatValue(player, "MME.MimicAlerts.ContactAt", Utility.GetCurrentRealTime())
        MMELog.MasterDiagnostic("[MME Mimic Alerts] wind impact | chest=" + chest)
    EndIf
EndFunction

Bool Function InReach(Actor player, ObjectReference candidate, Float distance) Global
    Float yaw = player.GetHeadingAngle(candidate)
    Float dz = candidate.GetPositionZ() + 40.0 - player.GetPositionZ() - 100.0
    Float horizontal = Math.Sqrt(Math.Abs(distance * distance - (candidate.GetPositionZ() - player.GetPositionZ()) * (candidate.GetPositionZ() - player.GetPositionZ())))
    If horizontal < 0.01
        horizontal = 0.01
    EndIf
    Float pitch = Math.Atan(dz / horizontal)
    Float aim = -player.GetAngleX()
    Float dot = Math.Sin(aim) * Math.Sin(pitch) + Math.Cos(aim) * Math.Cos(pitch) * Math.Cos(yaw)
    Return InCone(distance, yaw) && dot >= Math.Cos(15.0) && player.HasLOS(candidate)
EndFunction

Bool Function CooldownReady(Float elapsed) Global
    Return elapsed >= 60.0
EndFunction

Bool Function ShoutMayReuse(Bool claimed, Bool allowRepeat) Global
    Return !claimed || allowRepeat
EndFunction

ObjectReference Function TryTransform(Actor player, Cell area, Int epoch) Global
    String settings = "/MMEAlerts/Settings"
    If !area || JsonUtil.GetIntValue(settings, "mimicShoutTransform", 1) == 0 || MMEMimicPlacement.ExternalEnabled("oshit-mimics", "O Skyrim Has Insane Traps.esp") || MMEMimicPlacement.ExternalEnabled("omnoms-mimics", "GR_MimicPlacer.esp")
        Return None
    EndIf
    Float now = Utility.GetCurrentRealTime()
    If StorageUtil.GetIntValue(player, "MME.Mimic.TransformSession", -1) == epoch && !CooldownReady(now - StorageUtil.GetFloatValue(player, "MME.Mimic.TransformAt"))
        MMELog.MasterDiagnostic("[MME Mimic Shout] cooldown")
        Return None
    EndIf
    Bool allowRepeat = JsonUtil.GetIntValue(settings, "mimicShoutRepeat", 1) == 1
    Int i = area.GetNumRefs(28)
    Float nearest = 2001.0
    ObjectReference chosen
    String source = ""
    Bool verbose = MMELog.IsDiagnosticEnabled()
    While i > 0
        i -= 1
        ObjectReference chest = area.GetNthRef(i, 28)
        If chest && !chest.IsDisabled() && !chest.GetKey() && ShoutMayReuse(StorageUtil.GetIntValue(chest, "MME.Mimic.Claimed", 0) != 0, allowRepeat)
            Float distance = player.GetDistance(chest)
            If distance < nearest && InReach(player, chest, distance) && MMEChestEventPool.ScopeAllows(chest)
                If verbose
                    MMELog.Diagnostic("[MME Mimic Shout] in cone | original=" + chest + " | distance=" + distance)
                EndIf
                If MMEExtensionsNative.IsSafeMimicChest(chest, MMEDevQuickStart.Enabled(), False)
                    chosen = chest
                    source = ""
                    nearest = distance
                ElseIf JsonUtil.GetIntValue(settings, "includeOrdinaryChests", 1) == 1 && MMEExtensionsNative.IsOrdinaryMimicChest(chest, verbose)
                    chosen = chest
                    source = "Ordinary"
                    nearest = distance
                EndIf
            EndIf
        EndIf
    EndWhile
    MMELog.MasterDiagnostic("[MME Mimic Shout] selected | chest=" + chosen + " | distance=" + nearest + " | allowRepeat=" + allowRepeat)
    If !chosen || chosen.IsDisabled() || area != player.GetParentCell() || !MMEMimicPlacement.CanReplace()
        Return None
    EndIf
    If StorageUtil.AdjustIntValue(player, "MME.Mimic.TransformRolling", 1) != 1
        Return None
    EndIf
    now = Utility.GetCurrentRealTime()
    ObjectReference result
    If StorageUtil.GetIntValue(player, "MME.Mimic.TransformSession", -1) != epoch || CooldownReady(now - StorageUtil.GetFloatValue(player, "MME.Mimic.TransformAt"))
        StorageUtil.SetIntValue(player, "MME.Mimic.TransformSession", epoch)
        StorageUtil.SetFloatValue(player, "MME.Mimic.TransformAt", now)
        Int chance = JsonUtil.GetIntValue(settings, "mimicShoutChance", 30)
        Int roll = Utility.RandomInt(1, 100)
        If MMEMimicPlacement.WinsRoll(roll, chance)
            result = MMEMimicPlacement.CreateProxy(chosen, source, None, False)
        EndIf
        MMELog.MasterDiagnostic("[MME Mimic Shout] transform | original=" + chosen + " | distance=" + nearest + " | roll=" + roll + " | chance=" + chance + " | proxy=" + result)
    EndIf
    StorageUtil.UnsetIntValue(player, "MME.Mimic.TransformRolling")
    Return result
EndFunction

Function Detect() Global
    If !MMEMimicPlacement.CanReplace() || !MMEShoutBreastfeedingBridge.IsEnabled()
        Return
    EndIf
    Actor player = Game.GetPlayer()
    Int epoch = MMEExtensionsNative.GetMovementSlapSession()
    Float now = Utility.GetCurrentRealTime()
    Cell area = player.GetParentCell()
    ObjectReference found
    Float nearest = 2001.0
    Int i = StorageUtil.FormListCount(None, "MME.Mimic.Proxies")
    While i > 0
        i -= 1
        ObjectReference candidate = StorageUtil.FormListGet(None, "MME.Mimic.Proxies", i) as ObjectReference
        If Live(candidate, player)
            Float distance = player.GetDistance(candidate)
            If distance < nearest && InReach(player, candidate, distance)
                nearest = distance
                found = candidate
            EndIf
        EndIf
    EndWhile
    Utility.Wait(0.6)
    If epoch != MMEExtensionsNative.GetMovementSlapSession() || area != player.GetParentCell()
        Return
    EndIf
    Float impactAt = StorageUtil.GetFloatValue(player, "MME.MimicAlerts.ContactAt", -10.0)
    ObjectReference contactRef = StorageUtil.GetFormValue(player, "MME.MimicAlerts.Contact") as ObjectReference
    If impactAt >= now - 0.25 && impactAt <= Utility.GetCurrentRealTime() && Live(contactRef, player)
        found = contactRef
    EndIf
    If !Live(found, player)
        found = TryTransform(player, area, epoch)
    EndIf
    If !Live(found, player)
        Notify("miss")
        Return
    EndIf
    EffectShader glow = Game.GetFormFromFile(0xFA4, "MMEAlert.esp") as EffectShader
    Int waits = 0
    While !found.Is3DLoaded() && waits < 12 && Live(found, player)
        Utility.Wait(0.1)
        waits += 1
    EndWhile
    If !Live(found, player) || epoch != MMEExtensionsNative.GetMovementSlapSession()
        Return
    EndIf
    Sound flops = Game.GetFormFromFile(0x8C5, "MMEAlert.esp") as Sound
    If flops && MMEReactionSounds.Enabled("enableMimicSounds")
        Int instance = MMEReactionSounds.PlayEffect(flops, found, "enableMimicSounds")
        If instance >= 0
            player.SendModEvent("MMEMimicFeedbackStop", instance as String)
        EndIf
        MMELog.MasterDiagnostic("[MME Mimic Shout] fast flops | instance=" + instance + " | loaded=" + found.Is3DLoaded())
    EndIf
    If glow && found.Is3DLoaded()
        glow.Play(found, 7.0)
        MMELog.MasterDiagnostic("[MME Mimic Shout] pink glow | proxy=" + found)
    EndIf
    Notify("hit")
    If !MMEChestTrapTargets.AreNearbyAlliesEnabled(5)
        VolunteerSkipped(found, epoch, "nearby allies disabled")
    ElseIf JsonUtil.GetIntValue("/MMEAlerts/Settings", "mimicVolunteer", 1) != 1
        VolunteerSkipped(found, epoch, "volunteers disabled")
    ElseIf found.IsLocked()
        VolunteerSkipped(found, epoch, "chest locked")
    Else
        Invite(found, epoch)
    EndIf
EndFunction

Function VolunteerSkipped(ObjectReference chest, Int epoch, String reason) Global
    MMELog.MasterDiagnostic("[MME Mimic Alerts] volunteer skipped | cast=" + epoch + " | chest=" + chest + " | reason=" + reason)
EndFunction

Float Function VolunteerRadius() Global
    Return 5000.0
EndFunction

Bool Function Available(Actor maid, ObjectReference chest) Global
    Actor player = Game.GetPlayer()
    Return maid && maid != player && MMEChestTrapTargets.IsEligible(maid, player, 4, VolunteerRadius()) && maid.GetDistance(chest) <= VolunteerRadius() && MMEActorPreparation.SocialBlockReason(maid) == "" && MMEAnimationSafety.GetOwner(maid) == "" && !MMEPatronEncounterCoordinator.Reserved(maid)
EndFunction

Bool Function MeetsVolunteerFullness(Float current, Float maximum) Global
    Return maximum > 0.0 && current >= maximum * 0.5
EndFunction

Function Invite(ObjectReference chest, Int epoch) Global
    MilkQuest milk = Quest.GetQuest("MME_MilkQUEST") as MilkQuest
    If !milk
        VolunteerSkipped(chest, epoch, "MilkQuest unavailable")
        Return
    EndIf
    String reason = MMEMimicPlacement.StartBlockReason(chest, Game.GetPlayer(), True)
    If reason != ""
        VolunteerSkipped(chest, epoch, reason)
        Return
    EndIf
    Form activeTrap = StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active")
    If activeTrap
        VolunteerSkipped(chest, epoch, "active trap " + activeTrap)
        Return
    EndIf
    If StorageUtil.GetIntValue(None, "MME.MimicAlerts.Walker", -1) == epoch
        VolunteerSkipped(chest, epoch, "approach already assigned for cast")
        Return
    EndIf
    StorageUtil.SetIntValue(None, "MME.MimicAlerts.Walker", epoch)
    Int i = 0
    Int eligible = 0
    Actor chosen
    While i < milk.MilkMaid.Length
        Actor maid = milk.MilkMaid[i]
        If Available(maid, chest)
            Float current = MME_Storage.getMilkCurrent(maid)
            Float maximum = MME_Storage.getMilkMaximum(maid)
            Bool qualifies = MeetsVolunteerFullness(current, maximum)
            MMELog.MasterDiagnostic("[MME Mimic Alerts] volunteer fullness | actor=" + maid + " | milk=" + current + " | capacity=" + maximum + " | at least half=" + qualifies)
            If qualifies
                eligible += 1
                If Utility.RandomInt(1, eligible) == 1
                    chosen = maid
                EndIf
            EndIf
        EndIf
        i += 1
    EndWhile
    MMELog.MasterDiagnostic("[MME Mimic Alerts] volunteer | eligible=" + eligible + " | actor=" + chosen + " | chest=" + chest)
    MMEDungeonSurprise mimic = chest as MMEDungeonSurprise
    If chosen && mimic
        mimic.Approach(chosen, epoch)
    EndIf
    If epoch == StorageUtil.GetIntValue(None, "MME.MimicAlerts.Walker", -1)
        StorageUtil.UnsetIntValue(None, "MME.MimicAlerts.Walker")
    EndIf
EndFunction

; 0 = keep running, 1 = within activation reach, 2 = try a safe landing.
Int Function ApproachStep(Float distance, Float elapsed) Global
    If distance <= 160.0
        Return 1
    ElseIf elapsed >= 7.0
        Return 2
    EndIf
    Return 0
EndFunction

Function VolunteerOpening(Actor maid) Global
    VolunteerOpeningWithApproach(maid, 0, False)
EndFunction

Function VolunteerOpeningWithApproach(Actor maid, Int removed, Bool sprinted) Global
    String file = "/MMEAlerts/MimicAlerts"
    String name = maid.GetDisplayName()
    If MMEDungeonTrapReactions.EffectEnabled(2, "Notifications")
        String line = "The mimic opens wide. Dinner is served!"
        String[] pool = JsonUtil.PathStringElements(file, ".notifications.mimic_shout_begin")
        If pool.Length
            String rendered = MMENarrationText.Render(pool[Utility.RandomInt(0, pool.Length - 1)], "actor", name)
            If StringUtil.GetLength(rendered) < 90 && rendered != ""
                line = rendered
            EndIf
        EndIf
        Debug.Notification(line)
    EndIf
EndFunction

Function NarrateSelection(Actor maid) Global
    String fact = JsonUtil.GetPathStringValue("/MMEAlerts/MimicAlerts", ".narration.routes.mimic_shout_selected.template", "{actor} hears the Milk Chorus and eagerly volunteers for the revealed mimic.")
    MMELog.MasterDiagnostic("[MME Mimic Alerts] selection narration | actor=" + maid)
    MMEAlertsSkyrimNet.NarrateDungeonTrap(maid, "[MME mimic volunteer] " + MMENarrationText.Render(fact, "actor", maid.GetDisplayName()))
EndFunction
