Scriptname MMEMovementSounds Hidden

; Stable saved routes: 0 low walk, 1 low sprint, 2 high walk, 3 high sprint.
; New jogging routes append: 4 low jog, 5 high jog. Never reinterpret old keys.
; Sound IDs remain stable in the catalog. Full-capacity routes append 6/7/8.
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
    If maximum > 0.0 && current >= maximum
        Return 6
    EndIf
    If maximum > 0.0 && current >= maximum * Threshold() / 100.0
        Return 2
    EndIf
    Return 0
EndFunction

Int Function Route(Actor player, Float current, Float maximum) Global
    Int result = BaseRoute(current, maximum)
    If result == 6
        If player.IsSneaking()
            Return 6
        ElseIf player.IsSprinting()
            Return 8
        ElseIf player.IsRunning()
            Return 7
        EndIf
        Return 6
    EndIf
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
        Return 6
    ElseIf route == 2
        Return 1
    ElseIf route == 3
        Return 5
    ElseIf route == 4
        Return 4
    ElseIf route == 5
        Return 2
    ElseIf route == 6
        Return 10
    ElseIf route == 7
        Return 11
    ElseIf route == 8
        Return 12
    EndIf
    Return 3
EndFunction

; Once-only upgrade: explicit full-tier keys always win. Untouched legacy
; defaults keep the new full-tier family; custom Off/volume values carry over.
Function MigrateFullRoutes() Global
    String file = "/MMEAlerts/Settings"
    If JsonUtil.GetIntValue(file, "movementFullRouteMigration", 0) == 1
        Return
    EndIf
    Int full = 6
    While full < 9
        Int old = 2
        If full == 7
            old = 5
        ElseIf full == 8
            old = 3
        EndIf
        If !JsonUtil.HasIntValue(file, Key(full, "Selection")) && JsonUtil.HasIntValue(file, Key(old, "Selection"))
            Int choice = JsonUtil.GetIntValue(file, Key(old, "Selection"), DefaultSelection(old))
            If choice >= 0 && choice != DefaultSelection(old)
                JsonUtil.SetIntValue(file, Key(full, "Selection"), choice)
                MMELog.MasterDiagnostic("[MME Movement Catalog] inherited custom selection | old=" + old + " | full=" + full + " | choice=" + choice)
            EndIf
        EndIf
        If !JsonUtil.HasFloatValue(file, Key(full, "Volume")) && JsonUtil.HasFloatValue(file, Key(old, "Volume"))
            Float volume = JsonUtil.GetFloatValue(file, Key(old, "Volume"), 100.0)
            JsonUtil.SetFloatValue(file, Key(full, "Volume"), volume)
            MMELog.MasterDiagnostic("[MME Movement Catalog] inherited saved volume | old=" + old + " | full=" + full + " | volume=" + volume)
        EndIf
        full += 1
    EndWhile
    JsonUtil.SetIntValue(file, "movementFullRouteMigration", 1)
    JsonUtil.Save(file)
    Invalidate()
    MMELog.MasterDiagnostic("[MME Movement Catalog] full-route settings migration complete")
EndFunction

Int Function Selection(Int route) Global
    Int choice = JsonUtil.GetIntValue("/MMEAlerts/Settings", Key(route, "Selection"), DefaultSelection(route))
    If choice < 0
        Return DefaultSelection(route)
    EndIf
    ; Do not overwrite missing/retired saved IDs. Native playback safely mutes
    ; unresolved IDs and reports a deduplicated alarm; reinstall restores choice.
    Return choice
EndFunction

String Function Name(Int choice) Global
    Return MMELocalization.Text(MMEExtensionsNative.GetMovementSoundName(choice))
EndFunction

Sound Function Resolve(Int choice) Global
    Return MMEExtensionsNative.GetMovementSoundForm(choice)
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
    If MMEExtensionsNative.GetMovementAudioAPIVersion() < 2
        If StorageUtil.GetIntValue(None, "MME.Movement.Catalog.APIAlarm", 0) == 0
            StorageUtil.SetIntValue(None, "MME.Movement.Catalog.APIAlarm", 1)
            MMELog.Alarm("[MME Movement Catalog] failure | native API v2 required; update the winning DLL and scripts together")
        EndIf
        Return
    EndIf
    String cache = "MME.Movement.Config.Player"
    If npc
        cache = "MME.Movement.Config.NPC"
    EndIf
    Int session = MMEExtensionsNative.GetMovementSlapSession()
    Int[] choices = StorageUtil.IntListToArray(None, cache + ".Choices")
    Float[] gains = StorageUtil.FloatListToArray(None, cache + ".Gains")
    Float[] sneakGains = StorageUtil.FloatListToArray(None, cache + ".Sneak")
    If StorageUtil.GetIntValue(None, cache + ".Session", -1) != session || choices.Length != 9 || gains.Length != 9 || sneakGains.Length != 9
        choices = new Int[9]
        gains = new Float[9]
        sneakGains = new Float[9]
        Int i = 0
        While i < 9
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

; Menu indexes are presentation only; JSON stores the stable catalog sound ID.
Int Function RoutePace(Int route) Global
    If route == 0 || route == 2 || route == 6
        Return 0
    ElseIf route == 4 || route == 5 || route == 7
        Return 1
    ElseIf route == 1 || route == 3 || route == 8
        Return 2
    EndIf
    Return -1
EndFunction

Int Function MenuIndex(Int soundID) Global
    Int[] soundIDs = MMEExtensionsNative.GetMovementSoundIDs()
    Int index = soundIDs.Find(soundID)
    If index < 0
        Return 0
    EndIf
    Return index
EndFunction
