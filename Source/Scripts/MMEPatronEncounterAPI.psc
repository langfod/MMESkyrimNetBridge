Scriptname MMEPatronEncounterAPI Hidden

; Version 1. Authored dialogue only. External mode 1 is reserved and rejected.
; Positive token means queued, not consent or confirmed feeding. Tokens expire on load.
Int Function GetAPIVersion() Global
    Return 1
EndFunction

MMEPatronEncounterController Function Get() Global
    Return Quest.GetQuest("MMEExt_PatronEncounter") as MMEPatronEncounterController
EndFunction

Int Function RequestPatronFeed(Actor maid, Actor patron = None, Int dialogueMode = 0) Global
    MMEPatronEncounterController service = Get()
    If service == None
        Return 0
    EndIf
    Return service.Dispatch(maid, patron, dialogueMode)
EndFunction

String Function GetEncounterState(Int requestID) Global
    MMEPatronEncounterController service = MMEPatronEncounterCoordinator.ForRequest(requestID)
    If service == None
        Return "unknown"
    EndIf
    Return service.StateFor(requestID)
EndFunction

String Function GetEncounterFailure(Int requestID) Global
    MMEPatronEncounterController service = MMEPatronEncounterCoordinator.ForRequest(requestID)
    If service == None
        Return "service unavailable"
    EndIf
    Return service.FailureFor(requestID)
EndFunction

Bool Function CancelEncounter(Int requestID) Global
    MMEPatronEncounterController service = MMEPatronEncounterCoordinator.ForRequest(requestID)
    If service == None || service.StateFor(requestID) == "unknown"
        Return False
    EndIf
    Return service.Cancel(requestID)
EndFunction
