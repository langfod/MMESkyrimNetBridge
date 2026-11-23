Scriptname MMERegressionTests Hidden

; One entry point for all developer suites. Each suite uses isolated fixtures.
String Function RunAll() Global
    If !MMEDevQuickStart.Enabled()
        Return "Dev Quick Start is required."
    EndIf
    Int failed = MMENippleSorenessTests.Run()
    String result = "Regression tests: " + (13 - failed) + " passed, " + failed + " failed."
    MMELog.MasterDiagnostic("[MME Regression] " + result)
    Return result
EndFunction
