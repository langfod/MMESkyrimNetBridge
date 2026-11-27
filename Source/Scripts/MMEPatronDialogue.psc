Scriptname MMEPatronDialogue extends Quest

Actor QueuedMaid
Actor QueuedPatron
Float QueuedAt
Int QueuedEpoch

Event OnInit()
    RegisterForMenu("Dialogue Menu")
EndEvent

Event OnMenuOpen(String menuName)
    If menuName != "Dialogue Menu"
        Return
    EndIf
    RefreshCandidates()
EndEvent

Function RefreshCandidates()
    Quest ownerQuest = Self
    MMEPatronEncounterController encounter = ownerQuest as MMEPatronEncounterController
    Quest displayQuest = Game.GetFormFromFile(0x800, "MMEAlert.esp") as Quest
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Actor patron = Game.GetDialogueTarget() as Actor
    MMEPatronEncounterController available = MMEPatronEncounterCoordinator.Available()
    Int slot = 0
    Int index = 0
    If displayQuest == None || encounter == None
        Return
    EndIf
    Actor playerActor = Game.GetPlayer()
    Bool canOffer = milk != None && patron != None && available != None
    If canOffer
        canOffer = available.CanQueueDialogue() && encounter.Enabled() && encounter.Safe(patron) && !MMEPatronEncounterCoordinator.Reserved(patron)
    EndIf
    If canOffer
        canOffer = !encounter.MilkRole(patron, milk, encounter.GetElsiePatronExclusions())
    EndIf
    While slot < 4
        ReferenceAlias choice = displayQuest.GetAliasById(100 + slot) as ReferenceAlias
        GlobalVariable visible = Game.GetFormFromFile(0xBA0 + slot, "MMEAlert.esp") as GlobalVariable
        If choice == None || visible == None
            encounter.Alarm("named patron dialogue bindings missing")
            Return
        EndIf
        visible.SetValue(0)
        choice.Clear()
        Actor candidate = None
        If canOffer
            While index < milk.MilkMaid.Length && candidate == None
                Actor nextMaid = milk.MilkMaid[index]
                index += 1
                If nextMaid != None && nextMaid != patron && nextMaid != playerActor && encounter.Safe(nextMaid)
                    If nextMaid.GetParentCell() == patron.GetParentCell() && nextMaid.GetDistance(patron) <= 1500.0 && nextMaid.GetCurrentScene() == None && !nextMaid.IsHostileToActor(patron) && !MMEPatronEncounterCoordinator.Reserved(nextMaid) && MMEActorPreparation.SocialBlockReason(nextMaid) == ""
                        candidate = nextMaid
                    EndIf
                EndIf
            EndWhile
        EndIf
        If candidate != None
            Form choiceTopic = Game.GetFormFromFile(0xB2A + slot * 2, "MMEAlert.esp")
            If choiceTopic == None
                encounter.Alarm("named patron choice topic missing")
                Return
            EndIf
            String caption = "Thirsty? " + candidate.GetDisplayName() + "'s got some wonderful melons. Shall I send her over?"
            choiceTopic.SetName(caption)
            encounter.Trace("dialogue caption | slot=" + slot + " | label=" + choiceTopic.GetName())
            choice.ForceRefTo(candidate)
            visible.SetValue(1)
            encounter.Trace("dialogue candidate | slot=" + slot + " | maid=" + candidate + " | patron=" + patron)
        EndIf
        slot += 1
    EndWhile
EndFunction

Function QueuePair(Actor maid, Actor patron)
    If maid == None || patron == None || maid == patron
        Return
    EndIf
    Quest ownerQuest = Self
    MMEPatronEncounterController encounter = ownerQuest as MMEPatronEncounterController
    If encounter == None
        MMELog.Alarm("[MME Patron Dialogue] missing encounter controller")
        Return
    EndIf
    MMEPatronEncounterController available = MMEPatronEncounterCoordinator.Available()
    If QueuedMaid != None || available == None || !available.CanQueueDialogue()
        encounter.Trace("dialogue bus | rejected | encounter busy | source=" + maid + " | patron=" + patron)
        Debug.Notification(MMELocalization.Text("A patron offer is already in progress."))
        Return
    EndIf
    QueuedMaid = maid
    QueuedPatron = patron
    QueuedAt = Utility.GetCurrentRealTime()
    QueuedEpoch = MMEExtensionsNative.GetMovementSlapSession()
    RegisterForMenu("Dialogue Menu")
    encounter.Trace("dialogue bus | choice | source=" + maid + " | patron=" + patron)
    If !UI.IsMenuOpen("Dialogue Menu")
        DispatchClosedPair()
    EndIf
EndFunction

Event OnMenuClose(String menuName)
    If menuName != "Dialogue Menu" || QueuedMaid == None
        Return
    EndIf
    DispatchClosedPair()
EndEvent

Function DispatchClosedPair()
    If QueuedMaid == None
        Return
    EndIf
    Actor maid = QueuedMaid
    Actor patron = QueuedPatron
    Float chosenAt = QueuedAt
    Int epoch = QueuedEpoch
    ClearQueue()
    If epoch == MMEExtensionsNative.GetMovementSlapSession()
        Quest ownerQuest = Self
        MMEPatronEncounterController encounter = ownerQuest as MMEPatronEncounterController
        If encounter != None
            encounter.Trace("dialogue bus | menu closed | seconds=" + (Utility.GetCurrentRealTime() - chosenAt))
            Float releaseAt = Utility.GetCurrentRealTime()
            While (maid.IsInDialogueWithPlayer() || patron.IsInDialogueWithPlayer()) && Utility.GetCurrentRealTime() - releaseAt < 3.0 && !UI.IsMenuOpen("Dialogue Menu")
                Utility.Wait(0.1)
            EndWhile
            If epoch != MMEExtensionsNative.GetMovementSlapSession() || UI.IsMenuOpen("Dialogue Menu")
                Return
            EndIf
            Int token = MMEPatronEncounterAPI.RequestPatronFeed(maid, patron, 2)
            encounter.Trace("dialogue bus | dispatched | token=" + token + " | maid=" + maid + " | patron=" + patron + " | afterCloseSeconds=" + (Utility.GetCurrentRealTime() - releaseAt))
        EndIf
    EndIf
EndFunction

Function ClearQueue()
    RegisterForMenu("Dialogue Menu")
    QueuedMaid = None
    QueuedPatron = None
EndFunction
