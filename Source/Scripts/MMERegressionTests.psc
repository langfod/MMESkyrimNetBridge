Scriptname MMERegressionTests Hidden

; One entry point for all developer suites. Each suite uses isolated fixtures.
String Function RunAll() Global
    If !MMEDevQuickStart.Enabled()
        Return "Dev Quick Start is required."
    EndIf
    Int[] soreness = MMENippleSorenessTests.RunSuite()
    Int[] mimic = MMEMimicAlertTests.Run()
    Int[] targets = MMETrapTargetTests.Run()
    Int[] rescue = RunVendorRescueSuite()
    Int failed = rescue[1] + soreness[1] + mimic[1] + targets[1]
    Int total = rescue[0] + soreness[0] + mimic[0] + targets[0]
    String result = "Regression tests: " + (total - failed) + " passed, " + failed + " failed."
    MMELog.MasterDiagnostic("[MME Regression] " + result)
    Return result
EndFunction

; Truth table for the production profession rule; no live actors are changed.
Int[] Function RunVendorRescueSuite() Global
    Int[] result = new Int[2]
    Int mask = 0
    While mask < 16
        Bool merchant = mask >= 8
        Bool smith = mask % 8 >= 4
        Bool alchemist = mask % 4 >= 2
        Bool wizard = mask % 2 == 1
        Bool expected = mask > 8
        If MMETrapArmorDialogue.ProfessionQualifies(merchant, smith, alchemist, wizard) != expected
            result[1] = result[1] + 1
            MMELog.MasterDiagnostic("[MME Regression] vendor rescue faction case failed | mask=" + mask)
        EndIf
        result[0] = result[0] + 1
        mask += 1
    EndWhile
    Int armorClass = 0
    While armorClass <= 5
        Bool supported = armorClass == 2 || armorClass == 3 || armorClass == 4
        If MMETrapArmorDialogue.SupportedClass(armorClass) != supported
            result[1] = result[1] + 1
            MMELog.MasterDiagnostic("[MME Regression] vendor rescue armor case failed | class=" + armorClass)
        EndIf
        result[0] = result[0] + 1
        armorClass += 1
    EndWhile
    Return result
EndFunction
