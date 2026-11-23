Scriptname MMENippleSorenessTests Hidden

; Return failure count. Keep fixtures local so a developer can repeat the suite on any save.
Int Function Run() Global
    Int failures = 0
    failures += Check("dry completion", MMENippleSoreness.AfterCompletion(1), 2)
    failures += Check("maximum", MMENippleSoreness.AfterCompletion(4), 4)
    failures += Check("before recovery", MMENippleSoreness.Recovered(4, 0.99, 1), 4)
    failures += Check("one interval", MMENippleSoreness.Recovered(4, 1.0, 1), 3)
    failures += Check("time away", MMENippleSoreness.Recovered(4, 96.0, 24), 1)
    failures += Check("same feeding counted by MME", MMENippleSoreness.AlreadyCounted(True, 8, 9) as Int, 1)
    failures += Check("feeding without sidecar", MMENippleSoreness.AlreadyCounted(True, 8, 8) as Int, 0)
    failures += Check("unrelated actor history", MMENippleSoreness.AlreadyCounted(False, 0, 9) as Int, 0)
    failures += Check("second capped draw", MMENippleSoreness.CanDraw(True, 10.0, 10.04) as Int, 0)
    failures += Check("next hour available", MMENippleSoreness.CanDraw(True, 10.04, 10.04) as Int, 1)
    failures += Check("uncapped draw", MMENippleSoreness.CanDraw(False, 10.0, 10.04) as Int, 1)
    failures += Check("stale feedback", MMENippleSoreness.FeedbackCurrent(3, 2) as Int, 0)
    failures += Check("same level still pending", MMENippleSoreness.FeedbackCurrent(3, 3) as Int, 1)
    Return failures
EndFunction

Int Function Check(String label, Int actual, Int expected) Global
    If actual != expected
        MMELog.Alarm("[MME Regression] FAIL | soreness | " + label + " | expected=" + expected + " | actual=" + actual)
        Return 1
    EndIf
    MMELog.MasterDiagnostic("[MME Regression] PASS | soreness | " + label)
    Return 0
EndFunction
