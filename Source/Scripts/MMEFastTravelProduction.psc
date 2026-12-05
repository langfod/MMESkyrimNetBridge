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
        CollectOnArrival()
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

Function CollectOnArrival() Global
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
            If CollectMaid(controller, maid, player)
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
        String travelText = MMELocalization.Text("The milkmaids milked themselves after the journey. Many hands made light work of a heavy burden.")
        If finished == 1 && playerFinished
            travelText = MMELocalization.Text("You milked yourself after the journey. One less thing to get off your chest.")
        ElseIf finished == 1
            travelText = voice.GetDisplayName() + MMELocalization.Text(" milked herself after the journey. One less thing to get off her chest.")
        ElseIf playerFinished
            travelText = MMELocalization.Text("You and the milkmaids milked yourselves after the journey. Those bottles weren't going to fill themselves.")
        EndIf
        Debug.Notification(travelText)
        soundInstance = MMEReactionSounds.PlayEffect(MMEReactionSounds.Resolve(voice, 0x854), voice, "enableMilkingMoans")
    EndIf
    Report("Arrival complete. Registered maids checked " + checked + ", milked " + finished + ", notification shown=" + (finished > 0) + ", mild sound actor=" + voice + ", sound instance=" + soundInstance)
EndFunction

Bool Function CollectMaid(MilkQUEST controller, Actor maid, Actor player) Global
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
    Int inventoryBefore = BottleCount(destination, controller)
    Report(maidName + " started self-milking. Milk before " + before + ", destination " + destination + ", known bottles before " + inventoryBefore)
    controller.MilkingToContainer(maid, 0, 4, 0, destination)
    Float after = MME_Storage.getMilkCurrent(maid)
    Int inventoryAfter = BottleCount(destination, controller)
    Report(maidName + " finished MME session. Milk before " + before + ", after " + after + ", known bottles before " + inventoryBefore + ", after " + inventoryAfter + ", change " + (inventoryAfter - inventoryBefore))
    Return after < before || inventoryAfter > inventoryBefore
EndFunction

Int Function BottleCount(ObjectReference destination, MilkQUEST controller) Global
    Int count = 0
    Int i = destination.GetNumItems()
    While i > 0
        i -= 1
        Form item = destination.GetNthForm(i)
        If (item as Potion) && (controller.MME_Milk_Basic.HasForm(item) || controller.MME_Milk_Race.HasForm(item) || controller.MME_Milk_Special.HasForm(item))
            count += destination.GetItemCount(item)
        EndIf
    EndWhile
    Return count
EndFunction
