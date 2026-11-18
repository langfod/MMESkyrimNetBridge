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
    If !IsEnabled() || castForm == None
        Return
    EndIf
    If castForm == Game.GetFormFromFile(0x0009E1, "MMEAlert.esp")
        PlayCastMoan(1)
    ElseIf castForm == Game.GetFormFromFile(0x000B00, "MMEAlert.esp")
        MMELog.MasterDiagnostic("[MME Shout BF] player shout cast observed | waiting for tier effect")
    EndIf
EndFunction

Function PlayCastMoan(Int tier) Global
    ; Saved function name retained; presentation is vanilla wind, no moan.
    If !IsEnabled() || tier < 1 || tier > 3
        Return
    EndIf
    PlayTierMoan(tier)
    Spell wind = Game.GetFormFromFile(0x000B19, "MMEAlert.esp") as Spell
    If wind == None
        Alarm(Game.GetPlayer(), "wind presentation spell missing")
        Return
    EndIf
    wind.Cast(Game.GetPlayer())
    MMELog.MasterDiagnostic("[MME Shout BF] wind release | tier=" + tier + " | damage=0 | force=0")
EndFunction

; Safety is independent of the reward master. Never remove then re-equip a lock.
Bool Function CanStrip(Actor subject) Global
    If subject == None || MMETimedArmorLock.IsLocked(subject)
        Return False
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None
        Return False
    EndIf
    ; Bounded, event-only check. One protected item leaves the actor clothed;
    ; no temporary global keyword edits or unverified remove/re-equip cycle.
    Armor[] checked = new Armor[32]
    Int seen = 0
    Int slot = 30
    While slot <= 61
        Armor item = subject.GetWornForm(Armor.GetMaskForSlot(slot)) as Armor
        If item != None && checked.Find(item) < 0
            checked[seen] = item
            seen += 1
            If MMEArmorScript.GetMMEArmorProtectionReason(milkController, item, "group shout", subject) != "" || !MMEArmorScript.IsStripSafeByFramework(milkController, item)
                MMELog.MasterDiagnostic("[MME Group Shout] stripping skipped | actor=" + subject + " | protected equipment=" + item)
                Return False
            EndIf
            If Game.GetModByName("OStim.esp") != 255
                Keyword noStrip = Game.GetFormFromFile(0x000DB1, "OStim.esp") as Keyword
                If noStrip == None || item.HasKeyword(noStrip)
                    MMELog.MasterDiagnostic("[MME Group Shout] stripping skipped | actor=" + subject + " | OStim protected equipment=" + item)
                    Return False
                EndIf
            EndIf
        EndIf
        slot += 1
    EndWhile
    Return True
EndFunction

Function Feedback(Actor npc, Bool reversed) Global
    If !IsEnabled() || !Safe(npc)
        Return
    EndIf
    MMEBreastfeedingSession worker = MMEGroupShoutController.WorkerForActor(npc)
    If worker != None && worker.SourceActor != Game.GetPlayer() && worker.DrinkerActor != Game.GetPlayer()
        If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableShoutBreastfeedingNotifications", 1) == 1
            String pairLine = MMELocalization.Text("{actor} and {target} share a little milk break.")
            Debug.Notification(MMENarrationText.Render(pairLine, "actor", MMEThoughts.ResolveActorName(worker.SourceActor), "target", MMEThoughts.ResolveActorName(worker.DrinkerActor)))
        EndIf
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
    Shout voice = Game.GetFormFromFile(0x000B00, "MMEAlert.esp") as Shout
    If voice != None && !drinker.HasSpell(voice) && GrantShout()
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
    ; Keep 1.6.0's hit target and standing/sneaking roles; prepare exactly one
    ; pair so ordinary sitting/drinking can yield just like an area shout.
    If !IsEnabled() || !Safe(participant) || participant == Game.GetPlayer()
        Return
    EndIf
    MMEGroupShoutController group = MMEGroupShoutController.Get()
    If group == None
        Alarm(participant, "single-target preparation controller missing")
        Return
    EndIf
    group.Cast(1, participant)
EndFunction

Function MigrateLearnedShout() Global
    If !IsEnabled()
        MMELog.MasterDiagnostic("[MME Shout BF] migration skipped | shout disabled")
        Return
    EndIf
    Actor playerActor = Game.GetPlayer()
    Spell legacy = Game.GetFormFromFile(0x0009E1, "MMEAlert.esp") as Spell
    Shout voice = Game.GetFormFromFile(0x000B00, "MMEAlert.esp") as Shout
    If voice == None || (!playerActor.HasSpell(legacy) && !playerActor.HasSpell(voice))
        Return
    EndIf
    GrantShout()
    If playerActor.HasSpell(voice) && playerActor.HasSpell(legacy)
        playerActor.RemoveSpell(legacy)
    EndIf
EndFunction

Bool Function GrantShout() Global
    If !IsEnabled()
        Return False
    EndIf
    Shout voice = Game.GetFormFromFile(0x000B00, "MMEAlert.esp") as Shout
    If voice == None
        Alarm(Game.GetPlayer(), "three-stage shout record missing")
        Return False
    EndIf
    Int repairedWords = 0
    Bool alreadyOwned = Game.GetPlayer().HasSpell(voice)
    Int i = 0
    While i < 3
        WordOfPower word = Game.GetFormFromFile(0x000B01 + i, "MMEAlert.esp") as WordOfPower
        If word == None
            Alarm(Game.GetPlayer(), "shout word missing")
            Return False
        EndIf
        If !Game.IsWordUnlocked(word)
            Game.TeachWord(word)
            Game.UnlockWord(word)
            repairedWords += 1
        EndIf
        i += 1
    EndWhile
    If !Game.GetPlayer().HasSpell(voice)
        Game.GetPlayer().AddShout(voice)
    EndIf
    MMELog.MasterDiagnostic("[MME Shout BF] grant checked | repaired words=" + repairedWords + " | already owned=" + alreadyOwned)
    Return Game.GetPlayer().HasSpell(voice)
EndFunction

; Release sound follows charge tier; wind remains an independent presentation.
Function PlayTierMoan(Int tier) Global
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableReactionSounds", 1) != 1
        MMELog.MasterDiagnostic("[MME Shout BF] tier moan skipped | sound master disabled")
        Return
    EndIf
    Sound reaction = MMEReactionSounds.Resolve(Game.GetPlayer(), 0x000853 + tier)
    If reaction == None
        Alarm(Game.GetPlayer(), "tier moan marker missing")
        Return
    EndIf
    Int instance = reaction.Play(Game.GetPlayer())
    If instance > 0
        Sound.SetInstanceVolume(instance, JsonUtil.GetFloatValue("/MMEAlerts/Settings", "reactionSoundVolume", 100.0) / 100.0)
    EndIf
    MMELog.MasterDiagnostic("[MME Shout BF] tier moan | tier=" + tier + " | instance=" + instance)
EndFunction
