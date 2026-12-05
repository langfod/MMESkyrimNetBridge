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
    Int[] drink = RunDrinkRaceSuite()
    Int[] sounds = RunSoundSuite()
    MMEPatronEncounterController encounter = MMEPatronEncounterAPI.Get()
    Form[] noRoles = new Form[1]
    Int patronFailures = 0
    ; A missing or incompatible method returns None. This fixture must return True.
    If encounter == None || !encounter.MilkRole(None, None, noRoles)
        patronFailures = 1
        MMELog.MasterDiagnostic("[MME Regression] patron legacy menu call failed")
    EndIf
    Int[] travel = MMEFastTravelProductionTests.Run()
    Int failed = travel[1] + patronFailures + sounds[1] + drink[1] + rescue[1] + soreness[1] + mimic[1] + targets[1]
    Int total = travel[0] + 1 + sounds[0] + drink[0] + rescue[0] + soreness[0] + mimic[0] + targets[0]
    String result = "Regression tests: " + (total - failed) + " passed, " + failed + " failed."
    MMELog.MasterDiagnostic("[MME Regression] " + result)
    Return result
EndFunction

Int[] Function RunDrinkRaceSuite() Global
    Int[] result = new Int[2]
    result[0] = 2
    Race mannequin = Game.GetFormFromFile(0x10760A, "Skyrim.esm") as Race
    Race nord = Game.GetFormFromFile(0x013746, "Skyrim.esm") as Race
    If mannequin == None || !MMEForcedMilkDrink.IsMannequinRace(mannequin)
        MMELog.MasterDiagnostic("[MME Regression] drink race failed | expected mannequin classification | race=" + mannequin)
        result[1] = result[1] + 1
    EndIf
    If nord == None || MMEForcedMilkDrink.IsMannequinRace(nord)
        MMELog.MasterDiagnostic("[MME Regression] drink race failed | expected Nord classification | race=" + nord)
        result[1] = result[1] + 1
    EndIf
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

Int[] Function RunSoundSuite() Global
    Int[] result = new Int[2]
    result[0] = 13
    Int tier = 0
    While tier < 3
        Int marker = 0x854 + tier
        If MMEReactionSounds.FemaleVoiceMarker(marker, 1, True) != 0xE83 + tier
            result[1] = result[1] + 1
        EndIf
        If MMEReactionSounds.FemaleVoiceMarker(marker, 0, True) != marker
            result[1] = result[1] + 1
        EndIf
        If MMEReactionSounds.FemaleVoiceMarker(marker, 1, False) != marker
            result[1] = result[1] + 1
        EndIf
        tier += 1
    EndWhile
    If MMEReactionSounds.Allows(False, True)
        result[1] = result[1] + 1
    EndIf
    If MMEReactionSounds.Allows(True, False)
        result[1] = result[1] + 1
    EndIf
    If MMEReactionSounds.Allows(False, False)
        result[1] = result[1] + 1
    EndIf
    If !MMEReactionSounds.Allows(True, True)
        result[1] = result[1] + 1
    EndIf
    Return result
EndFunction
