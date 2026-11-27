Scriptname TIF_MMEExtPatronInvite extends TopicInfo Hidden

Function Fragment_Offer(ObjectReference speaker)
    Float clickedAt = Utility.GetCurrentRealTime()
    MMELog.MasterDiagnostic("[MME Patron Dialogue] reply INFO begin | speaker idle=IdleLaugh | at=" + clickedAt + " | patron=" + speaker)
    MMEPatronEncounterController controller = MMEPatronEncounterCoordinator.Available()
    If controller != None
        controller.RequestClickedOffer(Game.GetPlayer(), speaker as Actor, clickedAt)
    EndIf
EndFunction

Function Fragment_OfferEnd(ObjectReference speaker)
    MMELog.MasterDiagnostic("[MME Patron Dialogue] reply INFO end | at=" + Utility.GetCurrentRealTime() + " | patron=" + speaker)
EndFunction

Function Fragment_Receive(ObjectReference speaker)
    MMEPatronEncounterController controller = MMEPatronEncounterAPI.Get()
    If controller != None
        controller.QueueDialoguePair(speaker as Actor, Game.GetPlayer())
    EndIf
EndFunction

Int Property CandidateSlot Auto

Function Fragment_Named(ObjectReference speaker)
    Quest displayQuest = Game.GetFormFromFile(0x800, "MMEAlert.esp") as Quest
    ReferenceAlias choice = displayQuest.GetAliasById(100 + CandidateSlot) as ReferenceAlias
    MMEPatronEncounterController controller = MMEPatronEncounterAPI.Get()
    If controller != None && choice != None
        controller.QueueDialoguePair(choice.GetActorReference(), speaker as Actor)
    EndIf
EndFunction
