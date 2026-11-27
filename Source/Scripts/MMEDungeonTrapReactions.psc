Scriptname MMEDungeonTrapReactions Hidden

; One factual event per confirmed stage. SkyrimNet owns speaker selection and conversation.
String Function EffectKey(Int kind, String effect) Global
    If kind == 1
        Return "wormTrap" + effect
    ElseIf kind == 2
        Return "mimicTrap" + effect
    EndIf
    Return "attachmentTrap" + effect
EndFunction

Bool Function EffectEnabled(Int kind, String effect, Int initial = 1, String settings = "/MMEAlerts/Settings") Global
    If kind != 3 || effect != "Stories"
        initial = JsonUtil.GetIntValue(settings, "enableDungeonTrap" + effect, initial)
    EndIf
    Return JsonUtil.GetIntValue(settings, EffectKey(kind, effect), initial) == 1
EndFunction

Function MigrateEffects() Global
    String settings = "/MMEAlerts/Settings"
    If JsonUtil.GetIntValue(settings, "trapEffectSettingsMigrated", 0) == 1
        Return
    EndIf
    String[] effects = new String[6]
    effects[0] = "Milk"
    effects[1] = "Stories"
    effects[2] = "Notifications"
    effects[3] = "Stripping"
    effects[4] = "Narration"
    effects[5] = "ReleaseNarration"
    Int kind = 1
    While kind <= 3
        Int i = 0
        While i < effects.Length
            String effect = effects[i]
            String settingName = EffectKey(kind, effect)
            If (kind != 3 || effect == "Stories" || effect == "Narration") && !JsonUtil.HasIntValue(settings, settingName)
                Bool enabled = EffectEnabled(kind, effect, (i != 5) as Int)
                JsonUtil.SetIntValue(settings, settingName, enabled as Int)
            EndIf
            i += 1
        EndWhile
        kind += 1
    EndWhile
    JsonUtil.SetIntValue(settings, "trapEffectSettingsMigrated", 1)
    JsonUtil.Save(settings, False)
    MMELog.MasterDiagnostic("[MME Trap Settings] migrated separate mimic, worm and attachment settings")
EndFunction

Bool Function NarrationEnabled(Bool completed, Int kind = 2) Global
    If completed
        Return EffectEnabled(kind, "ReleaseNarration", 0)
    EndIf
    Return EffectEnabled(kind, "Narration")
EndFunction

Function Publish(Actor subject, String fact, Bool completed = False, Int kind = 2) Global
    If subject == None || subject.IsDead() || subject.IsDisabled() || subject.IsChild() || MMENarrationText.IsBlank(fact)
        Return
    EndIf
    String stage = "capture"
    String tag = "[MME dungeon capture] "
    If StringUtil.Find(fact, "[MME mimic volunteer]") == 0
        stage = "volunteer"
        tag = ""
    EndIf
    If completed
        stage = "release"
        tag = "[MME dungeon release] "
    EndIf
    If !NarrationEnabled(completed, kind)
        Int historyOnlyResult = SkyrimNetApi.RegisterPersistentEvent(fact, subject, None)
        MMELog.MasterDiagnostic("[MME Dungeon Reaction] history only | stage=" + stage + " | victim=" + subject + " | narration=toggle off | result=" + historyOnlyResult)
        If historyOnlyResult != 0
            Alarm(subject, stage)
        EndIf
        Return
    EndIf
    MMEActorPromptState.Refresh(subject)
    StorageUtil.SetStringValue(None, "MME.Prompt.ReactionStyle", MMEDialogueKnowledge.ForRequest(None, "dungeon scene"))
    ; The target reference identifies the victim even when display names repeat.
    ; Facts name the victim. Instructions stay in the scoped system prompt, never in the event.
    ; Nonempty DirectNarration persists this fact and asks SkyrimNet to carry the scene forward.
    Int result = SkyrimNetApi.DirectNarration(tag + fact, None, subject)
    MMELog.MasterDiagnostic("[MME Dungeon Reaction] scene request | stage=" + stage + " | victim=" + subject + " | speakers=SkyrimNet automatic | narration=opening requested | result=" + result)
    If result != 0
        Int historyResult = SkyrimNetApi.RegisterPersistentEvent(fact, subject, None)
        MMELog.MasterDiagnostic("[MME Dungeon Reaction] history fallback | stage=" + stage + " | victim=" + subject + " | result=" + historyResult)
        If historyResult != 0
            Alarm(subject, stage)
        EndIf
    EndIf
EndFunction

Function Alarm(Actor subject, String stage) Global
    String alarmKey = "MME.DungeonReaction.Failure." + stage
    Int epoch = MMEExtensionsNative.GetMovementSlapSession()
    If StorageUtil.GetIntValue(None, alarmKey, -1) != epoch
        StorageUtil.SetIntValue(None, alarmKey, epoch)
        MMELog.Alarm("[MME Dungeon Reaction] operation=publish event | victim=" + subject + " | stage=" + stage + " | reason=SkyrimNet reaction/history request failed")
    EndIf
EndFunction
