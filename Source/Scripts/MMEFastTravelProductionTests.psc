Scriptname MMEFastTravelProductionTests Hidden

Int[] Function Run() Global
    Int[] result = new Int[2]
    result[0] = 11
    Float[] partial = MMEFastTravelProduction.JourneyYield(4.75, 10, 0, 100, False, False, 1, 0, 0)
    Float[] blocked = MMEFastTravelProduction.JourneyYield(4, 10, 95, 100, True, False, 1, 0, 0)
    Float[] empty = MMEFastTravelProduction.JourneyYield(0.75, 10, 0, 100, True, False, 1, 0, 0)
    Float[] quality = MMEFastTravelProduction.JourneyYield(4, 10, 0, 100, True, False, 1, 0, 100)
    If partial[0] != 4 || partial[1] != 0
        result[1] = result[1] + 1
    EndIf
    If blocked[0] != 0 || blocked[1] != 95
        result[1] = result[1] + 1
    EndIf
    If empty[0] != 0
        result[1] = result[1] + 1
    EndIf
    If quality[2] != 1 || quality[1] <= 0
        result[1] = result[1] + 1
    EndIf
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
