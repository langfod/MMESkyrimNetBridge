Scriptname MMETrapChance Hidden

; One admission roll, using the actual retained victim before any trap effects.
; Original MME storage is authoritative; no idle cache, actor scan or milk writes.
Float Function Scale(Float baseChance, Float current, Float maximum, Int strength) Global
    If baseChance < 0.0
        baseChance = 0.0
    ElseIf baseChance > 100.0
        baseChance = 100.0
    EndIf
    If strength < 0
        strength = 0
    ElseIf strength > 100
        strength = 100
    EndIf
    If maximum <= 0.0 || current < 0.0
        Return baseChance
    EndIf
    Float fullness = current / maximum
    If fullness > 1.0
        fullness = 1.0
    EndIf
    Float result = baseChance * (1.0 + fullness * strength / 100.0)
    If result > 100.0
        result = 100.0
    EndIf
    Return result
EndFunction

Bool Function Roll(Float baseChance, Actor victim, String route, String chest, Bool bypass = False) Global
    Int strength = JsonUtil.GetIntValue("/MMEAlerts/Settings", "trapMilkFullnessBonusPercent", 100)
    Float current = -1.0
    Float maximum = -1.0
    Bool maid = False
    If victim != None
        MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
        maid = MMEArmorScript.IsValidMilkMaid(victim, milk)
        If maid && strength > 0 && !bypass
            current = StorageUtil.GetFloatValue(victim, "MME.MilkMaid.MilkCount", -1.0)
            maximum = StorageUtil.GetFloatValue(victim, "MME.MilkMaid.MilkMaximum", -1.0)
            ; Same missing-capacity repair as the original getter, only on demand.
            If !StorageUtil.HasFloatValue(victim, "MME.MilkMaid.MilkMaximum")
                maximum = MME_Storage.getMilkMaximum(victim)
            EndIf
            If current < 0.0 || maximum <= 0.0
                If StorageUtil.GetIntValue(victim, "MME.TrapChance.InvalidAlarm", 0) == 0
                    MMELog.Alarm("[MME Trap Chance] FAILURE: invalid maid milk/capacity, using base chance | actor=" + victim + " | route=" + route + " | chest=" + chest + " | milk=" + current + "/" + maximum)
                    StorageUtil.SetIntValue(victim, "MME.TrapChance.InvalidAlarm", 1)
                EndIf
            Else
                StorageUtil.UnsetIntValue(victim, "MME.TrapChance.InvalidAlarm")
            EndIf
        EndIf
    EndIf
    Float chance = Scale(baseChance, current, maximum, strength)
    Float draw = -1.0
    Bool passed = bypass || chance >= 100.0
    If !bypass && chance > 0.0 && chance < 100.0
        draw = Utility.RandomFloat(0.0, 100.0)
        passed = draw < chance
    EndIf
    MMELog.MasterDiagnostic("[MME Trap Chance] roll | route=" + route + " | chest=" + chest + " | actor=" + victim + " | maid=" + maid + " | milk=" + current + "/" + maximum + " | strength=" + strength + " | base=" + baseChance + " | final=" + chance + " | roll=" + draw + " | bypass=" + bypass + " | result=" + passed)
    Return passed
EndFunction
