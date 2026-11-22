Scriptname MMEDungeonTrapReactions Hidden

; One bounded scan per confirmed stage. Talking never acquires animation controls.
Bool Function IsWitness(Actor candidate, Actor subject) Global
    If candidate == None || candidate == subject || candidate == Game.GetPlayer()
        Return False
    EndIf
    If candidate.IsChild() || candidate.IsDead() || candidate.IsDisabled() || candidate.IsUnconscious() || !candidate.Is3DLoaded() || candidate.GetSleepState() != 0
        Return False
    EndIf
    If candidate.GetParentCell() != subject.GetParentCell() || candidate.GetDistance(subject) > 1500.0 || candidate.IsHostileToActor(subject) || candidate.IsHostileToActor(Game.GetPlayer())
        Return False
    EndIf
    Keyword npcType = Game.GetFormFromFile(0x013794, "Skyrim.esm") as Keyword
    If npcType == None || !candidate.HasKeyword(npcType)
        Return False
    EndIf
    Return candidate.GetCurrentScene() == None && !candidate.IsInDialogueWithPlayer() && !candidate.IsInCombat() && MMEAnimationSafety.GetOwner(candidate) == ""
EndFunction
Actor Function Witness(Actor subject) Global
    If subject == None
        Return None
    EndIf
    Actor[] nearby = MMEExtensionsNative.GetNearbyActors(3000.0)
    Actor chosen = None
    Float nearest = 999999.0
    Bool follower = False
    Int count = 0
    Int i = 0
    While i < nearby.Length
        Actor candidate = nearby[i]
        If IsWitness(candidate, subject)
            count += 1
            Float distance = candidate.GetDistance(subject)
            Bool teammate = candidate.IsPlayerTeammate()
            If chosen == None || (teammate && !follower) || (teammate == follower && distance < nearest)
                chosen = candidate
                nearest = distance
                follower = teammate
            EndIf
        EndIf
        i += 1
    EndWhile
    MMELog.MasterDiagnostic("[MME Dungeon Reaction] witnesses | victim=" + subject + " | eligible=" + count + " | selected=" + chosen)
    Return chosen
EndFunction
Function Publish(Actor subject, String fact, Bool completed = False) Global
    If subject == None || subject.IsDead() || subject.IsDisabled() || subject.IsChild() || MMENarrationText.IsBlank(fact)
        Return
    EndIf
    Actor speaker = Witness(subject)
    String stage = "capture"
    String role = "observer"
    If completed
        stage = "release"
        If speaker == None && subject != Game.GetPlayer() && !subject.IsUnconscious() && subject.Is3DLoaded() && subject.GetSleepState() == 0
            speaker = subject
            role = "self"
        EndIf
    EndIf
    Int result = -1
    If speaker == None
        ; Silent history preserves the event even when no NPC can react.
        result = SkyrimNetApi.RegisterPersistentEvent(fact, subject, None)
        MMELog.MasterDiagnostic("[MME Dungeon Reaction] history | stage=" + stage + " | victim=" + subject + " | reason=no eligible speaker | result=" + result)
        If result != 0
            Alarm(subject, stage)
        EndIf
        Return
    EndIf
    String eventText = ""
    If role == "observer"
        eventText = "[MME dungeon witness] " + MMEDialogueKnowledge.AppendObserver(fact, speaker)
    Else
        eventText = MMEDialogueKnowledge.Append(fact, speaker)
    EndIf
    ; A nonempty DirectNarration already records the fact: one history write.
    ; Address the player: an NPC victim as listener invites an automatic reply.
    result = SkyrimNetApi.DirectNarration(eventText, speaker, Game.GetPlayer())
    MMELog.MasterDiagnostic("[MME Dungeon Reaction] reaction | stage=" + stage + " | victim=" + subject + " | speaker=" + speaker + " | listener=player | role=" + role + " | result=" + result)
    If result != 0
        Int historyResult = SkyrimNetApi.RegisterPersistentEvent(fact, subject, None)
        MMELog.MasterDiagnostic("[MME Dungeon Reaction] history fallback | stage=" + stage + " | result=" + historyResult)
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
