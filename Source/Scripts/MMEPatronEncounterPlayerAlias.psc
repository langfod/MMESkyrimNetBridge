Scriptname MMEPatronEncounterPlayerAlias extends ReferenceAlias
Event OnPlayerLoadGame()
    MMEPatronEncounterController service = GetOwningQuest() as MMEPatronEncounterController
    If service != None
        service.Recover()
    EndIf
EndEvent
