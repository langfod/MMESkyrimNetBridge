Scriptname MMEFastTravelProduction Hidden

Int Function ResolveMode(Int value, Int legacy) Global
    If value >= 0 && value <= 2
        Return value
    EndIf
    If legacy == -1
        Return 2
    EndIf
    Return (legacy == 1) as Int
EndFunction

Int Function Mode() Global
    String settings = "/MMEAlerts/Settings"
    Return ResolveMode(JsonUtil.GetIntValue(settings, "fastTravelMilkMode", -1), JsonUtil.GetIntValue(settings, "skipFastTravelMilk", -1))
EndFunction

Bool Function Enabled() Global
    Return MMEAlertsController.IsExtensionsEnabled() && Mode() == 1
EndFunction

Int Function HourBoundary(Float gameHours) Global
    Return Math.Floor(gameHours)
EndFunction

Function Arrived(Float hours) Global
    If hours <= 0 || !MMEAlertsController.IsExtensionsEnabled()
        Return
    EndIf
    Int choice = Mode()
    Report("Fast travel detected. Journey hours " + hours + ", mode " + choice + " (0 normal, 1 pause, 2 self-milk).")
    If choice == 2
        CollectOnArrival(hours)
        Return
    ElseIf choice == 0
        Return
    EndIf
    Float finish = Utility.GetCurrentGameTime() * 24
    Int boundary = HourBoundary(finish - hours) + 1
    Int last = HourBoundary(finish)
    While boundary <= last
        StorageUtil.IntListAdd(None, "MME.FastTravel.Hours", boundary, False)
        boundary += 1
    EndWhile
    MMELog.MasterDiagnostic("[MME Fast Travel] Fast travel detected. Trip lasted " + hours + " game hours. Arrival hour " + finish)
EndFunction

Int Function Consume(Float priorDay, Float currentDay) Global
    Int start = HourBoundary(priorDay * 24)
    Int finish = HourBoundary(currentDay * 24)
    Int skipped = 0
    String listKey = "MME.FastTravel.Hours"
    Int i = StorageUtil.IntListCount(None, listKey)
    While i > 0
        i -= 1
        Int hour = StorageUtil.IntListGet(None, listKey, i)
        If hour <= finish
            StorageUtil.IntListRemoveAt(None, listKey, i)
            If hour > start
                skipped += 1
            EndIf
        EndIf
    EndWhile
    If !Enabled()
        Return 0
    EndIf
    Return skipped
EndFunction

Function Report(String travelText) Global
    MMELog.MasterDiagnostic("[MME Fast Travel] " + travelText)
EndFunction

Function CollectOnArrival(Float hours = 0.0) Global
    Float arrivedAt = Utility.GetCurrentGameTime() * 24
    String tripKey = "MME.FastTravel.Arrival"
    If Math.Abs(StorageUtil.GetFloatValue(None, tripKey, -1000.0) - arrivedAt) < 0.01
        Report("Repeated arrival ignored.")
        Return
    EndIf
    StorageUtil.SetFloatValue(None, tripKey, arrivedAt)
    MilkQUEST controller = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If !controller || !controller.MilkE
        MMELog.Alarm("[MME Fast Travel] Arrival collection unavailable. Milk quest or economy missing.")
        Return
    EndIf
    ; Wait for arriving followers and for travel hours due in the ordinary milk poll.
    Utility.Wait(2.0)
    Int attempts = 0
    While controller.MilkPoll > 0 && controller.MilkPoll <= 24 && HourBoundary(arrivedAt) - HourBoundary(controller.LastTimeMilked * 24) >= controller.MilkPoll && attempts < 45
        Utility.Wait(1.0)
        attempts += 1
    EndWhile
    If attempts >= 45
        Report("Collection skipped. Milk poll still pending. Stored milk kept.")
        Return
    EndIf
    Report("Production checked. Arrival hour " + arrivedAt + ", last milk poll hour " + (controller.LastTimeMilked * 24) + ", poll interval " + controller.MilkPoll)
    Actor player = Game.GetPlayer()
    Actor voice
    Int finished = 0
    Int checked = 0
    Bool playerFinished = False
    Int i = 0
    While i < controller.MilkMaid.Length && Mode() == 2 && MMEAlertsController.IsExtensionsEnabled() && StorageUtil.GetFloatValue(None, tripKey) == arrivedAt
        Actor maid = controller.MilkMaid[i]
        If maid && controller.MilkMaid.Find(maid) == i
            checked += 1
            If CollectMaid(controller, maid, player, (arrivedAt - hours * 0.5) / 24.0)
                finished += 1
                If Utility.RandomInt(1, finished) == 1
                    voice = maid
                EndIf
                If maid == player
                    playerFinished = True
                EndIf
            EndIf
        EndIf
        i += 1
    EndWhile
    Int soundInstance = -1
    If finished > 0
        String travelText = MMELocalization.Text("The milkmaids milked themselves during the journey. Many hands made light work of a heavy burden.")
        If finished == 1 && playerFinished
            travelText = MMELocalization.Text("You milked yourself during the journey. One less thing to get off your chest.")
        ElseIf finished == 1
            travelText = voice.GetDisplayName() + MMELocalization.Text(" milked herself during the journey. One less thing to get off her chest.")
        ElseIf playerFinished
            travelText = MMELocalization.Text("You and the milkmaids milked yourselves during the journey. Those bottles weren't going to fill themselves.")
        EndIf
        Debug.Notification(travelText)
        soundInstance = MMEReactionSounds.PlayEffect(MMEReactionSounds.Resolve(voice, 0x854), voice, "enableMilkingMoans")
    EndIf
    Report("Arrival complete. Registered maids checked " + checked + ", milked " + finished + ", notification shown=" + (finished > 0) + ", mild sound actor=" + voice + ", sound instance=" + soundInstance)
