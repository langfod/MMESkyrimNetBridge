Scriptname MMEDungeonTrapReactions Hidden

; One factual event per confirmed stage. SkyrimNet owns speaker selection and conversation.
Bool Function NarrationEnabled(Bool completed) Global
    If completed
        Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapReleaseNarration", 0) == 1
    EndIf
    Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapNarration", 1) == 1
EndFunction

Function Publish(Actor subject, String fact, Bool completed = False) Global
    If subject == None || subject.IsDead() || subject.IsDisabled() || subject.IsChild() || MMENarrationText.IsBlank(fact)
        Return
    EndIf
    String stage = "capture"
    String tag = "[MME dungeon capture] "
    If completed
        stage = "release"
        tag = "[MME dungeon release] "
    EndIf
    If !NarrationEnabled(completed)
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
