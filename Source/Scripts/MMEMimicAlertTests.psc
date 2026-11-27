Scriptname MMEMimicAlertTests Hidden

; Isolated geometry, feedback, and volunteer-policy checks.
Int[] Function Run() Global
    Bool[] checks = new Bool[16]
    checks[0] = MMEMimicAlerts.InCone(300.0, 10.0)
    checks[1] = !MMEMimicAlerts.InCone(300.0, 22.0)
    checks[2] = !MMEMimicAlerts.InCone(2001.0, 0.0)
    checks[3] = !MMEMimicAlerts.InCone(300.0, 180.0)
    checks[4] = MMEMimicAlerts.WarnRoom(True, False)
    checks[5] = !MMEMimicAlerts.WarnRoom(True, True)
    checks[6] = !MMEMimicAlerts.WarnRoom(False, False)
    checks[7] = !MMEMimicAlerts.CanInvestigate(False, True)
    checks[8] = MMEMimicAlerts.ApproachStep(161.0, 6.75) == 0
    checks[9] = MMEMimicAlerts.ApproachStep(160.0, 6.75) == 1
    checks[10] = MMEMimicAlerts.ApproachStep(161.0, 7.0) == 2
    checks[11] = MMEMimicAlerts.ApproachStep(100.0, 7.0) == 1
    checks[12] = MMEMimicPlacement.WinsRoll(50, 50)
    checks[13] = !MMEMimicPlacement.WinsRoll(51, 50)
    checks[14] = !MMEMimicPlacement.WinsRoll(1, 0)
    checks[15] = MMEMimicPlacement.WinsRoll(100, 100)
    Int[] result = new Int[2]
    result[0] = checks.Length + 5
    result[1] = Check("mimic cooldown at 59 seconds", MMEMimicAlerts.CooldownReady(59.0) as Int, 0)
    result[1] = result[1] + Check("mimic cooldown at 60 seconds", MMEMimicAlerts.CooldownReady(60.0) as Int, 1)
    result[1] = result[1] + Check("mimic wins at 30", MMEMimicPlacement.WinsRoll(30, 30) as Int, 1)
    result[1] = result[1] + Check("mimic misses at 31", MMEMimicPlacement.WinsRoll(31, 30) as Int, 0)
    result[1] = result[1] + Check("field-wide volunteer radius", MMEMimicAlerts.VolunteerRadius() as Int, 5000)
    Int i = 0
    While i < checks.Length
        If !checks[i]
            result[1] = result[1] + 1
            MMELog.Alarm("[MME Regression] FAIL | mimic alerts | case=" + i)
        EndIf
        i += 1
    EndWhile
    Return result
EndFunction

Int Function Check(String label, Int actual, Int expected) Global
    If actual != expected
        MMELog.Alarm("[MME Regression] FAIL | " + label + " | expected=" + expected + " | actual=" + actual)
        Return 1
    EndIf
    Return 0
EndFunction