EndFunction

Bool Function CollectMaid(MilkQUEST controller, Actor maid, Actor player, Float journeyDay) Global
    String maidName = maid.GetDisplayName()
    If !maid.Is3DLoaded() || maid.GetWorldSpace() != player.GetWorldSpace() || (player.IsInInterior() && maid.GetParentCell() != player.GetParentCell()) || maid.GetDistance(player) > 2048
        Report(maidName + " skipped. Away from arrival.")
        Return False
    EndIf
    If maid.IsDead() || maid.IsDisabled() || maid.IsInCombat() || maid.IsOnMount() || maid.HasSpell(controller.BeingMilkedPassive) || MMEAnimationSafety.GetOwner(maid) != ""
        Report(maidName + " skipped. Unavailable or already busy.")
        Return False
    EndIf
    If !controller.MaleMaids && controller.akActorSex(maid) == "Male"
        Report(maidName + " skipped. Male milkmaids are disabled in MME.")
        Return False
    EndIf
    Float before = MME_Storage.getMilkCurrent(maid)
    If before < 1.0
        Report(maidName + " skipped. Milk available " + before + ", needs at least 1.")
        Return False
    EndIf
    ObjectReference destination = StorageUtil.GetFormValue(maid, "MME_MilkBarrel_Default") as ObjectReference
    If !destination
        destination = maid
    EndIf
    If maid.IsChild() || controller.PiercingCheck(maid) == 2 || StorageUtil.GetIntValue(maid, "MME.Source.Active", 0) > 0
        Return False
    EndIf
    If controller.Plugin_DDI && controller.DDi && Quest.GetQuest("zadQuest") && controller.DDi.IsMilkingBlocked_Bra(maid) && !controller.DDi.IsWearingDDMilker(maid) && !(controller.SLSD && controller.SLSD.IsMilkingBlocked_Bra_SLSD(maid))
        Return False
    EndIf
    Float pain = MME_Storage.getPainCurrent(maid)
    Float maximum = MME_Storage.getPainMaximum(maid)
    Int arousal = MMEArousalBridge.GetCurrentArousal(maid)
    Float[] outcome = JourneyYield(before, controller.GushPct, pain, maximum, controller.PainSystem, controller.PainKills, MME_Storage.getMaidLevel(maid), controller.PiercingCheck(maid), arousal)
    Int units = outcome[0] as Int
    If units < 1
        Report(maidName + " skipped. Too sore to collect during the journey.")
        Return False
    EndIf
    String reserveKey = "MME.MilkMaid.MilkingContainerMilksSUM"
    Float reserve = StorageUtil.GetFloatValue(maid, reserveKey)
    Int total = units + Math.Floor(reserve)
    Int special = outcome[2] as Int
    Potion bottle
    Potion specialBottle
    Int quantity = controller.MilkE.GetMilkQty(total - special)
    If quantity > 0
        bottle = controller.MilkE.GetMilkType(total, 0, maid) as Potion
    EndIf
    If special > 0
        specialBottle = controller.MilkE.GetMilkType(special, special, maid) as Potion
    EndIf
    If (quantity > 0 && !bottle) || (special > 0 && !specialBottle) || destination.IsDeleted()
        MMELog.Alarm("[MME Fast Travel] Unable to bottle journey milk for " + maidName)
        Return False
    EndIf
    Int session = MMEMilkingSource.Begin(maid, 4, None)
    If session <= 0
        Return False
    EndIf
    MME_Storage.changeMilkCurrent(maid, -units, False)
    If quantity > 0
        destination.AddItem(bottle, quantity, True)
    EndIf
    If special > 0
        destination.AddItem(specialBottle, special, True)
    EndIf
    If controller.PainSystem
        MME_Storage.setPainCurrent(maid, outcome[1])
    EndIf
    StorageUtil.SetFloatValue(maid, reserveKey, reserve - Math.Floor(reserve))
    CreditJourney(controller, maid, units)
    controller.CurrentSize(maid)
    RefreshJourneyStatus(controller, maid, player)
    MMEMilkingSource.Finish(maid, session, units, special, 0, journeyDay)
    Report(maidName + " collected during journey. Milk before " + before + ", after " + MME_Storage.getMilkCurrent(maid) + ", bottles delivered " + (quantity + special) + ", destination " + destination)
    Return True
EndFunction

