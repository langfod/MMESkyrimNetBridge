Scriptname MMEShoutBreastfeedingBridge Hidden

; Core-owned voice-slot power. No optional plugin or patch marker.
Bool Function IsDetected() Global
    Return IsAvailable()
EndFunction

Bool Function IsAvailable() Global
    Return (Game.GetFormFromFile(0x0009E1, "MMEAlert.esp") as Spell) != None
EndFunction

Bool Function IsEnabled() Global
    Return IsAvailable() && MMEAlertsController.IsExtensionsEnabled() && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableShoutBreastfeeding", 1) == 1
EndFunction

Bool Function Safe(Actor subject) Global
    Return subject != None && !subject.IsDead() && !subject.IsDisabled() && !subject.IsDeleted() && !subject.IsChild() && subject.Is3DLoaded()
EndFunction

; Ordinary adult women may offer through the shout without MME conversion.
Bool Function IsSourceEligible(Actor sourceActor, String caller) Global
    If MMEExtensionsAPI.IsMilkMaid(sourceActor)
        Return True
    EndIf
    If caller != "Shout" || !Safe(sourceActor)
        Return False
    EndIf
    ActorBase sourceBase = sourceActor.GetActorBase()
    Return sourceBase != None && sourceBase.GetSex() == 1
EndFunction

; Called by the player alias on actual casts, including casts that miss a target.
Function OnPlayerCast(Form castForm) Global
    If !IsEnabled() || castForm == None || castForm != Game.GetFormFromFile(0x0009E1, "MMEAlert.esp")
        Return
    EndIf
    MMELog.MasterDiagnostic("[MME Shout BF] player cast observed | waiting for target effect")
    MMEReactionSounds.PlayPresentationHighMoan(Game.GetPlayer(), "Shout Cast")
EndFunction

; Safety is independent of the reward master. Never remove then re-equip a lock.
Bool Function CanStrip(Actor subject) Global
    If MMETimedArmorLock.IsLocked(subject)
        MMELog.MasterDiagnostic("[MME Shout BF] stripping skipped | actor=" + subject + " | timed armor lock active")
        Return False
    EndIf
    Return True
EndFunction

Function Feedback(Actor npc, Bool reversed) Global
    If !IsEnabled() || !Safe(npc)
        Return
    EndIf
    String route = "player_suckles_npc"
    If reversed
        route = "npc_suckles_player"
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableShoutBreastfeedingNotifications", 1) == 1
        String line = MMETextPool.Pick("MMEAlerts/ShoutBreastfeedingNotifications", route, "", npc, "shout startup")
        If line != ""
            Debug.Notification(MMENarrationText.Render(line, "actor", MMEThoughts.ResolveActorName(npc)))
        EndIf
    EndIf
EndFunction

; Compatibility no-op: an older saved stack must not award duplicate bonuses.
Function Complete(Actor source, Actor drinker, Float elapsed) Global
EndFunction

; Save-compatible no-ops: old init/load/Maid-creation stacks cannot grant powers.
Function RecoverAndLearn() Global
EndFunction

Function Learn() Global
EndFunction

; Called only after a confirmed ordinary milk transaction. Lactacid and
; synthetic breastfeeding equips are deliberately not ordinary milk drinks.
Function LearnFromMilkDrink(Actor drinker, Int drinkKind) Global
    If drinker != Game.GetPlayer() || (drinkKind != 1 && drinkKind != 3)
        Return
    EndIf
    If !IsEnabled() || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableShoutBreastfeedingLearning", 1) != 1
        Return
    EndIf
    Spell power = Game.GetFormFromFile(0x0009E1, "MMEAlert.esp") as Spell
    If power == None
        Alarm(drinker, "missing shout spell")
        Return
    EndIf
    If !drinker.HasSpell(power) && drinker.AddSpell(power, False)
        If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableShoutBreastfeedingNotifications", 1) == 1
            String line = MMETextPool.Pick("MMEAlerts/ShoutBreastfeedingNotifications", "shout_learned", "", drinker, "shout learned")
            If line != ""
                Debug.Notification(line)
            EndIf
        EndIf
        MMELog.MasterDiagnostic("[MME Shout BF] player learned shout from milk drink | kind=" + drinkKind)
    EndIf
EndFunction

Function Alarm(Actor subject, String reason) Global
    String alarmKey = "MMEExtensions.Shout.Alarm." + reason
    Float now = Utility.GetCurrentRealTime()
    Float last = StorageUtil.GetFloatValue(None, alarmKey, -100.0)
    If now < last || now - last >= 60.0
        StorageUtil.SetFloatValue(None, alarmKey, now)
        MMELog.Alarm("[MME Shout BF] failure | actor=" + subject + " | reason=" + reason)
    EndIf
EndFunction

Function Begin(Actor participant) Global
    Actor playerActor = Game.GetPlayer()
    If !IsEnabled() || !Safe(participant) || !Safe(playerActor) || participant == playerActor
        MMELog.MasterDiagnostic("[MME Shout BF] target effect skipped | disabled, unavailable or self target | target=" + participant)
        Return
    EndIf
    Actor source = participant
    Actor recipient = playerActor
    If playerActor.IsSneaking()
        source = playerActor
        recipient = participant
    EndIf
    MMEDebug service = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEDebug
    If service == None
        Alarm(participant, "missing shared breastfeeding service")
        Return
    EndIf
    Int requestID = service.RequestBreastfeeding(source, recipient, "Shout")
    MMELog.MasterDiagnostic("[MME Shout BF] core power request=" + requestID + " | source=" + source + " | drinker=" + recipient)
EndFunction
