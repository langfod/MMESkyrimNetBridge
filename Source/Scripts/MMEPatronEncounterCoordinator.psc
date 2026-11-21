Scriptname MMEPatronEncounterCoordinator Hidden

MMEPatronEncounterController Function Second() Global
    Return Quest.GetQuest("MMEExt_PatronEncounterSecond") as MMEPatronEncounterController
EndFunction

Bool Function PatronReserved(Actor target) Global
    MMEPatronEncounterController first = MMEPatronEncounterAPI.Get()
    MMEPatronEncounterController other = Second()
    Return (first != None && first.HasActor(target)) || (other != None && other.HasActor(target))
EndFunction

Bool Function Reserved(Actor target) Global
    Return PatronReserved(target) || MMEGroupShoutController.WorkerForActor(target) != None
EndFunction

MMEPatronEncounterController Function Available() Global
    MMEPatronEncounterController service = MMEPatronEncounterAPI.Get()
    If service != None && service.CanQueueDialogue()
        Return service
    EndIf
    Return Second()
EndFunction

MMEPatronEncounterController Function ForRequest(Int token) Global
    If token % 2 == 1
        Return Second()
    EndIf
    Return MMEPatronEncounterAPI.Get()
EndFunction
