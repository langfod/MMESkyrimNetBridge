Scriptname MMEPatronEncounterLine extends TopicInfo Hidden
Int Property Turn Auto
Function Fragment_0(ObjectReference akSpeakerRef)
    MMEPatronEncounterController service = GetOwningQuest() as MMEPatronEncounterController
    If service != None
        service.LineBegin(Turn, akSpeakerRef as Actor)
    EndIf
EndFunction
Function Fragment_1(ObjectReference akSpeakerRef)
    MMEPatronEncounterController service = GetOwningQuest() as MMEPatronEncounterController
    If service != None
        service.LineDone(Turn, akSpeakerRef as Actor)
    EndIf
EndFunction
