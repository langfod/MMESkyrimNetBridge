Scriptname MMEFastTravelProductionTests Hidden

Int[] Function Run() Global
    Int[] result = new Int[2]
    result[0] = 7
    If MMEFastTravelProduction.ResolveMode(-1, -1) != 2
        result[1] = result[1] + 1
    EndIf
    If MMEFastTravelProduction.HourBoundary(8.9) != 8
        result[1] = result[1] + 1
    EndIf
    If MMEFastTravelProduction.HourBoundary(12.1) - MMEFastTravelProduction.HourBoundary(8.1) != 4
        result[1] = result[1] + 1
    EndIf
    If MMEFastTravelProduction.HourBoundary(10.9) - MMEFastTravelProduction.HourBoundary(10.2) != 0
        result[1] = result[1] + 1
    EndIf
    If MMEFastTravelProduction.ResolveMode(-1, 1) != 1
        result[1] = result[1] + 1
    EndIf
    If MMEFastTravelProduction.ResolveMode(-1, 0) != 0
        result[1] = result[1] + 1
    EndIf
    If MMEFastTravelProduction.ResolveMode(2, 1) != 2
        result[1] = result[1] + 1
    EndIf
    Return result
EndFunction