Function RefreshJourneyStatus(MilkQUEST controller, Actor maid, Actor player) Global
    Float milk = MME_Storage.getMilkCurrent(maid)
    Float capacity = MME_Storage.getMilkMaximum(maid)
    If maid != player || !controller.MilkQC.Buffs || milk < capacity * 0.6
        controller.PostMilk(maid)
        Return
    EndIf
    ; PostMilk displays a second HUD message when pain leaves the player over 60% full.
    ; Refresh the same fullness and body spells quietly for that case.
    Spell body = controller.MME_Spells_Buffs.GetAt(0) as Spell
    Spell heavy = controller.MME_Spells_Buffs.GetAt(1) as Spell
    Spell relieved = controller.MME_Spells_Buffs.GetAt(2) as Spell
    Float size = MME_Storage.getBreastNodeScale(maid)
    SetMagnitude(body, MME_Storage.getBreastRows(maid) * Math.Pow(2, size) * (1 + maid.GetLeveledActorBase().GetWeight() / 100))
    SetMagnitude(heavy, milk as Int)
    SetMagnitude(relieved, ((capacity - milk) * size) as Int)
    maid.RemoveSpell(body)
    maid.RemoveSpell(heavy)
    maid.RemoveSpell(relieved)
    maid.AddSpell(body, False)
    maid.AddSpell(heavy, False)
EndFunction

Function SetMagnitude(Spell effect, Float amount) Global
    Int i = effect.GetNumEffects()
    While i > 0
        i -= 1
        effect.SetNthEffectMagnitude(i, amount)
    EndWhile
EndFunction

Int Function GushSize(Int remaining, Int percent) Global
    Int gush = Math.Floor(remaining * percent / 100.0)
    If gush < 1
        Return 1
    ElseIf gush > remaining
        Return remaining
    EndIf
    Return gush
EndFunction

; Compute the whole units available under MME's pain limit before touching inventory.
Float[] Function JourneyYield(Float milk, Int percent, Float pain, Float maximum, Bool trackPain, Bool ignoreLimit, Int level, Int piercing, Int arousal) Global
    Float[] result = new Float[3]
    Int remaining = Math.Floor(milk)
    Int increment = 1
    While remaining > 0 && (ignoreLimit || pain <= maximum * 0.9)
        Int gush = GushSize(remaining, percent)
        result[0] = result[0] + gush
        remaining -= gush
        If trackPain
            If pain >= Math.Floor(maximum / 3)
                increment += 1
            EndIf
            pain += (increment - level * 0.025) * (1 - (arousal / 100) * 0.25)
            If piercing == 1
                pain *= 2
            EndIf
            If pain > maximum
                pain = maximum
            ElseIf pain < 0
                pain = 0
            EndIf
            increment *= 2
            If increment > 1024
                increment = 1024
            EndIf
        EndIf
        If arousal > 98
            If level > 0
                result[2] = 1
            EndIf
            pain *= 0.8
            arousal = 0
        EndIf
        If !ignoreLimit && pain >= maximum * 0.9
            remaining = 0
        EndIf
    EndWhile
    result[1] = pain
    Return result
EndFunction

; MME's ordinary level checks display modal messages. Apply the same thresholds quietly.
Function CreditJourney(MilkQUEST controller, Actor maid, Int units) Global
    Int remaining = units
    While remaining > 0
        Int gush = GushSize(remaining, controller.GushPct)
        remaining -= gush
        Float earned = StorageUtil.AdjustFloatValue(maid, "MME.MilkMaid.TimesMilked", gush)
        Int level = MME_Storage.getMaidLevel(maid)
        Int threshold = (level + 1) * controller.TimesMilkedMult
        If (level < controller.MilkLvlCap || !controller.MaidLvlCap) && (level != 0 || MME_Storage.getLactacidCurrent(maid) > 0) && earned >= threshold
            MME_Storage.setMaidLevel(maid, level + 1)
            StorageUtil.AdjustFloatValue(maid, "MME.MilkMaid.TimesMilked", -threshold)
        EndIf
        If StorageUtil.GetFloatValue(maid, "MME.MilkMaid.MilkGen") != 0 || Utility.RandomInt(0, 100) < 15
            StorageUtil.AdjustFloatValue(maid, "MME.MilkMaid.MilkGen", controller.MilkGenValue / 30 * gush)
        EndIf
    EndWhile
    MME_Storage.updateMilkMaximum(maid)
    If controller.MilkSlave.Find(maid) < 0
        StorageUtil.AdjustFloatValue(None, "MME.Progression.TimesMilked", units)
        StorageUtil.AdjustFloatValue(None, "MME.Progression.TimesMilkedAll", units)
    EndIf
    Float mastery = StorageUtil.GetFloatValue(None, "MME.Progression.Level")
    If mastery < 40 && StorageUtil.GetFloatValue(None, "MME.Progression.TimesMilked") >= (mastery + 1) * controller.TimesMilkedMult
        StorageUtil.AdjustFloatValue(None, "MME.Progression.Level", 1)
        StorageUtil.SetFloatValue(None, "MME.Progression.TimesMilked", 0)
    EndIf
EndFunction
