Scriptname TIF_MMEExtPatronInvite extends TopicInfo Hidden

Function Fragment_Offer(ObjectReference speaker)
    MMEPatronEncounterController controller = MMEPatronEncounterAPI.Get()
    If controller != None
        controller.QueueDialoguePair(Game.GetPlayer(), speaker as Actor)
    EndIf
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
