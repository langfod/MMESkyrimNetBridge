Scriptname MMEMovementSounds Hidden

; Stable saved routes: 0 low walk, 1 low sprint, 2 high walk, 3 high sprint.
; New jogging routes append: 4 low jog, 5 high jog. Never reinterpret old keys.
; Sound IDs 0-4 remain unchanged; 5 faster slaps, 6 faster flops.
String Function Key(Int route, String suffix) Global
    Return "movementSound" + route + suffix
EndFunction

Int Function Threshold() Global
    Int value = JsonUtil.GetIntValue("/MMEAlerts/Settings", "movementSoundFlopThreshold", 50)
    If value < 0
        Return 0
    ElseIf value > 100
        Return 100
    EndIf
    Return value
EndFunction

Int Function BaseRoute(Float current, Float maximum) Global
    If maximum > 0.0 && current >= maximum * Threshold() / 100.0
        Return 2
    EndIf
    Return 0
EndFunction

Int Function Route(Actor player, Float current, Float maximum) Global
    Int result = BaseRoute(current, maximum)
    If player.IsSneaking()
        Return result
    ElseIf player.IsSprinting()
        Return result + 1
    ElseIf player.IsRunning()
        If result == 0
            Return 4
        EndIf
        Return 5
    EndIf
    Return result
EndFunction

Int Function DefaultSelection(Int route) Global
    If route == 1
        Return 5
    ElseIf route == 3
        Return 6
    ElseIf route == 4
        Return 2
    ElseIf route == 5
        Return 4
    ElseIf route == 2
        Return 3
    EndIf
    Return 1
EndFunction

Int Function Selection(Int route) Global
    Int choice = JsonUtil.GetIntValue("/MMEAlerts/Settings", Key(route, "Selection"), DefaultSelection(route))
    If choice < 0 || choice > 6
        Return DefaultSelection(route)
    EndIf
    Return choice
EndFunction

String Function Name(Int choice) Global
    If choice == 1
        Return MMELocalization.Text("Slow slaps")
    ElseIf choice == 2
        Return MMELocalization.Text("Fast slaps")
    ElseIf choice == 3
        Return MMELocalization.Text("Slow flops")
    ElseIf choice == 4
        Return MMELocalization.Text("Fast flops")
    ElseIf choice == 5
        Return MMELocalization.Text("Faster slaps")
    ElseIf choice == 6
        Return MMELocalization.Text("Faster flops")
    EndIf
    ; SkyUI stops reading a menu at "None" (case-insensitive). Choice 0 still
    ; means silence; only its display caption changes, never the saved ID.
    Return MMELocalization.Text("Off")
EndFunction

Sound Function Resolve(Int choice) Global
    Int formID = 0
    If choice == 1
        formID = 0x0008D4
    ElseIf choice == 2
        formID = 0x0008D6
    ElseIf choice == 3
        formID = 0x0008D8
    ElseIf choice == 4
        formID = 0x0008C5
    ElseIf choice == 5
        formID = 0x0009E3
    ElseIf choice == 6
        formID = 0x0009E5
    Else
        Return None
    EndIf
    Return Game.GetFormFromFile(formID, "MMEAlert.esp") as Sound
EndFunction

Float Function Gain(Int route, Bool sneaking) Global
    Return GainForActor(route, sneaking, False)
EndFunction

Float Function GainForActor(Int route, Bool sneaking, Bool npc) Global
    Float legacy = JsonUtil.GetFloatValue("/MMEAlerts/Settings", "movementSlapVolume", 100.0)
    Float value = JsonUtil.GetFloatValue("/MMEAlerts/Settings", Key(route, "Volume"), legacy)
    value *= JsonUtil.GetFloatValue("/MMEAlerts/Settings", "reactionSoundVolume", 100.0) / 100.0
    If sneaking
        value *= JsonUtil.GetFloatValue("/MMEAlerts/Settings", "movementSoundSneakVolume", 50.0) / 100.0
    EndIf
    If npc
        Float multiplier = JsonUtil.GetFloatValue("/MMEAlerts/Settings", "movementSoundNPCVolume", 100.0)
        If multiplier < 0.0
            multiplier = 0.0
        ElseIf multiplier > 200.0
            multiplier = 200.0
        EndIf
        value *= multiplier / 100.0
    EndIf
    ; Assets are the maximum reference level: half amplitude at user 100%.
    ; All multipliers combined cap at 200%, never exceeding the engine clamp.
    If value < 0.0
        value = 0.0
    ElseIf value > 200.0
        value = 200.0
    EndIf
    Return value / 200.0
EndFunction

; Eligibility is handled by callers; stationary maids stay registered for triggers.
Function Configure(Actor target, Int baseRoute, Bool npc) Global
    String cache = "MME.Movement.Config.Player"
    If npc
        cache = "MME.Movement.Config.NPC"
    EndIf
    Int session = MMEExtensionsNative.GetMovementSlapSession()
    Int[] choices = StorageUtil.IntListToArray(None, cache + ".Choices")
    Float[] gains = StorageUtil.FloatListToArray(None, cache + ".Gains")
    Float[] sneakGains = StorageUtil.FloatListToArray(None, cache + ".Sneak")
    If StorageUtil.GetIntValue(None, cache + ".Session", -1) != session || choices.Length != 6 || gains.Length != 6 || sneakGains.Length != 6
        choices = new Int[6]
        gains = new Float[6]
        sneakGains = new Float[6]
        Int i = 0
        While i < 6
            choices[i] = Selection(i)
            gains[i] = GainForActor(i, False, npc)
            sneakGains[i] = GainForActor(i, True, npc)
            i += 1
        EndWhile
        StorageUtil.IntListCopy(None, cache + ".Choices", choices)
        StorageUtil.FloatListCopy(None, cache + ".Gains", gains)
        StorageUtil.FloatListCopy(None, cache + ".Sneak", sneakGains)
        StorageUtil.SetIntValue(None, cache + ".Session", session)
    EndIf
    Bool polling = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMovementSoundPolling", 1) == 1
    Bool traceEnabled = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enablePapyrusTrace", 0) == 1
    MMEExtensionsNative.ConfigureMovementAudio(target, choices, gains, sneakGains, baseRoute, polling, traceEnabled)
EndFunction

Function Invalidate() Global
    StorageUtil.UnsetIntValue(None, "MME.Movement.Config.Player.Session")
    StorageUtil.UnsetIntValue(None, "MME.Movement.Config.NPC.Session")
EndFunction
