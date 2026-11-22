Scriptname MMEDialogueKnowledge Hidden

; Event-local speaker routing. Shared instruction cache contains no actor identity.
; No Skyrim.Net import, temporary actor flags, timers or JSON writes.
String Function ForRequest(Actor speaker, String route) Global
    MMEActorPromptState.Refresh(speaker)
    ; General lore belongs to Skyrim.Net knowledge packs, not request text.
    ; Actor identity remains in decorators; player lore is the user's choice.
    String guidance = MMENarrationText.GetRaw("Lore", "shared_guidance")
    If MMENarrationText.IsBlank(guidance)
        AlarmOnce("compose shared knowledge", speaker, "shared narration instructions were empty after normal default resolution")
        Return ""
    EndIf
    If StorageUtil.GetIntValue(None, "MMEExtensions.DialogueKnowledge.Alarm.compose shared knowledge", 0) != 0
        StorageUtil.SetIntValue(None, "MMEExtensions.DialogueKnowledge.Alarm.compose shared knowledge", 0)
    EndIf
    String output = guidance
    MMELog.MasterDiagnostic("[MME Dialogue Knowledge] compose | route=" + route + " | speaker=" + speaker + " | automatic speaker=" + (speaker == None) + " | characters=" + StringUtil.GetLength(output) + " | entry=Lore.shared_guidance | general lore=Skyrim.Net knowledge pack")
    Return output
EndFunction

String Function Append(String content, Actor speaker) Global
    If MMENarrationText.IsBlank(content)
        Return content
    EndIf
    ; Role travels WITH this event, never in a mutable actor flag. Shared values
    ; contain no actor identities; editing them may update queued reactions too.
    If StringUtil.Find(content, "[MME reaction:") == 0
        Return content
    EndIf
    Int legacy = StringUtil.Find(content, "Narration instructions:")
    If legacy == 0
        AlarmOnce("compose event", speaker, "event contained instructions without facts")
        Return ""
    EndIf
    If legacy > 0
        content = StringUtil.Substring(content, 0, legacy)
    EndIf
    StorageUtil.SetStringValue(None, "MME.Prompt.ReactionStyle", ForRequest(speaker, "DirectNarration"))
    StorageUtil.SetStringValue(None, "MME.Prompt.ReactionSelf", MMENarrationText.GetRaw("Common", "self_instructions"))
    StorageUtil.SetStringValue(None, "MME.Prompt.ReactionObserver", MMENarrationText.GetRaw("Common", "observer_instructions"))
    String mode = "observer"
    If speaker != None
        mode = "self"
    EndIf
    MMELog.MasterDiagnostic("[MME Dialogue Knowledge] event route | mode=" + mode + " | speaker=" + speaker + " | instructions=system submodule")
    Return "[MME reaction:" + mode + "] " + content
EndFunction

Actor Function SelfSpeaker(Actor affected) Global
    ; Keep player experiences on their existing observer/private-player paths.
    If affected == Game.GetPlayer()
        Return None
    EndIf
    Return affected
EndFunction

Bool Function IsInstructionEcho(String line) Global
    If StringUtil.Find(line, "Narration instructions:") >= 0 || StringUtil.Find(line, "Return one brief, first-person spoken line") >= 0 || StringUtil.Find(line, "[MME reaction:") >= 0 || StringUtil.Find(line, "source-specific milking experience") >= 0
        AlarmOnce("speech validation", None, "model returned narration instructions, playback suppressed")
        Return True
    EndIf
    Return False
EndFunction

Function AlarmOnce(String operation, Actor speaker, String reason) Global
    String alarmKey = "MMEExtensions.DialogueKnowledge.Alarm." + operation
    If StorageUtil.GetIntValue(None, alarmKey, 0) == 0
        StorageUtil.SetIntValue(None, alarmKey, 1)
        MMELog.Alarm("[MME Dialogue Knowledge] failure | operation=" + operation + " | speaker=" + speaker + " | reason=" + reason)
    EndIf
EndFunction

; The affected actor and the chosen observer are separate identities.
String Function AppendObserver(String content, Actor observer) Global
    MMEActorPromptState.Refresh(observer)
    Return Append(content, None)
EndFunction
