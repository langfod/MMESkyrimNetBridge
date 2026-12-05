Scriptname MMENippleSorenessTests Hidden

; Return failure count. Keep fixtures local so a developer can repeat the suite on any save.
Int Function Run() Global
    Int[] result = RunSuite()
    Return result[1]
EndFunction

Int[] Function RunSuite() Global
    Int[] result = new Int[2]
    Int level = 1
    While level <= 4
        result[0] = result[0] + 1
        result[1] = result[1] + Check("nipple length by soreness level", Math.Floor(MMENippleSoreness.LengthForTier(level) * 100 + 0.5), Math.Floor((level - 1) * 100.0 / 3.0 + 0.5))
        level += 1
    EndWhile
    Int radius = 25
    While radius <= 100
        String expected = "MMEExtensions\\soreness" + radius + ".dds"
        If radius == 100
            expected = "MMEExtensions\\soreness.dds"
        EndIf
        result[0] = result[0] + 2
        result[1] = result[1] + Check("radius texture", (MMENippleSoreness.RadiusTexture(radius) == expected) as Int, 1)
        result[1] = result[1] + Check("prior radius slot", MMENippleSoreness.OwnsVisual(expected, expected, MMENippleSoreness.RadiusTexture(50)) as Int, 1)
        radius += 25
    EndWhile
    result[0] = result[0] + 1
    result[1] = result[1] + Check("new milking invalidates cleanup", MMENippleSoreness.CleanupStillCurrent(4, 5, True) as Int, 0)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("unloaded actor defers readback", MMENippleSoreness.CleanupStillCurrent(4, 4, False) as Int, 0)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("unchanged actor can verify", MMENippleSoreness.CleanupStillCurrent(4, 4, True) as Int, 1)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("foreign slot is protected", MMENippleSoreness.OwnsVisual("other.dds", "ours.dds", "ours.dds") as Int, 0)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("legacy visible residue", MMENippleSoreness.OwnsVisual("", "ours.dds", "ours.dds") as Int, 1)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("four hour wait", MMENippleSoreness.Recovered(2, 4.0, 1), 1)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("failed cleanup stays tracked", MMENippleSoreness.CanRetireVisual(True, False) as Int, 0)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("verified retry retires", MMENippleSoreness.CanRetireVisual(True, True) as Int, 1)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("dry completion", MMENippleSoreness.AfterCompletion(1), 2)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("maximum", MMENippleSoreness.AfterCompletion(4), 4)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("before recovery", MMENippleSoreness.Recovered(4, 0.99, 1), 4)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("one interval", MMENippleSoreness.Recovered(4, 1.0, 1), 3)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("time away", MMENippleSoreness.Recovered(4, 96.0, 24), 1)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("same feeding counted by MME", MMENippleSoreness.AlreadyCounted(True, 8, 9) as Int, 1)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("feeding without sidecar", MMENippleSoreness.AlreadyCounted(True, 8, 8) as Int, 0)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("unrelated actor history", MMENippleSoreness.AlreadyCounted(False, 0, 9) as Int, 0)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("second capped draw", MMENippleSoreness.CanDraw(True, 10.0, 10.04) as Int, 0)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("next hour available", MMENippleSoreness.CanDraw(True, 10.04, 10.04) as Int, 1)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("uncapped draw", MMENippleSoreness.CanDraw(False, 10.0, 10.04) as Int, 1)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("stale feedback", MMENippleSoreness.FeedbackCurrent(3, 2) as Int, 0)
    result[0] = result[0] + 1
    result[1] = result[1] + Check("same level still pending", MMENippleSoreness.FeedbackCurrent(3, 3) as Int, 1)
    Return result
EndFunction

Int Function Check(String label, Int actual, Int expected) Global
    If actual != expected
        MMELog.Alarm("[MME Regression] FAIL | soreness | " + label + " | expected=" + expected + " | actual=" + actual)
        Return 1
    EndIf
    MMELog.MasterDiagnostic("[MME Regression] PASS | soreness | " + label)
    Return 0
EndFunction
