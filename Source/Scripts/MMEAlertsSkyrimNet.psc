Scriptname MMEAlertsSkyrimNet extends Quest

; ---------------------------------------------------------------------------
; Optional Skyrim.Net publication boundary
; ---------------------------------------------------------------------------
; This script owns all direct SkyrimNetApi calls. Gameplay scripts pass verified
; actors/events here, but every public entry point still rechecks the master
; toggle and optional plugin. Short-lived context events never call narration;
; DirectNarration paths are token-using, separately toggled, and cooldown-bound.

Bool Function IsAvailable() Global
    Return Game.GetModByName("SkyrimNet.esp") != 255
EndFunction

Function VoicePatronClosingLine(String line) Global
    If line != "" && IsAvailable() && IsExtensionsEnabled() && JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) == 1
        Int result = SkyrimNetApi.TriggerPlayerTTS(line)
        MMELog.MasterDiagnostic("[MME Patron Encounter] closing player TTS | result=" + result)
    EndIf
EndFunction

Bool Function IsExtensionsEnabled() Global
    Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMMEExtensions", 1) == 1
EndFunction

; One post-gameplay request for the HUD's focused wearer. No gameplay writes,
; drink events, extra scan, or timer registration belong in this helper.
Function NarrateTentacleEffect(Actor wearer, Float milkAdded, Int arousalBefore, Bool arousalSent, Bool diagnostic = False, Int tier = 0) Global
    String settingsFile = "/MMEAlerts/Settings"
    Bool enabled = JsonUtil.GetIntValue(settingsFile, "enableArmorInjectionNarration", 1) == 1
    Int chance = JsonUtil.GetIntValue(settingsFile, "armorInjectionNarrationChance", 100)
    If chance < 0
        chance = 0
    ElseIf chance > 100
        chance = 100
    EndIf
    String actorName = MMEThoughts.ResolveActorName(wearer)
    MMETentacleEffects.TraceDiagnostic(diagnostic, "narration | enabled=" + enabled + " | chance=" + chance + "% | wearer=" + actorName + " | milk delta=" + milkAdded + " | arousal event=" + arousalSent)
    If !enabled || !IsExtensionsEnabled()
        MMETentacleEffects.TraceDiagnostic(diagnostic, "narration skipped: feature or master disabled; roll not made")
        Return
    EndIf
    If wearer == None
        MMETentacleEffects.TraceDiagnostic(diagnostic, "narration skipped: no affected narration candidate; roll not made")
        Return
    EndIf
    If wearer.IsChild()
        MMETentacleEffects.TraceDiagnostic(diagnostic, "narration skipped: child actors cannot be speakers")
        Return
    EndIf
    Bool isPlayer = wearer == Game.GetPlayer()
    If isPlayer && JsonUtil.GetIntValue(settingsFile, "enableArmorInjectionPlayerNarration", 1) != 1
        MMETentacleEffects.TraceDiagnostic(diagnostic, "narration skipped: player narration disabled; roll not made")
        Return
    EndIf
    If !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        MMETentacleEffects.TraceDiagnostic(diagnostic, "narration skipped: Skyrim.Net unavailable or disabled; roll not made")
        Return
    EndIf
    Int roll = Utility.RandomInt(1, 100)
    MMETentacleEffects.TraceDiagnostic(diagnostic, "narration roll=" + roll + "/" + chance)
    If roll > chance
        MMETentacleEffects.TraceDiagnostic(diagnostic, "narration skipped: chance failed")
        Return
    EndIf

    ; SLA's Send success is not an acknowledgement. Read once after the HUD;
    ; do not block gameplay/menu handlers waiting for another mod. Pending or
    ; unreadable results are conservatively omitted, never presented as gains.
    Int arousalAfter = -1
    If arousalSent && arousalBefore >= 0
        arousalAfter = MMEArousalBridge.GetCurrentArousal(wearer)
    EndIf
    Bool arousalIncreased = arousalSent && arousalBefore >= 0 && arousalAfter > arousalBefore
    MMETentacleEffects.TraceDiagnostic(diagnostic, "narration results | milk delta=" + milkAdded + " | arousal=" + arousalBefore + " -> " + arousalAfter + " | confirmed increase=" + arousalIncreased)
    If !arousalIncreased
        MMETentacleEffects.TraceDiagnostic(diagnostic, "narration: arousal omitted (not sent, capped, pending, or unconfirmed)")
    EndIf
    String content = BuildTentacleEffectNarration(actorName, milkAdded > 0.0, arousalIncreased, diagnostic, tier)
    If content == ""
        MMETentacleEffects.TraceDiagnostic(diagnostic, "narration skipped: invalid JSON actor template")
        Return
    EndIf
    If isPlayer
        ; DirectNarration treats a player originator as player input, and a
        ; missing originator invites speaker selection. Neither is player speech.
        ; Generate privately, then play ONLY through the player TTS endpoint.
        MMEAlertsController bridge = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEAlertsController
        If bridge == None
            MMETentacleEffects.TraceDiagnostic(diagnostic, "narration skipped: player callback script unavailable; no fallback")
            Return
        EndIf
        String contextJson = "{\"playerInstructions\":\"" + EscapeJsonString(MMENarrationText.Text("Common", "player_instructions", "actor", actorName)) + "\",\"speaker\":\"" + EscapeJsonString(actorName) + "\",\"situation\":\"" + EscapeJsonString(content) + "\",\"milkKnowledge\":\"" + EscapeJsonString(MMEDialogueKnowledge.ForRequest(Game.GetPlayer(), "player self-comment")) + "\"}"
        Int queued = SkyrimNetApi.SendCustomPromptToLLM("mme_wearer_self_comment", "", contextJson, bridge, "MMEAlertsController", "OnTentaclePlayerLine")
        MMETentacleEffects.TraceDiagnostic(diagnostic, "player-only generation queue result=" + queued + " (1=queued); no bystander fallback")
        Return
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet] Tentacle Effects DirectNarration | speaker=" + actorName)
    content = MMEDialogueKnowledge.Append(content, wearer)
    Int result = SkyrimNetApi.DirectNarration(content, wearer, Game.GetPlayer())
    If result == 0
        MMETentacleEffects.TraceDiagnostic(diagnostic, "narration request accepted [0] | NPC wearer=" + actorName)
    Else
        MMETentacleEffects.TraceDiagnostic(diagnostic, "narration request rejected [" + result + "] | NPC wearer=" + actorName + "; no fallback")
    EndIf
EndFunction

; Called by the existing controller quest callback. No shared pending actor or
; prompt state: every response is player-only, even when requests overlap.
Function PlayTentaclePlayerLine(String response, Int success) Global
    Bool diagnostic = MMETentacleEffects.IsDiagnosticEnabled()
    If success != 1 || response == ""
        MMETentacleEffects.TraceDiagnostic(diagnostic, "player-only generation failed; no fallback")
        Return
    EndIf
    ; Settings can change while the asynchronous LLM request is in flight.
    If !IsExtensionsEnabled() || !IsAvailable() || !MMETentacleEffects.IsEnabled()
        Return
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableArmorInjectionNarration", 1) != 1 || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableArmorInjectionPlayerNarration", 1) != 1 || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        MMETentacleEffects.TraceDiagnostic(diagnostic, "player-only playback cancelled: narration disabled")
        Return
    EndIf
    If Game.GetPlayer().IsChild()
        Return
    EndIf
    ; Unlike TransformDialogue, this does not register a dialogue event or ask
    ; NPCs to respond. Never use DirectNarration as an error fallback here.
    If MMEDialogueKnowledge.IsInstructionEcho(response)
        Return
    EndIf
    Int result = SkyrimNetApi.TriggerPlayerTTS(response)
    MMETentacleEffects.TraceDiagnostic(diagnostic, "player-only TTS result=" + result + " (0=accepted)")
EndFunction

; Configurable non-graphic wording. Like the armor Thought pools, each actual
; outcome selects one complete template instead of assembling prompt fragments.
String Function BuildTentacleEffectNarration(String actorName, Bool milkIncreased, Bool arousalIncreased, Bool diagnostic = False, Int tier = 0) Global
    String promptTemplate = ""
    If milkIncreased && arousalIncreased
        If tier > 0
            promptTemplate = MMETentacleTiers.Text(tier, "milkAndArousal", None)
        EndIf
        If promptTemplate == ""
            promptTemplate = MMENarrationText.GetRaw("TentacleArmor", "effects_milkAndArousal")
        EndIf
    ElseIf milkIncreased
        If tier > 0
            promptTemplate = MMETentacleTiers.Text(tier, "milk", None)
        EndIf
        If promptTemplate == ""
            promptTemplate = MMENarrationText.GetRaw("TentacleArmor", "effects_milk")
        EndIf
    ElseIf arousalIncreased
        If tier > 0
            promptTemplate = MMETentacleTiers.Text(tier, "arousal", None)
        EndIf
        If promptTemplate == ""
            promptTemplate = MMENarrationText.GetRaw("TentacleArmor", "effects_arousal")
        EndIf
    Else
        MMETentacleEffects.TraceDiagnostic(diagnostic, "narration skipped: neither milk nor arousal increase was confirmed")
        Return ""
    EndIf
    String content = RenderTentacleNarrationActorToken(promptTemplate, actorName)
    If content == ""
        Return ""
    EndIf
    ; Mirror the proven Armor Thoughts grounding: name the immediate situation,
    ; bind it to the selected actor, and explicitly forbid a subject change.
    Return MMENarrationText.Text("TentacleArmor", "build_tentacle_effect_narration_1", "actor", actorName, "content", content)
EndFunction

; Choose uniformly within the matching outcome only. Consecutive repeats are
; allowed. Retain compatibility with older single-string configuration files.
String Function SelectTentacleNarrationTemplate(String configFile, String path, String fallback) Global
    String[] entries = JsonUtil.PathStringElements(configFile, path)
    If entries.Length > 0
        String selected = entries[Utility.RandomInt(0, entries.Length - 1)]
        If selected != ""
            Return selected
        EndIf
        Return fallback
    EndIf
    Return JsonUtil.GetPathStringValue(configFile, path, fallback)
EndFunction

; MMEThoughts uses {actor}; older/user-authored narration JSON may use {ACTOR}.
; Accept both while still requiring exactly one recognizable actor placeholder.
String Function RenderTentacleNarrationActorToken(String promptTemplate, String actorName) Global
    Return MMENarrationText.Render(promptTemplate, "actor", actorName)
EndFunction

; Class-4 parallel to Tentacle Effects. Gameplay remains in MMEDwemerEffects;
; this boundary owns only optional Skyrim.Net publication and player-only TTS.
Function NarrateDwemerEffect(Actor wearer, Float milkAdded, Int arousalBefore, Bool arousalSent, Bool diagnostic = False) Global
    String settingsFile = "/MMEAlerts/Settings"
    Bool enabled = JsonUtil.GetIntValue(settingsFile, "enableDwemerEffectNarration", 1) == 1
    Int chance = JsonUtil.GetIntValue(settingsFile, "dwemerEffectNarrationChance", 100)
    If chance < 0
        chance = 0
    ElseIf chance > 100
        chance = 100
    EndIf
    String actorName = MMEThoughts.ResolveActorName(wearer)
    MMEDwemerEffects.TraceDiagnostic(False, "narration | enabled=" + enabled + " | chance=" + chance + "% | wearer=" + actorName + " | milk delta=" + milkAdded + " | arousal event=" + arousalSent)
    If !enabled || !IsExtensionsEnabled() || wearer == None || wearer.IsChild()
        MMEDwemerEffects.TraceDiagnostic(diagnostic, "narration skipped: disabled or invalid wearer; roll not made")
        Return
    EndIf
    Bool isPlayer = wearer == Game.GetPlayer()
    If isPlayer && JsonUtil.GetIntValue(settingsFile, "enableDwemerEffectPlayerNarration", 1) != 1
        MMEDwemerEffects.TraceDiagnostic(diagnostic, "narration skipped: player narration disabled; roll not made")
        Return
    EndIf
    If !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        MMEDwemerEffects.TraceDiagnostic(diagnostic, "narration skipped: Skyrim.Net unavailable or disabled; roll not made")
        Return
    EndIf
    Int roll = Utility.RandomInt(1, 100)
    MMEDwemerEffects.TraceDiagnostic(False, "narration roll=" + roll + "/" + chance)
    If roll > chance
        Return
    EndIf

    Int arousalAfter = -1
    If arousalSent && arousalBefore >= 0
        arousalAfter = MMEArousalBridge.GetCurrentArousal(wearer)
    EndIf
    Bool arousalIncreased = arousalSent && arousalBefore >= 0 && arousalAfter > arousalBefore
    String content = BuildDwemerEffectNarration(actorName, milkAdded > 0.0, arousalIncreased, diagnostic)
    If content == ""
        Return
    EndIf
    If isPlayer
        MMEAlertsController bridge = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEAlertsController
        If bridge == None
            MMELog.Alarm("[MME Extensions Dwemer Effects] player narration callback unavailable")
            Return
        EndIf
        String contextJson = "{\"playerInstructions\":\"" + EscapeJsonString(MMENarrationText.Text("Common", "player_instructions", "actor", actorName)) + "\",\"speaker\":\"" + EscapeJsonString(actorName) + "\",\"situation\":\"" + EscapeJsonString(content) + "\",\"milkKnowledge\":\"" + EscapeJsonString(MMEDialogueKnowledge.ForRequest(Game.GetPlayer(), "player self-comment")) + "\"}"
        Int queued = SkyrimNetApi.SendCustomPromptToLLM("mme_wearer_self_comment", "", contextJson, bridge, "MMEAlertsController", "OnDwemerEffectPlayerLine")
        MMEDwemerEffects.TraceDiagnostic(False, "player-only generation queue result=" + queued + " (1=queued); no bystander fallback")
        Return
    EndIf
    content = MMEDialogueKnowledge.Append(content, wearer)
    Int result = SkyrimNetApi.DirectNarration(content, wearer, Game.GetPlayer())
    MMEDwemerEffects.TraceDiagnostic(False, "NPC DirectNarration result=" + result + " | wearer=" + actorName)
EndFunction

Function PlayDwemerEffectPlayerLine(String response, Int success) Global
    Bool diagnostic = MMEDwemerEffects.IsDiagnosticEnabled()
    If success != 1 || response == ""
        MMEDwemerEffects.TraceDiagnostic(diagnostic, "player-only generation failed; no fallback")
        Return
    EndIf
    If !IsExtensionsEnabled() || !IsAvailable() || !MMEDwemerEffects.IsEnabled()
        Return
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDwemerEffectNarration", 1) != 1 || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDwemerEffectPlayerNarration", 1) != 1 || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1 || Game.GetPlayer().IsChild()
        MMEDwemerEffects.TraceDiagnostic(diagnostic, "player-only playback cancelled: narration disabled or player invalid")
        Return
    EndIf
    If MMEDialogueKnowledge.IsInstructionEcho(response)
        Return
    EndIf
    Int result = SkyrimNetApi.TriggerPlayerTTS(response)
    MMEDwemerEffects.TraceDiagnostic(False, "player-only TTS result=" + result + " (0=accepted)")
EndFunction

; First equip, familiar re-equip, and dedicated Dwemer milking reactions share
; one compact lore document. The affected wearer is always the speaker.
Function NarrateDwemerSuitEvent(Actor wearer, Armor equippedArmor, String eventKey) Global
    String settingsFile = "/MMEAlerts/Settings"
    String actorName = MMEThoughts.ResolveActorName(wearer)
    If !IsExtensionsEnabled() || !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        MMELog.MasterDiagnostic("[MME Extensions Dwemer Suit Narration] skipped: Skyrim.Net or Extensions disabled | event=" + eventKey)
        Return
    EndIf
    If JsonUtil.GetIntValue(settingsFile, "enableDwemerEffectNarration", 1) != 1
        MMELog.MasterDiagnostic("[MME Extensions Dwemer Suit Narration] skipped: Dwemer narration disabled | event=" + eventKey)
        Return
    EndIf
    If !IsValidDwemerSuitSpeaker(wearer)
        MMELog.MasterDiagnostic("[MME Extensions Dwemer Suit Narration] skipped: wearer is not a valid adult female humanoid | actor=" + actorName)
        Return
    EndIf
    Bool isPlayer = wearer == Game.GetPlayer()
    String roleToggle = "enableNPCMilkArmorEquipNarration"
    If isPlayer
        roleToggle = "enablePlayerMilkArmorEquipNarration"
    EndIf
    If JsonUtil.GetIntValue(settingsFile, roleToggle, 1) != 1
        MMELog.MasterDiagnostic("[MME Extensions Dwemer Suit Narration] skipped: global armor narration disabled for wearer role | actor=" + actorName)
        Return
    EndIf
    If isPlayer && JsonUtil.GetIntValue(settingsFile, "enableDwemerEffectPlayerNarration", 1) != 1
        MMELog.MasterDiagnostic("[MME Extensions Dwemer Suit Narration] skipped: player Dwemer narration disabled")
        Return
    EndIf

    String profile = MMECustomArmorRegistry.GetDwemerPresentationProfile(equippedArmor)
    String prompt = BuildDwemerSuitPrompt(actorName, profile, eventKey)
    If prompt == ""
        Return
    EndIf
    If isPlayer
        MMEAlertsController bridge = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEAlertsController
        If bridge == None
            MMELog.Alarm("[MME Extensions Dwemer Suit Narration] player callback unavailable | event=" + eventKey)
            Return
        EndIf
        String contextJson = "{\"playerInstructions\":\"" + EscapeJsonString(MMENarrationText.Text("Common", "player_instructions", "actor", actorName)) + "\",\"speaker\":\"" + EscapeJsonString(actorName) + "\",\"situation\":\"" + EscapeJsonString(prompt) + "\",\"milkKnowledge\":\"" + EscapeJsonString(MMEDialogueKnowledge.ForRequest(Game.GetPlayer(), "player self-comment")) + "\"}"
        Int queued = SkyrimNetApi.SendCustomPromptToLLM("mme_wearer_self_comment", "", contextJson, bridge, "MMEAlertsController", "OnDwemerSuitPlayerLine")
        MMELog.MasterDiagnostic("[MME Extensions Dwemer Suit Narration] player queue result=" + queued + " | profile=" + profile + " | event=" + eventKey + " | actor=" + actorName)
        Return
    EndIf
    prompt = MMEDialogueKnowledge.Append(prompt, wearer)
    Int result = SkyrimNetApi.DirectNarration(prompt, wearer, Game.GetPlayer())
    MMELog.MasterDiagnostic("[MME Extensions Dwemer Suit Narration] NPC DirectNarration result=" + result + " | profile=" + profile + " | event=" + eventKey + " | actor=" + actorName)
EndFunction

Function PlayDwemerSuitPlayerLine(String response, Int success) Global
    If success != 1 || response == ""
        MMELog.MasterDiagnostic("[MME Extensions Dwemer Suit Narration] player generation failed")
        Return
    EndIf
    If !IsExtensionsEnabled() || !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1 \
    || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDwemerEffectNarration", 1) != 1 \
    || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDwemerEffectPlayerNarration", 1) != 1 \
    || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enablePlayerMilkArmorEquipNarration", 1) != 1 \
    || !IsValidDwemerSuitSpeaker(Game.GetPlayer())
        MMELog.MasterDiagnostic("[MME Extensions Dwemer Suit Narration] player playback cancelled by live gates")
        Return
    EndIf
    If MMEDialogueKnowledge.IsInstructionEcho(response)
        Return
    EndIf
    Int result = SkyrimNetApi.TriggerPlayerTTS(response)
    MMELog.MasterDiagnostic("[MME Extensions Dwemer Suit Narration] player TTS result=" + result + " (0=accepted)")
EndFunction

Bool Function IsValidDwemerSuitSpeaker(Actor wearer) Global
    If wearer == None || wearer.IsChild() || wearer.IsDead() || wearer.IsDisabled()
        Return False
    EndIf
    ActorBase baseInfo = wearer.GetLeveledActorBase()
    If baseInfo == None || baseInfo.GetSex() != 1
        Return False
    EndIf
    Keyword actorTypeNPC = Keyword.GetKeyword("ActorTypeNPC")
    Race wearerRace = wearer.GetRace()
    Return actorTypeNPC != None && wearerRace != None && wearerRace.HasKeyword(actorTypeNPC)
EndFunction

String Function BuildDwemerSuitPrompt(String actorName, String profile, String eventKey) Global
    String prefix = "attachment_"
    If profile == "deviousSuit"
        prefix = "suit_"
    EndIf
    String core = MMENarrationText.GetRaw("DwemerArmor", prefix + "core")
    String eventPrompt = MMENarrationText.GetRaw("DwemerArmor", prefix + eventKey)
    Return MMENarrationText.Text("DwemerArmor", "build_dwemer_suit_prompt_1", "actor", actorName, "profile", profile, "core", core, "event", eventPrompt)
EndFunction

String Function GetDwemerProfileFallback(String profile) Global
    If profile == "deviousSuit"
        Return MMENarrationText.Text("DwemerArmor", "get_dwemer_profile_fallback_1")
    EndIf
    Return MMENarrationText.Text("DwemerArmor", "get_dwemer_profile_fallback_2")
EndFunction

String Function GetDwemerEventFallback(String profile, String eventKey) Global
    If eventKey == "firstEquip"
        Return MMENarrationText.Text("DwemerArmor", "get_dwemer_event_fallback_1")
    ElseIf eventKey == "reequip"
        Return MMENarrationText.Text("DwemerArmor", "get_dwemer_event_fallback_2")
    ElseIf eventKey == "milkingStart"
        Return MMENarrationText.Text("DwemerArmor", "get_dwemer_event_fallback_3")
    ElseIf eventKey == "milkingEnd"
        Return MMENarrationText.Text("DwemerArmor", "get_dwemer_event_fallback_4")
    EndIf
    Return MMENarrationText.Text("DwemerArmor", "get_dwemer_event_fallback_5")
EndFunction

String Function BuildDwemerEffectNarration(String actorName, Bool milkIncreased, Bool arousalIncreased, Bool diagnostic = False) Global
    String promptTemplate = ""
    If milkIncreased && arousalIncreased
        promptTemplate = MMENarrationText.GetRaw("DwemerArmor", "effects_milkAndArousal")
    ElseIf milkIncreased
        promptTemplate = MMENarrationText.GetRaw("DwemerArmor", "effects_milk")
    ElseIf arousalIncreased
        promptTemplate = MMENarrationText.GetRaw("DwemerArmor", "effects_arousal")
    Else
        MMEDwemerEffects.TraceDiagnostic(diagnostic, "narration skipped: neither milk nor arousal increase was confirmed")
        Return ""
    EndIf
    String content = RenderTentacleNarrationActorToken(promptTemplate, actorName)
    If content == ""
        MMELog.Alarm("[MME Extensions Dwemer Effects] narration template is missing a supported actor token")
        Return ""
    EndIf
    Return MMENarrationText.Text("DwemerArmor", "build_dwemer_effect_narration_1", "actor", actorName, "content", content)
EndFunction

; Registers callbacks used by actor-specific MME prompt modules.
Function RegisterPromptDecorator() Global
    ; Retained public entry point for existing save callers. No cache registration.
    MMEActorPromptState.Initialize()
EndFunction

Function SetBreastfeedingPromptState(Actor participant, String role, Int threadID) Global
    If participant == None || (role != "source" && role != "drinker") || threadID < 0
        Return
    EndIf
    If role == "source"
        MMENippleSoreness.RememberScene(participant, threadID)
    EndIf
    MMEActorPromptState.Refresh(participant)
    StorageUtil.SetStringValue(participant, "MME.Extensions.SexLabBreastfeeding.Role", role)
    StorageUtil.SetIntValue(participant, "MME.Extensions.SexLabBreastfeeding.Thread", threadID)
    ; Publish event-owned role without validating a scene still starting.
    StorageUtil.SetStringValue(participant, "MME.Prompt.Role", role)
    StorageUtil.SetStringValue(participant, "MME.Prompt.Guidance", MMENarrationText.Text("Breastfeeding", "guidance", "actor", ResolveActorName(participant, "The participant"), "role", role))
    MMELog.Diagnostic("[MMEAlert SkyrimNet BF Prompt] state SET | actor=" + ResolveActorName(participant, "unnamed actor") + " | role=" + role + " | thread=" + threadID)
EndFunction

Function ClearBreastfeedingPromptState(Actor participant, Int expectedThreadID = -1) Global
    If participant == None
        Return
    EndIf
    If !StorageUtil.HasStringValue(participant, "MME.Extensions.SexLabBreastfeeding.Role")
        StorageUtil.SetStringValue(participant, "MME.Prompt.Role", "")
        StorageUtil.SetStringValue(participant, "MME.Prompt.Guidance", "")
        Return
    EndIf
    Int storedThreadID = StorageUtil.GetIntValue(participant, "MME.Extensions.SexLabBreastfeeding.Thread", -1)
    If expectedThreadID >= 0 && storedThreadID != expectedThreadID
        Return
    EndIf
    StorageUtil.UnsetStringValue(participant, "MME.Extensions.SexLabBreastfeeding.Role")
    StorageUtil.UnsetIntValue(participant, "MME.Extensions.SexLabBreastfeeding.Thread")
    StorageUtil.SetStringValue(participant, "MME.Prompt.Role", "")
    StorageUtil.SetStringValue(participant, "MME.Prompt.Guidance", "")
    MMELog.Diagnostic("[MMEAlert SkyrimNet BF Prompt] state CLEARED | actor=" + ResolveActorName(participant, "unnamed actor") + " | thread=" + storedThreadID)
EndFunction

String Function BreastfeedingPromptRole(Actor participant) Global
    TracePromptCallback("BreastfeedingPromptRole", participant, "entry")
    If !IsExtensionsEnabled() || participant == None
        Return PromptCallbackReturn("BreastfeedingPromptRole", participant, "", "Extensions disabled or missing actor")
    EndIf
    MMEDebug service = MMEGroupShoutController.ServiceForActor(participant)
    If service != None
        String ostimRole = service.GetOStimBreastfeedingRole(participant)
        If ostimRole != ""
            Return PromptCallbackReturn("BreastfeedingPromptRole", participant, ostimRole, "validated OStim scene")
        EndIf
    EndIf
    String role = StorageUtil.GetStringValue(participant, "MME.Extensions.SexLabBreastfeeding.Role", "")
    Int threadID = StorageUtil.GetIntValue(participant, "MME.Extensions.SexLabBreastfeeding.Thread", -1)
    If role == "" || threadID < 0
        Return PromptCallbackReturn("BreastfeedingPromptRole", participant, "", "no active stored role or thread")
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    sslThreadController thread = None
    If milkController != None && milkController.SexLab != None
        thread = milkController.SexLab.GetActorController(participant)
    EndIf
    If thread == None || thread.tid != threadID
        ClearBreastfeedingPromptState(participant, threadID)
        Return PromptCallbackReturn("BreastfeedingPromptRole", participant, "", "stored thread no longer valid; cleared")
    EndIf
    ; Snapshot once. Comparing an Actor[] directly with None emits an invalid
    ; None-to-array cast in Papyrus; an unready array is not a terminal scene.
    Actor[] positions = thread.Positions
    If !(positions as Bool)
        Return PromptCallbackReturn("BreastfeedingPromptRole", participant, "", "thread actors not ready")
    EndIf
    If positions.Find(participant) < 0 || !milkController.SexLab.IsActorActive(participant)
        ClearBreastfeedingPromptState(participant, threadID)
        Return PromptCallbackReturn("BreastfeedingPromptRole", participant, "", "stored scene no longer valid; cleared")
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet BF Prompt] prompt rendered | actor=" + ResolveActorName(participant, "unnamed actor") + " | role=" + role + " | thread=" + threadID)
    Return PromptCallbackReturn("BreastfeedingPromptRole", participant, role, "validated active scene")
EndFunction

; Uses MME's authoritative runtime list rather than an inferred StorageUtil value.
Bool Function IsRealMMEMilkmaid(Actor candidate) Global
    If candidate == None
        Return False
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None
        Return False
    EndIf
    Return MMEArmorScript.IsMMEMilkMaid(candidate, milkController)
EndFunction

String Function MilkmaidPromptDebug(Actor milkMaid) Global
    TracePromptCallback("MilkmaidPromptDebug", milkMaid, "entry")
    If !IsExtensionsEnabled() || milkMaid == None || !IsRealMMEMilkmaid(milkMaid)
        Return PromptCallbackReturn("MilkmaidPromptDebug", milkMaid, "", "Extensions disabled, missing actor, or actor not in MME registry")
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableSkyrimNetPromptDiagnostic", 0) == 1
        MMELog.Diagnostic("[MMEAlert SkyrimNet] Milkmaid lore rendered for " + ResolveActorName(milkMaid, "unnamed actor"))
    EndIf
    Return PromptCallbackReturn("MilkmaidPromptDebug", milkMaid, "true", "eligible Milk Maid")
EndFunction

Function MarkRecentMilkDrinker(Actor drinker) Global
    If drinker == None
        Return
    EndIf
    StorageUtil.SetFloatValue(drinker, "MME.Extensions.SkyrimNet.RecentMilkDrink", Utility.GetCurrentRealTime())
    MMEActorPromptState.Refresh(drinker)
    MMEAlertsController scheduler = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEAlertsController
    If scheduler != None
        StorageUtil.UnsetIntValue(drinker, "MME.Prompt.ExpiryAlarm")
        scheduler.ScheduleNextUpdate()
    Else
        ; Do not publish an indefinitely recent drink if expiry cannot be scheduled.
        StorageUtil.SetIntValue(drinker, "MME.Prompt.Recent", 0)
        If StorageUtil.GetIntValue(drinker, "MME.Prompt.IsMaid", 0) != 1
            StorageUtil.SetStringValue(drinker, "MME.Prompt.Lore", "")
        EndIf
        If StorageUtil.GetIntValue(drinker, "MME.Prompt.ExpiryAlarm", 0) == 0
            StorageUtil.SetIntValue(drinker, "MME.Prompt.ExpiryAlarm", 1)
            MMELog.Alarm("[MME Actor Prompt] schedule recent-drink expiry failed | actor=" + drinker + " | reason=controller unavailable")
        EndIf
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableSkyrimNetPromptDiagnostic", 0) == 1
        MMELog.Diagnostic("[MMEAlert SkyrimNet] recent milk drinker marked | actor=" + ResolveActorName(drinker, "unnamed actor"))
    EndIf
EndFunction

String Function RecentMilkDrinkerPrompt(Actor drinker) Global
    TracePromptCallback("RecentMilkDrinkerPrompt", drinker, "entry")
    If !IsExtensionsEnabled() || drinker == None || !StorageUtil.HasFloatValue(drinker, "MME.Extensions.SkyrimNet.RecentMilkDrink")
        Return PromptCallbackReturn("RecentMilkDrinkerPrompt", drinker, "", "Extensions disabled, missing actor, or no drink timestamp")
    EndIf
    Float markedAt = StorageUtil.GetFloatValue(drinker, "MME.Extensions.SkyrimNet.RecentMilkDrink", -120.0)
    Float now = Utility.GetCurrentRealTime()
    If markedAt > now || now - markedAt > 90.0
        StorageUtil.UnsetFloatValue(drinker, "MME.Extensions.SkyrimNet.RecentMilkDrink")
        Return PromptCallbackReturn("RecentMilkDrinkerPrompt", drinker, "", "timestamp expired or clock rolled back; cleared")
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableSkyrimNetPromptDiagnostic", 0) == 1
        MMELog.Diagnostic("[MMEAlert SkyrimNet] recent milk drinker lore rendered | actor=" + ResolveActorName(drinker, "unnamed actor"))
    EndIf
    Return PromptCallbackReturn("RecentMilkDrinkerPrompt", drinker, "true", "recent drink eligible")
EndFunction

; Global entry points let the established controller call SkyrimNet directly.
; They do not depend on a newly attached quest-script instance in existing saves.
Function SendMilkingStart(Actor milkMaid) Global
    SendMilkingEvent(milkMaid, "startMessage")
EndFunction

Function SendMilkingEnd(Actor milkMaid) Global
    ; Saved callers retain this signature. Stop is earlier than real completion.
    MMELog.MasterDiagnostic("[MME Post Milking] legacy stop event skipped | actor=" + milkMaid + " | awaiting authoritative completion")
EndFunction

; Direct narration for one supported armor equip. Classification is repeated
; here so narration never trusts a caller's label or a hardcoded armor name.
Int Function NarrateArmorEquip(Actor wearer, Armor equippedArmor) Global
    ; Phase 1: revalidate actor membership and classify the actual equipped ARMO.
    ; Never trust a caller-provided label: MME's live arrays are source of truth.
    Bool diagnostic = MMEArmorScript.GetArmorDiagnostic()
    If !IsExtensionsEnabled()
        Return -1
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If wearer == None || equippedArmor == None || milkController == None || !MMEArmorScript.IsMMEMilkMaid(wearer, milkController)
        MMEArmorScript.ReportArmor(diagnostic, "equip narration rejected: actor/armor missing or actor not an MME Milk Maid")
        Return -2
    EndIf

    Int armorClass = MMEArmorScript.ClassifyArmor(milkController, equippedArmor, "equip-narration", wearer)
    String armorType = MMEArmorScript.GetArmorTypeLabel(armorClass)
    String matchSource = MMEArmorScript.GetArmorClassificationSource(milkController, equippedArmor)
    Bool isPlayer = wearer == Game.GetPlayer()
    String role = "NPC"
    String narrationToggle = "enableNPCMilkArmorEquipNarration"
    If isPlayer
        role = "PLAYER"
        narrationToggle = "enablePlayerMilkArmorEquipNarration"
    EndIf
    String actorName = ResolveActorName(wearer, "The Milk Maid")
    MMEArmorScript.ReportArmor(diagnostic, "equip narration detected | actor=" + actorName + " | role=" + role + " | armor=" + equippedArmor.GetName() + " | matched=" + matchSource + " | classification=" + armorType)
    If armorClass == 0 || armorClass == 4
        MMEArmorScript.ReportArmor(diagnostic, "equip narration skipped: Unsupported or dedicated Dwemer Armor")
        Return -3
    EndIf
    ; Phase 2: select the independent Player/NPC toggle after classification.
    Bool narrationEnabled = JsonUtil.GetIntValue("/MMEAlerts/Settings", narrationToggle, 1) == 1
    MMEArmorScript.ReportArmor(diagnostic, "equip narration enabled=" + narrationEnabled + " | role=" + role + " | type=" + armorType)
    If !narrationEnabled
        Return -4
    EndIf
    If !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        MMEArmorScript.ReportArmor(diagnostic, "equip narration failed: Skyrim.Net unavailable")
        Return -5
    EndIf
    ; Phase 3: enforce role-specific real-time cooldowns. CurrentRealTime resets
    ; between Skyrim sessions, so a saved future timestamp must be discarded.
    String cooldownKey = "npcMilkingArmorNarrationCooldown"
    String lastKey = "lastNPCMilkingArmorNarrationRealTime"
    Float defaultCooldown = 300.0
    If isPlayer
        cooldownKey = "playerMilkingArmorNarrationCooldown"
        lastKey = "lastPlayerMilkingArmorNarrationRealTime"
        defaultCooldown = 120.0
    EndIf
    Float cooldown = JsonUtil.GetFloatValue("/MMEAlerts/Settings", cooldownKey, defaultCooldown)
    Float now = Utility.GetCurrentRealTime()
    Float last = JsonUtil.GetFloatValue("/MMEAlerts/Settings", lastKey, -1.0)
    If last > now
        last = -1.0
    EndIf
    If last >= 0.0 && now - last < cooldown
        Int remaining = (cooldown - (now - last)) as Int
        MMEArmorScript.ReportArmor(diagnostic, "equip narration skipped by " + role + " cooldown | " + remaining + "s | type=" + armorType)
        Return -6
    EndIf

    ; Phase 4: build class-specific narration around the exact equip event.
    ; Targeted DirectNarration keeps Player and NPC equips equally grounded while
    ; allowing Skyrim.Net to choose an appropriate nearby speaker. Persist the
    ; cooldown only after Skyrim.Net accepts the request (code 0).
    String narrationType = "Milking Armor"
    String content = MMENarrationText.Text("Armor", "narrate_armor_equip_1", "actor", actorName)
    If armorClass == 2
        narrationType = "Living Armor"
        content = MMENarrationText.Text("Armor", "narrate_armor_equip_2", "actor", actorName)
    ElseIf armorClass == 3
        narrationType = "Living Parasite"
        content = MMENarrationText.Text("Armor", "narrate_armor_equip_3", "actor", actorName)
    EndIf
    If MMEChestArmorTrap.IsTrapEquipPending(wearer, equippedArmor)
        content += MMENarrationText.Text("Armor", "narrate_armor_equip_4", "actor", actorName)
        MMEArmorScript.ReportArmor(diagnostic, "equip narration received chest-trap origin | actor=" + actorName + " | type=" + narrationType)
    EndIf
    MMEArmorScript.ReportArmor(diagnostic, "equip narration sending | api=targeted DirectNarration | target=" + actorName + " | role=" + role + " | type=" + narrationType + " | tone=humorous/suggestive/playful")
    Actor reactionSpeaker = MMEDialogueKnowledge.SelfSpeaker(wearer)
    Actor reactionListener = wearer
    If reactionSpeaker != None
        reactionListener = Game.GetPlayer()
    EndIf
    content = MMEDialogueKnowledge.Append(content, reactionSpeaker)
    Int result = SkyrimNetApi.DirectNarration(content, reactionSpeaker, reactionListener)
    If result == 0
        JsonUtil.SetFloatValue("/MMEAlerts/Settings", lastKey, now)
        JsonUtil.Save("/MMEAlerts/Settings", False)
        MMEArmorScript.ReportArmor(diagnostic, "equip narration sent | actor=" + actorName + " | role=" + role + " | type=" + narrationType + " | result=0")
    Else
        MMEArmorScript.ReportArmor(diagnostic, "equip narration failed | actor=" + actorName + " | role=" + role + " | type=" + narrationType + " | result=" + result)
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet] Armor equip narration result " + result + " | " + role + " | " + narrationType + " | cooldown " + cooldown + " | " + content)
    Return result
EndFunction

; Requests one forced narration after a verified armor strip. The world reacts
; to the stripped Milk Maid; the player is never forced to speak. Cooldown is
; committed only after Skyrim.Net accepts the request.
Int Function NarrateArmorStrip(Actor wearer, Armor strippedArmor, String sourceLabel, Float fullnessPct, Float thresholdPct) Global
    If !IsExtensionsEnabled() || wearer == None
        Return -1
    EndIf
    String settingsFile = "/MMEAlerts/Settings"
    Bool diagnostic = JsonUtil.GetIntValue(settingsFile, "enableArmorStripNarrationDiagnostic", 0) == 1
    ReportArmorStripNarration(diagnostic, "Armor Strip Narration: trigger | source=" + sourceLabel)
    String armorName = ""
    If strippedArmor != None
        armorName = strippedArmor.GetName()
    EndIf
    If armorName == ""
        armorName = "armor"
    EndIf
    String actorName = ResolveActorName(wearer, "The Milk Maid")
    ReportArmorStripNarration(diagnostic, "Armor Strip Narration: actor=" + actorName + " | armor=" + armorName)
    ReportArmorStripNarration(diagnostic, "Armor Strip Narration: fullness=" + (fullnessPct as Int) + "% | threshold=" + (thresholdPct as Int) + "%")
    If JsonUtil.GetIntValue(settingsFile, "enableArmorStripNarration", 1) != 1
        ReportArmorStripNarration(diagnostic, "Armor Strip Narration: skipped - feature disabled")
        Return -2
    EndIf
    If !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        ReportArmorStripNarration(diagnostic, "Armor Strip Narration: failed - Skyrim.Net unavailable")
        Return -3
    EndIf

    Float cooldown = JsonUtil.GetFloatValue(settingsFile, "armorStripNarrationCooldown", 300.0)
    Float now = Utility.GetCurrentRealTime()
    Float last = JsonUtil.GetFloatValue(settingsFile, "lastArmorStripNarrationRealTime", -1.0)
    If last > now
        last = -1.0
    EndIf
    If last >= 0.0 && now - last < cooldown
        Int remaining = (cooldown - (now - last)) as Int
        ReportArmorStripNarration(diagnostic, "Armor Strip Narration: skipped - cooldown " + remaining + "s remaining")
        Return -6
    EndIf
    ReportArmorStripNarration(diagnostic, "Armor Strip Narration: cooldown READY")

    Int chance = JsonUtil.GetIntValue(settingsFile, "armorStripNarrationChance", 100)
    If chance < 0
        chance = 0
    ElseIf chance > 100
        chance = 100
    EndIf
    If chance == 0
        ReportArmorStripNarration(diagnostic, "Armor Strip Narration: skipped - chance 0%")
        Return -4
    EndIf
    Int roll = Utility.RandomInt(1, 100)
    If roll > chance
        ReportArmorStripNarration(diagnostic, "Armor Strip Narration: skipped - chance roll " + roll + " > " + chance)
        Return -5
    EndIf
    ReportArmorStripNarration(diagnostic, "Armor Strip Narration: chance roll " + roll + " <= " + chance + " PASS")

    String content = MMENarrationText.Text("Armor", "narrate_armor_strip_1", "actor", actorName, "armorName", armorName)
    ReportArmorStripNarration(diagnostic, "Armor Strip Narration: sending DirectNarration")
    Actor reactionSpeaker = MMEDialogueKnowledge.SelfSpeaker(wearer)
    Actor reactionListener = wearer
    If reactionSpeaker != None
        reactionListener = Game.GetPlayer()
    EndIf
    content = MMEDialogueKnowledge.Append(content, reactionSpeaker)
    Int result = SkyrimNetApi.DirectNarration(content, reactionSpeaker, reactionListener)
    If result == 0
        JsonUtil.SetFloatValue(settingsFile, "lastArmorStripNarrationRealTime", now)
        JsonUtil.Save(settingsFile, False)
        ReportArmorStripNarration(diagnostic, "Armor Strip Narration: ACCEPTED [0] | cooldown started | " + (cooldown as Int) + "s")
    Else
        ReportArmorStripNarration(diagnostic, "Armor Strip Narration: REJECTED [" + result + "]")
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet] Armor strip DirectNarration result " + result + " | " + content)
    Return result
EndFunction

; Narration diagnostics: log plus HUD only while the dedicated toggle is on.
Function ReportArmorStripNarration(Bool diagnostic, String reportText) Global
    If !diagnostic
        Return
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet Armor Strip] " + reportText)
    Debug.Notification(reportText)
EndFunction

; Deprecated actor-state publisher; retained as a no-op compatibility entry point.
Function SendCapacityMilestone(Actor milkMaid, Int crossing) Global
    ; Deprecated: current milk/armor state is rendered by mme_actor_milk_state.
    ; Keep the signature for external/save compatibility; never publish stale TTL state.
    Return
EndFunction

; Makes at most one token-using narration request for a completed scan's full crossings.
Function NarrateMilkFull(Actor milkMaid) Global
    ; Speech selection remains scan-level; the cooldown is shared by all actors.
    ; The controller selects at most one full actor per scan before calling here.
    If !IsExtensionsEnabled()
        Return
    EndIf
    String settingsFile = "/MMEAlerts/Settings"
    Bool diagnostic = JsonUtil.GetIntValue(settingsFile, "enableMilkFullNarrationDiagnostic", 0) == 1
    If diagnostic
        Debug.Notification(MMELocalization.Text("Milk Full Narration: trigger detected"))
    EndIf
    If JsonUtil.GetIntValue(settingsFile, "enableMilkFullNarration", 1) != 1
        If diagnostic
            Debug.Notification(MMELocalization.Text("Milk Full Narration: skipped - feature disabled"))
        EndIf
        Return
    EndIf
    If !IsAvailable()
        If diagnostic
            Debug.Notification(MMELocalization.Text("Milk Full Narration: failed - Skyrim.Net not detected"))
        EndIf
        Return
    EndIf

    Float cooldown = JsonUtil.GetFloatValue(settingsFile, "milkFullNarrationCooldown", 120.0)
    Float now = Utility.GetCurrentRealTime()
    Float last = StorageUtil.GetFloatValue(None, "MME.After.FullNarrationGlobal", -1.0)
    ; GetCurrentRealTime restarts with Skyrim, so discard a timestamp from an older session.
    If last > now
        last = -1.0
    EndIf
    If last >= 0.0 && now - last < cooldown
        If diagnostic
            Int remaining = (cooldown - (now - last)) as Int
            Debug.Notification(MMELocalization.Text("Milk Full Narration: skipped - cooldown ") + remaining + MMELocalization.Text("s"))
        EndIf
        Return
    EndIf

    Int fullnessSnapshot = MMEActorPromptState.GetFullnessState(milkMaid)
    If fullnessSnapshot < 3
        MMELog.MasterDiagnostic("[MME Actor Prompt] narration skipped | actor=" + milkMaid + " | fullness changed or unavailable | state=" + fullnessSnapshot)
        Return
    EndIf
    Int chance = JsonUtil.GetIntValue(settingsFile, "milkFullNarrationChance", 100)
    If chance <= 0 || (chance < 100 && Utility.RandomInt(1, 100) > chance)
        MMELog.MasterDiagnostic("[MME Post Milking] full narration skip | actor=" + milkMaid + " | chance=" + chance)
        Return
    EndIf
    ; Phase 2: choose restraint-aware prose, submit once, and commit cooldown
    ; only on success so a rejected API call can be retried later.
    String actorName = ResolveActorName(milkMaid, "The Milk Maid")
    String content = MMENarrationText.Text("Fullness", "narrate_milk_full_1", "actor", actorName)
    String restrainedContent = BuildRestrainedCapacityContent(milkMaid, 2)
    If restrainedContent != ""
        content = restrainedContent
    EndIf
    If diagnostic
        Debug.Notification(MMELocalization.Text("Milk Full Narration: sending general Milk Maid situation"))
    EndIf
    Actor reactionSpeaker = MMEDialogueKnowledge.SelfSpeaker(milkMaid)
    Actor reactionListener = None
    If reactionSpeaker != None
        reactionListener = Game.GetPlayer()
    EndIf
    content = MMEDialogueKnowledge.Append(content, reactionSpeaker)
    Int result = SkyrimNetApi.DirectNarration(content, reactionSpeaker, reactionListener)
    If result == 0
        StorageUtil.SetFloatValue(None, "MME.After.FullNarrationGlobal", now)
        If diagnostic
            Debug.Notification(MMELocalization.Text("Milk Full Narration: accepted [0] | cooldown ") + (cooldown as Int) + MMELocalization.Text("s"))
        EndIf
    Else
        If diagnostic
            Debug.Notification(MMELocalization.Text("Milk Full Narration: rejected [") + result + "]")
        EndIf
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet] Milk Full DirectNarration result " + result + " | cooldown " + cooldown + " | " + content)
EndFunction

; Makes at most one token-using narration request for a completed scan's half-full crossings.
Function NarrateMilkHalfFull(Actor milkMaid) Global
    If !IsExtensionsEnabled()
        Return
    EndIf
    String settingsFile = "/MMEAlerts/Settings"
    Bool diagnostic = JsonUtil.GetIntValue(settingsFile, "enableMilkHalfFullNarrationDiagnostic", 0) == 1
    If diagnostic
        Debug.Notification(MMELocalization.Text("Half-Full Narration: crossing detected"))
    EndIf
    If JsonUtil.GetIntValue(settingsFile, "enableMilkHalfFullNarration", 1) != 1
        If diagnostic
            Debug.Notification(MMELocalization.Text("Half-Full Narration: skipped - feature disabled"))
        EndIf
        Return
    EndIf
    If !IsAvailable()
        If diagnostic
            Debug.Notification(MMELocalization.Text("Half-Full Narration: failed - Skyrim.Net not detected"))
        EndIf
        Return
    EndIf

    Float cooldown = JsonUtil.GetFloatValue(settingsFile, "milkHalfFullNarrationCooldown", 60.0)
    Float now = Utility.GetCurrentRealTime()
    Float last = JsonUtil.GetFloatValue(settingsFile, "lastMilkHalfFullNarrationRealTime", -1.0)
    If last > now
        last = -1.0
    EndIf
    If last >= 0.0 && now - last < cooldown
        If diagnostic
            Int remaining = (cooldown - (now - last)) as Int
            Debug.Notification(MMELocalization.Text("Half-Full Narration: skipped - cooldown ") + remaining + MMELocalization.Text("s"))
        EndIf
        Return
    EndIf

    Int fullnessSnapshot = MMEActorPromptState.GetFullnessState(milkMaid)
    If fullnessSnapshot != 2
        MMELog.MasterDiagnostic("[MME Actor Prompt] narration skipped | actor=" + milkMaid + " | fullness changed or unavailable | state=" + fullnessSnapshot)
        Return
    EndIf
    String actorName = ResolveActorName(milkMaid, "The Milk Maid")
    String content = MMENarrationText.Text("Fullness", "narrate_milk_half_full_1", "actor", actorName)
    String restrainedContent = BuildRestrainedCapacityContent(milkMaid, 1)
    If restrainedContent != ""
        content = restrainedContent
    EndIf
    If diagnostic
        Debug.Notification(MMELocalization.Text("Half-Full Narration: sending general Milk Maid situation"))
    EndIf
    Actor reactionSpeaker = MMEDialogueKnowledge.SelfSpeaker(milkMaid)
    Actor reactionListener = None
    If reactionSpeaker != None
        reactionListener = Game.GetPlayer()
    EndIf
    content = MMEDialogueKnowledge.Append(content, reactionSpeaker)
    Int result = SkyrimNetApi.DirectNarration(content, reactionSpeaker, reactionListener)
    If result == 0
        JsonUtil.SetFloatValue(settingsFile, "lastMilkHalfFullNarrationRealTime", now)
        JsonUtil.Save(settingsFile, False)
        If diagnostic
            Debug.Notification(MMELocalization.Text("Half-Full Narration: accepted [0] | cooldown ") + (cooldown as Int) + MMELocalization.Text("s"))
        EndIf
    ElseIf diagnostic
        Debug.Notification(MMELocalization.Text("Half-Full Narration: rejected [") + result + "]")
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet] Half-Full DirectNarration result " + result + " | cooldown " + cooldown + " | " + content)
EndFunction

; Requests one actor-specific narration after a verified adult NPC milk drink.
; The explicit Troubleshoot route may bypass cooldown without changing the
; production timestamp, allowing consecutive male/female/Milkmaid validation.
; Dedicated chest-trap narration. The selected drinker is always supplied as
; the preferred speaker, including the player. This route has no second chance
; or narration cooldown because the gameplay trap already owns both gates.
Function NarrateChestMilkDrink(Actor drinker, String milkName, String chestKind) Global
    If !IsExtensionsEnabled() || drinker == None
        Return
    EndIf
    String settingsFile = "/MMEAlerts/Settings"
    If JsonUtil.GetIntValue(settingsFile, "enableChestMilkTrapNarration", 1) != 1
        MMELog.MasterDiagnostic("[MME Extensions Chest Milk Narration] skipped: feature disabled")
        Return
    EndIf
    If !IsAvailable()
        MMELog.MasterDiagnostic("[MME Extensions Chest Milk Narration] skipped: Skyrim.Net unavailable")
        Return
    EndIf
    String actorName = ResolveActorName(drinker, "The drinker")
    If milkName == ""
        milkName = MMELocalization.Text("exotic milk")
    EndIf
    If chestKind == ""
        chestKind = MMELocalization.Text("treasure chest")
    EndIf
    String situation = MMENarrationText.Text("MilkDrinking", "narrate_chest_milk_drink_1", "actor", actorName, "milkName", milkName, "chestKind", chestKind)
    String content = MMENarrationText.Text("MilkDrinking", "narrate_chest_milk_drink_2", "situation", situation, "actor", actorName)
    Actor reactionSpeaker = MMEDialogueKnowledge.SelfSpeaker(drinker)
    Actor reactionListener = drinker
    If reactionSpeaker != None
        reactionListener = Game.GetPlayer()
    EndIf
    content = MMEDialogueKnowledge.Append(content, reactionSpeaker)
    Int result = SkyrimNetApi.DirectNarration(content, reactionSpeaker, reactionListener)
    If result != 0
        MMELog.Alarm("[MME Extensions Chest Milk Narration] FAILURE: Skyrim.Net rejected request [" + result + "] for " + actorName)
    EndIf
    MMELog.MasterDiagnostic("[MME Extensions Chest Milk Narration] result=" + result + " | speaker=" + actorName + " | " + situation)
EndFunction

; Requests one actor-owned reaction when a periodic craving begins. This is
; deliberately separate from normal drink narration: no drink has happened
; yet, and the later public drink transaction remains free to report itself.
Function NarrateMilkCraving(Actor cravingActor, String renderedCraving) Global
    String settingsFile = "/MMEAlerts/Settings"
    If !IsExtensionsEnabled() || cravingActor == None || renderedCraving == ""
        MMELog.MasterDiagnostic("[MME Extensions Milk Craving] Skyrim.Net skipped | invalid request")
        Return
    EndIf
    If JsonUtil.GetIntValue(settingsFile, "enableMilkCravingNarration", 1) != 1
        MMELog.MasterDiagnostic("[MME Extensions Milk Craving] Skyrim.Net skipped | narration disabled")
        Return
    EndIf
    If !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        MMELog.MasterDiagnostic("[MME Extensions Milk Craving] Skyrim.Net skipped | unavailable or globally disabled")
        Return
    EndIf

    String actorName = ResolveActorName(cravingActor, "The Milk Maid")
    String content = MMENarrationText.Text("MilkCravings", "narrate_milk_craving_1", "craving", renderedCraving, "actor", actorName)
    If cravingActor == Game.GetPlayer()
        ; DirectNarration may select a nearby NPC for Player-originated events.
        ; Generate privately and use only the dedicated Player TTS callback.
        MMEAlertsController bridge = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEAlertsController
        If bridge == None
            MMELog.Alarm("[MME Extensions Milk Craving] FAILURE: Skyrim.Net player callback quest could not resolve")
            Return
        EndIf
        String contextJson = "{\"playerInstructions\":\"" + EscapeJsonString(MMENarrationText.Text("Common", "player_instructions", "actor", actorName)) + "\",\"speaker\":\"" + EscapeJsonString(actorName) + "\",\"situation\":\"" + EscapeJsonString(content) + "\",\"milkKnowledge\":\"" + EscapeJsonString(MMEDialogueKnowledge.ForRequest(Game.GetPlayer(), "player self-comment")) + "\"}"
        Int queued = SkyrimNetApi.SendCustomPromptToLLM("mme_wearer_self_comment", "", contextJson, bridge, "MMEAlertsController", "OnMilkCravingPlayerLine")
        If queued != 1
            MMELog.Alarm("[MME Extensions Milk Craving] FAILURE: Skyrim.Net rejected player craving generation [" + queued + "] | actor=" + actorName)
        Else
            MMELog.MasterDiagnostic("[MME Extensions Milk Craving] Skyrim.Net player generation queued | actor=" + actorName)
        EndIf
        Return
    EndIf

    Actor listener = Game.GetPlayer()
    content = MMEDialogueKnowledge.Append(content, cravingActor)
    Int result = SkyrimNetApi.DirectNarration(content, cravingActor, listener)
    If result != 0
        MMELog.Alarm("[MME Extensions Milk Craving] FAILURE: Skyrim.Net rejected NPC craving narration [" + result + "] | actor=" + actorName)
    Else
        MMELog.MasterDiagnostic("[MME Extensions Milk Craving] Skyrim.Net narration accepted | speaker=" + actorName + " | listener=" + ResolveActorName(listener, "everyone nearby"))
    EndIf
EndFunction

Function PlayMilkCravingPlayerLine(String response, Int success) Global
    If success != 1 || response == ""
        MMELog.Alarm("[MME Extensions Milk Craving] FAILURE: Skyrim.Net player craving generation callback failed; no NPC fallback")
        Return
    EndIf
    If !IsExtensionsEnabled() || !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1 || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMilkCravingNarration", 1) != 1
        MMELog.MasterDiagnostic("[MME Extensions Milk Craving] player playback canceled | narration no longer enabled")
        Return
    EndIf
    Actor playerActor = Game.GetPlayer()
    If playerActor == None || playerActor.IsChild()
        MMELog.Alarm("[MME Extensions Milk Craving] FAILURE: player craving playback could not resolve a valid player")
        Return
    EndIf
    If MMEDialogueKnowledge.IsInstructionEcho(response)
        Return
    EndIf
    Int result = SkyrimNetApi.TriggerPlayerTTS(response)
    If result != 0
        MMELog.Alarm("[MME Extensions Milk Craving] FAILURE: Skyrim.Net rejected player craving TTS [" + result + "]")
    Else
        MMELog.MasterDiagnostic("[MME Extensions Milk Craving] Skyrim.Net player TTS accepted")
    EndIf
EndFunction

Function NarrateNPCMilkDrink(Actor drinker, Bool dialogueDrink = False, String renderedReaction = "", Bool diagnosticTest = False, Bool establishedMilkmaid = False) Global
    ; Dialogue and native potion paths converge here after their own duplicate
    ; suppression. This function owns only narration gates and cooldown state.
    If MMEChestMilkTrap.TryNarrateContext(drinker)
        Return
    EndIf
    If !IsExtensionsEnabled()
        ReportNPCDrinkNarrationTest(diagnosticTest, "05 SKYRIM.NET SKIPPED | MME Extensions disabled")
        Return
    EndIf
    String settingsFile = "/MMEAlerts/Settings"
    Bool diagnostic = diagnosticTest || JsonUtil.GetIntValue(settingsFile, "enableNPCDrinkNarrationDiagnostic", 0) == 1
    If drinker == None || drinker == Game.GetPlayer()
        ReportNPCDrinkNarrationTest(diagnosticTest, "05 SKYRIM.NET SKIPPED | invalid NPC drinker")
        Return
    EndIf

    String actorName = ResolveActorName(drinker, "The drinker")
    String route = "global"
    If dialogueDrink
        route = "dialogue"
    ElseIf diagnosticTest
        route = "troubleshoot"
    EndIf
    If diagnostic
        Debug.Notification(MMELocalization.Text("NPC Drink Narration: ") + route + MMELocalization.Text(" drink detected | ") + actorName)
    EndIf
    If JsonUtil.GetIntValue(settingsFile, "enableNPCDrinkNarration", 1) != 1
        If diagnostic
            Debug.Notification(MMELocalization.Text("NPC Drink Narration: skipped - narration disabled"))
        EndIf
        ReportNPCDrinkNarrationTest(diagnosticTest, "05 SKYRIM.NET SKIPPED | NPC Drink Narration disabled")
        Return
    EndIf
    If !IsAvailable()
        If diagnostic
            Debug.Notification(MMELocalization.Text("NPC Drink Narration: skipped - Skyrim.Net unavailable"))
        EndIf
        ReportNPCDrinkNarrationTest(diagnosticTest, "05 SKYRIM.NET SKIPPED | Skyrim.Net unavailable")
        Return
    EndIf

    Float cooldown = JsonUtil.GetFloatValue(settingsFile, "npcDrinkNarrationCooldown", 60.0)
    Float now = Utility.GetCurrentRealTime()
    Float last = JsonUtil.GetFloatValue(settingsFile, "lastNPCDrinkNarrationRealTime", -1.0)
    If last > now
        last = -1.0
    EndIf
    If !diagnosticTest && last >= 0.0 && now - last < cooldown
        If diagnostic
            Int remaining = (cooldown - (now - last)) as Int
            Debug.Notification(MMELocalization.Text("NPC Drink Narration: skipped - cooldown ") + remaining + MMELocalization.Text("s"))
        EndIf
        Return
    EndIf

    If renderedReaction == ""
        MMELog.Alarm("[MME Extensions Drink Narration] FAILURE: verified NPC drink reached Skyrim.Net without a rendered JSON reaction; using safe fallback context")
        renderedReaction = actorName + MMELocalization.Text(" drinks some milk.")
    EndIf
    String content = MMENarrationText.Text("MilkDrinking", "narrate_n_p_c_milk_drink_1", "reaction", renderedReaction, "actor", actorName)
    If MMEAlertsController.AreArmsRestrained(drinker)
        content += MMENarrationText.Text("MilkDrinking", "narrate_n_p_c_milk_drink_2", "actor", actorName)
    EndIf
    If !establishedMilkmaid
        content += MMENarrationText.Text("MilkDrinking", "narrate_n_p_c_milk_drink_3", "actor", actorName)
    Else
        content += MMENarrationText.Text("MilkDrinking", "narrate_n_p_c_milk_drink_4", "actor", actorName)
    EndIf
    If diagnosticTest
        MMELog.Status("[MME Extensions Global NPC Drink Test] 04 SKYRIM.NET DISPATCH | route=" + route + " | actor=" + actorName + " | cooldown bypassed")
    EndIf
    Actor reactionSpeaker = MMEDialogueKnowledge.SelfSpeaker(drinker)
    Actor reactionListener = drinker
    If reactionSpeaker != None
        reactionListener = Game.GetPlayer()
    EndIf
    content = MMEDialogueKnowledge.Append(content, reactionSpeaker)
    Int result = SkyrimNetApi.DirectNarration(content, reactionSpeaker, reactionListener)
    If result == 0
        If !diagnosticTest
            JsonUtil.SetFloatValue(settingsFile, "lastNPCDrinkNarrationRealTime", now)
            JsonUtil.Save(settingsFile, False)
        EndIf
        If diagnostic
            Debug.Notification(MMELocalization.Text("NPC Drink Narration: accepted [0] | cooldown ") + (cooldown as Int) + MMELocalization.Text("s"))
        EndIf
        ReportNPCDrinkNarrationTest(diagnosticTest, "05 SKYRIM.NET ACCEPTED [0] | route=" + route + " | actor=" + actorName)
    Else
        MMELog.Alarm("[MME Extensions Drink Narration] FAILURE: Skyrim.Net rejected NPC drink narration [" + result + "] for " + actorName)
        If diagnostic
            Debug.Notification(MMELocalization.Text("NPC Drink Narration: rejected [") + result + "]")
        EndIf
        ReportNPCDrinkNarrationTest(diagnosticTest, "05 SKYRIM.NET REJECTED [" + result + "] | route=" + route + " | actor=" + actorName)
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet] NPC drink DirectNarration result " + result + " | route=" + route + " | " + actorName + " | " + content)
EndFunction

Function ReportNPCDrinkNarrationTest(Bool diagnosticTest, String reportText) Global
    If diagnosticTest
        MMELog.Status("[MME Extensions Global NPC Drink Test] " + reportText)
    EndIf
EndFunction

; Requests an opt-in narration after a confirmed player milk drink.
Function NarratePlayerMilkDrink(Actor drinker, Form drinkItem, String renderedReaction = "") Global
    ; Chance is evaluated before the cooldown/API call. This keeps an ineligible
    ; random roll from consuming cooldown and preserves the opt-in default.
    If MMEChestMilkTrap.TryNarrateContext(drinker, drinkItem)
        Return
    EndIf
    If !IsExtensionsEnabled() || drinker != Game.GetPlayer() || drinkItem == None
        Return
    EndIf
    String settingsFile = "/MMEAlerts/Settings"
    Bool diagnostic = JsonUtil.GetIntValue(settingsFile, "enablePlayerDrinkNarrationDiagnostic", 0) == 1
    If diagnostic
        Debug.Notification(MMELocalization.Text("Player Drink Narration: drink detected"))
    EndIf
    If JsonUtil.GetIntValue(settingsFile, "enablePlayerDrinkNarration", 0) != 1
        If diagnostic
            Debug.Notification(MMELocalization.Text("Player Drink Narration: skipped - narration disabled"))
        EndIf
        Return
    EndIf
    Int chance = JsonUtil.GetIntValue(settingsFile, "playerDrinkNarrationChance", 25)
    If chance < 0
        chance = 0
    ElseIf chance > 100
        chance = 100
    EndIf
    If chance == 0 || Utility.RandomInt(1, 100) > chance
        If diagnostic
            Debug.Notification(MMELocalization.Text("Player Drink Narration: skipped - chance ") + chance + "%")
        EndIf
        Return
    EndIf
    If !IsAvailable()
        If diagnostic
            Debug.Notification(MMELocalization.Text("Player Drink Narration: skipped - Skyrim.Net unavailable"))
        EndIf
        Return
    EndIf

    Float cooldown = JsonUtil.GetFloatValue(settingsFile, "playerDrinkNarrationCooldown", 60.0)
    Float now = Utility.GetCurrentRealTime()
    Float last = JsonUtil.GetFloatValue(settingsFile, "lastPlayerDrinkNarrationRealTime", -1.0)
    If last > now
        last = -1.0
    EndIf
    If last >= 0.0 && now - last < cooldown
        If diagnostic
            Int remaining = (cooldown - (now - last)) as Int
            Debug.Notification(MMELocalization.Text("Player Drink Narration: skipped - cooldown ") + remaining + MMELocalization.Text("s"))
        EndIf
        Return
    EndIf

    String drinkName = drinkItem.GetName()
    If drinkName == ""
        drinkName = MMELocalization.Text("some milk")
    EndIf
    String content = MMENarrationText.Text("MilkDrinking", "narrate_player_milk_drink_1", "milkName", drinkName)
    If renderedReaction != ""
        content = MMENarrationText.Text("MilkDrinking", "narrate_player_milk_drink_2", "reaction", renderedReaction)
        If MMEAlertsController.AreArmsRestrained(drinker)
            content += MMENarrationText.Text("MilkDrinking", "narrate_player_milk_drink_3")
        EndIf
    Else
        String restrainedContent = BuildRestrainedPlayerDrinkContent(drinker, drinkName)
        If restrainedContent != ""
            content = restrainedContent
        EndIf
    EndIf
    content = MMEDialogueKnowledge.Append(content, None)
    Int result = SkyrimNetApi.DirectNarration(content, None, None)
    If result == 0
        JsonUtil.SetFloatValue(settingsFile, "lastPlayerDrinkNarrationRealTime", now)
        JsonUtil.Save(settingsFile, False)
        If diagnostic
            Debug.Notification(MMELocalization.Text("Player Drink Narration: accepted [0] | cooldown ") + (cooldown as Int) + MMELocalization.Text("s"))
        EndIf
    ElseIf diagnostic
        Debug.Notification(MMELocalization.Text("Player Drink Narration: rejected [") + result + "]")
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet] Player drink DirectNarration result " + result + " | " + content)
EndFunction

; Requests one narration after the controller confirms a new Milk Maid transition.
Function NarrateMilkmaidCreated(Actor milkMaid) Global
    If !IsExtensionsEnabled() || milkMaid == None
        Return
    EndIf
    String settingsFile = "/MMEAlerts/Settings"
    Bool diagnostic = JsonUtil.GetIntValue(settingsFile, "enableMilkmaidCreatedNarrationDiagnostic", 0) == 1
    String actorName = milkMaid.GetDisplayName()
    If actorName == ""
        actorName = MMELocalization.Text("A Milk Maid")
    EndIf
    If diagnostic
        Debug.Notification(MMELocalization.Text("New Milk Maid Narration: creation detected | ") + actorName)
    EndIf
    If JsonUtil.GetIntValue(settingsFile, "enableMilkmaidCreatedNarration", 1) != 1
        If diagnostic
            Debug.Notification(MMELocalization.Text("New Milk Maid Narration: skipped - feature disabled"))
        EndIf
        Return
    EndIf
    If !IsAvailable()
        If diagnostic
            Debug.Notification(MMELocalization.Text("New Milk Maid Narration: skipped - Skyrim.Net unavailable"))
        EndIf
        Return
    EndIf

    Float cooldown = JsonUtil.GetFloatValue(settingsFile, "milkmaidCreatedNarrationCooldown", 60.0)
    Float now = Utility.GetCurrentRealTime()
    Float last = JsonUtil.GetFloatValue(settingsFile, "lastMilkmaidCreatedNarrationRealTime", -1.0)
    If last > now
        last = -1.0
    EndIf
    If last >= 0.0 && now - last < cooldown
        If diagnostic
            Int remaining = (cooldown - (now - last)) as Int
            Debug.Notification(MMELocalization.Text("New Milk Maid Narration: skipped - cooldown ") + remaining + MMELocalization.Text("s"))
        EndIf
        Return
    EndIf

    String content = MMENarrationText.Text("MilkMaidCreation", "narrate_milkmaid_created_1", "actor", actorName)
    If milkMaid == Game.GetPlayer()
        Int cue = Utility.RandomInt(0, 2)
        String direction = "React with surprise at the first sign that you can produce milk."
        If cue == 1
            direction = "React with curiosity about the first sign that you can produce milk."
        ElseIf cue == 2
            direction = "React with quiet amusement at the first sign that you can produce milk."
        EndIf
        String instructions = MMENarrationText.Text("Common", "player_instructions", "actor", actorName) + " Speak to yourself in one short line. " + direction
        String previousLine = StorageUtil.GetStringValue(milkMaid, "MME.NewMaid.LastLine", "")
        If previousLine != ""
            content += " Avoid repeating this previous line: " + previousLine
        EndIf
        MMELog.MasterDiagnostic("[MMEAlert SkyrimNet] New Milk Maid self-comment | route=player | cue=" + cue + " | previous line available=" + (previousLine != "") + " | profile=default")
        ; DirectNarration records a player originator but still asks the NPC
        ; dialogue manager for an eligible speaker. Generate a private line and
        ; send it only through the dedicated player TTS endpoint instead.
        MMEAlertsController bridge = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEAlertsController
        If bridge == None
            MMELog.Alarm("[MMEAlert SkyrimNet] New Milk Maid player narration skipped: callback script unavailable")
            Return
        EndIf
        String contextJson = "{\"playerInstructions\":\"" + EscapeJsonString(instructions) + "\",\"speaker\":\"" + EscapeJsonString(actorName) + "\",\"situation\":\"" + EscapeJsonString(content) + "\",\"milkKnowledge\":\"" + EscapeJsonString(MMEDialogueKnowledge.ForRequest(Game.GetPlayer(), "player self-comment")) + "\"}"
        Int queued = SkyrimNetApi.SendCustomPromptToLLM("mme_wearer_self_comment", "", contextJson, bridge, "MMEAlertsController", "OnNewMilkMaidPlayerLine")
        MMELog.MasterDiagnostic("[MMEAlert SkyrimNet] New Milk Maid player generation result " + queued + " (1=queued); no NPC fallback")
        If queued == 1
            JsonUtil.SetFloatValue(settingsFile, "lastMilkmaidCreatedNarrationRealTime", now)
            JsonUtil.Save(settingsFile, False)
        EndIf
        If diagnostic
            Debug.Notification(MMELocalization.Text("New Milk Maid Narration: player generation result [") + queued + "]")
        EndIf
        Return
    EndIf
    Actor listener = Game.GetPlayer()
    MMELog.MasterDiagnostic("[MMEAlert SkyrimNet] New Milk Maid reaction | route=NPC | speaker=" + actorName + " | listener=player")
    If diagnostic
        Debug.Notification(MMELocalization.Text("New Milk Maid Narration: sending | speaker=") + actorName + MMELocalization.Text(" | listener=") + ResolveActorName(listener, "everyone nearby"))
    EndIf
    ; Supplying an NPC as originator makes Skyrim.Net select her as speaker.
    ; Player speech uses the private generation/TTS branch above because the
    ; DirectNarration dialogue manager only chooses eligible NPC speakers.
    content = MMEDialogueKnowledge.Append(content, milkMaid)
    Int result = SkyrimNetApi.DirectNarration(content, milkMaid, listener)
    If result == 0
        JsonUtil.SetFloatValue(settingsFile, "lastMilkmaidCreatedNarrationRealTime", now)
        JsonUtil.Save(settingsFile, False)
        If diagnostic
            Debug.Notification(MMELocalization.Text("New Milk Maid Narration: accepted [0] | cooldown ") + (cooldown as Int) + MMELocalization.Text("s"))
        EndIf
    ElseIf diagnostic
        Debug.Notification(MMELocalization.Text("New Milk Maid Narration: rejected [") + result + "]")
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet] New Milk Maid DirectNarration result " + result + " | speaker=" + actorName + " | listener=" + ResolveActorName(listener, "everyone nearby") + " | " + content)
EndFunction

; Dedicated no-cooldown narration for the forced animated conversion API.
; The caller supplies the same rendered JSON line already used for the local
; notification, keeping the immediate UI and generated narration consistent.
Function NarrateForcedMilkMaidConversion(Actor milkMaid, String conversionMessage) Global
    String settingsFile = "/MMEAlerts/Settings"
    Bool diagnostic = MMELog.IsDiagnosticEnabled()
    If !IsExtensionsEnabled() || milkMaid == None || conversionMessage == ""
        Return
    EndIf
    If JsonUtil.GetIntValue(settingsFile, "enableForcedMilkMaidNarration", 1) != 1
        Return
    EndIf
    If !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        If diagnostic
            MMELog.Diagnostic("[MMEAlert SkyrimNet] forced Milk Maid narration skipped; Skyrim.Net unavailable or disabled")
        EndIf
        Return
    EndIf

    String actorName = ResolveActorName(milkMaid, "The newly transformed Milk Maid")
    String prompt = MMENarrationText.Text("MilkMaidCreation", "narrate_forced_milk_maid_conversion_1", "conversion", conversionMessage, "actor", actorName)
    If milkMaid == Game.GetPlayer()
        MMEAlertsController bridge = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEAlertsController
        If bridge == None
            MMELog.Alarm("[MMEAlert SkyrimNet] Forced Milk Maid player narration skipped: callback script unavailable")
            Return
        EndIf
        String contextJson = "{\"playerInstructions\":\"" + EscapeJsonString(MMENarrationText.Text("Common", "player_instructions", "actor", actorName)) + "\",\"speaker\":\"" + EscapeJsonString(actorName) + "\",\"situation\":\"" + EscapeJsonString(prompt) + "\",\"milkKnowledge\":\"" + EscapeJsonString(MMEDialogueKnowledge.ForRequest(Game.GetPlayer(), "player self-comment")) + "\"}"
        Int queued = SkyrimNetApi.SendCustomPromptToLLM("mme_wearer_self_comment", "", contextJson, bridge, "MMEAlertsController", "OnForcedMilkMaidPlayerLine")
        MMELog.MasterDiagnostic("[MMEAlert SkyrimNet] Forced Milk Maid player generation result " + queued + " (1=queued); no NPC fallback")
        If diagnostic
            Debug.Notification(MMELocalization.Text("Forced Milk Maid Narration: player generation result [") + queued + "]")
        EndIf
        Return
    EndIf
    Actor listener = Game.GetPlayer()
    ; Forced conversion owns this one narration and explicitly selects the
    ; affected actor as speaker. No automatic-speaker fallback is allowed.
    prompt = MMEDialogueKnowledge.Append(prompt, milkMaid)
    Int result = SkyrimNetApi.DirectNarration(prompt, milkMaid, listener)
    MMELog.MasterDiagnostic("[MMEAlert SkyrimNet] Forced Milk Maid DirectNarration result " + result + " | speaker=" + actorName + " | listener=" + ResolveActorName(listener, "everyone nearby"))
    If diagnostic
        Debug.Notification(MMELocalization.Text("Forced Milk Maid Narration: result [") + result + "]")
        MMELog.Diagnostic("[MMEAlert SkyrimNet] Forced Milk Maid narration payload | " + prompt)
    EndIf
EndFunction

Function NarrateMilkMaidCurse(Actor milkMaid, String conversionMessage) Global
    String settingsFile = "/MMEAlerts/Settings"
    Bool diagnostic = MMELog.IsDiagnosticEnabled()
    If !IsExtensionsEnabled() || milkMaid == None || conversionMessage == ""
        Return
    EndIf
    If JsonUtil.GetIntValue(settingsFile, "enableForcedMilkMaidNarration", 1) != 1
        Return
    EndIf
    If !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        If diagnostic
            MMELog.Diagnostic("[MMEAlert SkyrimNet] forced Milk Maid narration skipped; Skyrim.Net unavailable or disabled")
        EndIf
        Return
    EndIf

    String actorName = ResolveActorName(milkMaid, "The affected Milk Maid")
    String prompt = MMENarrationText.Text("MilkMaidCreation", "narrate_milk_maid_curse_1", "conversion", conversionMessage, "actor", actorName)
    If milkMaid == Game.GetPlayer()
        MMEAlertsController bridge = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEAlertsController
        If bridge == None
            MMELog.Alarm("[MMEAlert SkyrimNet] Forced Milk Maid player narration skipped: callback script unavailable")
            Return
        EndIf
        String contextJson = "{\"playerInstructions\":\"" + EscapeJsonString(MMENarrationText.Text("Common", "player_instructions", "actor", actorName)) + "\",\"speaker\":\"" + EscapeJsonString(actorName) + "\",\"situation\":\"" + EscapeJsonString(prompt) + "\",\"milkKnowledge\":\"" + EscapeJsonString(MMEDialogueKnowledge.ForRequest(Game.GetPlayer(), "player self-comment")) + "\"}"
        Int queued = SkyrimNetApi.SendCustomPromptToLLM("mme_wearer_self_comment", "", contextJson, bridge, "MMEAlertsController", "OnForcedMilkMaidPlayerLine")
        MMELog.MasterDiagnostic("[MMEAlert SkyrimNet] Forced Milk Maid player generation result " + queued + " (1=queued); no NPC fallback")
        If diagnostic
            Debug.Notification(MMELocalization.Text("Forced Milk Maid Narration: player generation result [") + queued + "]")
        EndIf
        Return
    EndIf
    Actor listener = Game.GetPlayer()
    ; Forced conversion owns this one narration and explicitly selects the
    ; affected actor as speaker. No automatic-speaker fallback is allowed.
    prompt = MMEDialogueKnowledge.Append(prompt, milkMaid)
    Int result = SkyrimNetApi.DirectNarration(prompt, milkMaid, listener)
    MMELog.MasterDiagnostic("[MMEAlert SkyrimNet] Forced Milk Maid DirectNarration result " + result + " | speaker=" + actorName + " | listener=" + ResolveActorName(listener, "everyone nearby"))
    If diagnostic
        Debug.Notification(MMELocalization.Text("Forced Milk Maid Narration: result [") + result + "]")
        MMELog.Diagnostic("[MMEAlert SkyrimNet] Forced Milk Maid narration payload | " + prompt)
    EndIf
EndFunction

; Separate callbacks preserve the setting that authorized each asynchronous
; request. Both feed the same player-only playback boundary and never fall back
; to DirectNarration, which would select a nearby NPC instead of the player.
Function PlayNewMilkMaidPlayerLine(String response, Int success) Global
    PlayMilkMaidPlayerLine(response, success, False)
EndFunction

Function PlayForcedMilkMaidPlayerLine(String response, Int success) Global
    PlayMilkMaidPlayerLine(response, success, True)
EndFunction

Function PlayMilkMaidPlayerLine(String response, Int success, Bool forcedRoute) Global
    String routeName = "normal"
    String enabledKey = "enableMilkmaidCreatedNarration"
    Bool diagnostic = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMilkmaidCreatedNarrationDiagnostic", 0) == 1
    If forcedRoute
        routeName = "forced"
        enabledKey = "enableForcedMilkMaidNarration"
        diagnostic = MMELog.IsDiagnosticEnabled()
    EndIf
    If success != 1 || response == ""
        MMELog.MasterDiagnostic("[MMEAlert SkyrimNet] " + routeName + " Milk Maid player generation failed; no NPC fallback")
        Return
    EndIf
    If !IsExtensionsEnabled() || !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1 || JsonUtil.GetIntValue("/MMEAlerts/Settings", enabledKey, 1) != 1
        MMELog.Diagnostic("[MMEAlert SkyrimNet] " + routeName + " Milk Maid player playback cancelled: narration disabled")
        Return
    EndIf
    Actor playerActor = Game.GetPlayer()
    If playerActor == None || playerActor.IsChild()
        Return
    EndIf
    If MMEDialogueKnowledge.IsInstructionEcho(response)
        Return
    EndIf
    Int result = SkyrimNetApi.TriggerPlayerTTS(response)
    If result == 0
        StorageUtil.SetStringValue(playerActor, "MME.NewMaid.LastLine", response)
    EndIf
    MMELog.MasterDiagnostic("[MMEAlert SkyrimNet] " + routeName + " Milk Maid player TTS result " + result + " (0=accepted)")
    If diagnostic
        Debug.Notification(MMELocalization.Text("New Milk Maid Player Voice: result [") + result + "]")
        MMELog.Diagnostic("[MMEAlert SkyrimNet] " + routeName + " Milk Maid player line | " + response)
    EndIf
EndFunction

; Builds one line for the existing nearby scan. This never publishes or calls
; DirectNarration; SendNearbyArmorStatuses performs the single combined write.
String Function BuildNearbyArmorStatus(Actor candidate) Global
    ; Phase 1: require a real MME Milk Maid and inspect the currently worn slot-32
    ; form. This is called inside the existing 15-second nearby scan; do not add
    ; a second polling loop for armor status.
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableNearbyMilkArmorStatus", 1) != 1 || !IsRealMMEMilkmaid(candidate)
        Return ""
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None
        Return ""
    EndIf
    Armor wornArmor = candidate.GetWornForm(Armor.GetMaskForSlot(32)) as Armor
    Int armorClass = MMEArmorScript.ClassifyArmor(milkController, wornArmor, "poll", candidate)
    String armorType = MMEArmorScript.GetArmorTypeLabel(armorClass)
    String matchSource = MMEArmorScript.GetArmorClassificationSource(milkController, wornArmor)
    String actorName = ResolveActorName(candidate, "The Milk Maid")
    String armorName = "<none>"
    If wornArmor != None
        armorName = wornArmor.GetName()
        If armorName == ""
            armorName = MMELocalization.Text("<unnamed armor>")
        EndIf
    EndIf
    Bool diagnostic = MMEArmorScript.GetArmorDiagnostic()
    MMEArmorScript.ReportArmor(diagnostic, "nearby tracker checked | actor=" + actorName + " | armor=" + armorName + " | matched=" + matchSource + " | classification=" + armorType)
    If armorClass == 0 || armorClass == 4
        Return ""
    EndIf

    ; Phase 2: return one line only. The controller concatenates all qualifying
    ; actors and SendNearbyArmorStatuses performs the single external write.
    String content = MMENarrationText.Text("Armor", "build_nearby_armor_status_1", "actor", actorName)
    If armorClass == 2
        content = MMENarrationText.Text("Armor", "build_nearby_armor_status_2", "actor", actorName)
    ElseIf armorClass == 3
        content = MMENarrationText.Text("Armor", "build_nearby_armor_status_3", "actor", actorName)
    EndIf
    MMEArmorScript.ReportArmor(diagnostic, "nearby tracker queued | actor=" + actorName + " | armor=" + armorName + " | matched=" + matchSource + " | classification=" + armorType)
    Return content
EndFunction

; Deprecated polled armor summary; current equipment belongs in the actor prompt.
Function SendNearbyArmorStatuses(Actor playerActor, String statuses, Int armorCount) Global
    ; Deprecated: current milk/armor state is rendered by mme_actor_milk_state.
    ; Keep the signature for external/save compatibility; never publish stale TTL state.
    Return
EndFunction

; Requests one AI-generated reaction to the exact rendered situation selected
; by a normal game-time Thought. The rapid 15-second test never calls this.
Function NarrateMilkMaidThought(Actor milkMaid, Bool halfPlus, Int armorClass, String renderedThought) Global
    String settingsFile = "/MMEAlerts/Settings"
    Bool diagnostic = JsonUtil.GetIntValue(settingsFile, "traceMilkMaidThoughtsLogic", 0) == 1
    If !IsExtensionsEnabled() || JsonUtil.GetIntValue(settingsFile, "enableMilkMaidThoughtNarration", 1) != 1
        If diagnostic
            Debug.Notification(MMELocalization.Text("Thoughts narration: skipped - feature disabled"))
        EndIf
        Return
    EndIf
    If milkMaid == None || armorClass < 0 || armorClass > 3 || renderedThought == ""
        If diagnostic
            Debug.Notification(MMELocalization.Text("Thoughts narration: skipped - invalid actor, armor class, or Thought"))
        EndIf
        Return
    EndIf
    If !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        If diagnostic
            Debug.Notification(MMELocalization.Text("Thoughts narration: skipped - Skyrim.Net unavailable or disabled"))
        EndIf
        Return
    EndIf

    Float cooldown = JsonUtil.GetFloatValue("/MMEAlerts/SkyrimNet", "thoughtNarrationCooldownSeconds", 60.0)
    Float now = Utility.GetCurrentRealTime()
    Float last = JsonUtil.GetFloatValue(settingsFile, "lastMilkMaidThoughtNarrationRealTime", -1.0)
    If last > now
        last = -1.0
    EndIf
    If last >= 0.0 && now - last < cooldown
        If diagnostic
            Int remaining = (cooldown - (now - last)) as Int
            Debug.Notification(MMELocalization.Text("Thoughts narration: skipped - cooldown ") + remaining + MMELocalization.Text("s"))
        EndIf
        Return
    EndIf

    String actorName = ResolveActorName(milkMaid, "The Milk Maid")
    String fullnessState = "belowHalf"
    If halfPlus
        fullnessState = "halfPlus"
    EndIf
    String armorType = "No special armor"
    If armorClass > 0
        armorType = MMEArmorScript.GetArmorTypeLabel(armorClass)
    EndIf
    String content = MMENarrationText.Text("Thoughts", "narrate_milk_maid_thought_1", "thought", renderedThought, "actor", actorName)
    If diagnostic
        Debug.Notification(MMELocalization.Text("Thoughts narration: targeted DirectNarration for ") + actorName)
        MMELog.Diagnostic("[MMEThoughts] narration target=" + actorName + " | fullness=" + fullnessState + " | armor=" + armorType + " | tone=humorous/suggestive/playful | grounding=" + renderedThought)
    EndIf
    Actor reactionSpeaker = MMEDialogueKnowledge.SelfSpeaker(milkMaid)
    Actor reactionListener = milkMaid
    If reactionSpeaker != None
        reactionListener = Game.GetPlayer()
    EndIf
    content = MMEDialogueKnowledge.Append(content, reactionSpeaker)
    Int result = SkyrimNetApi.DirectNarration(content, reactionSpeaker, reactionListener)
    If result == 0
        JsonUtil.SetFloatValue(settingsFile, "lastMilkMaidThoughtNarrationRealTime", now)
        JsonUtil.Save(settingsFile, False)
        If diagnostic
            Debug.Notification(MMELocalization.Text("Thoughts narration: accepted [0]"))
        EndIf
    ElseIf diagnostic
        Debug.Notification(MMELocalization.Text("Thoughts narration: rejected [") + result + "]")
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet] Milk Maid Thought DirectNarration result " + result + " | target=" + actorName + " | " + content)
EndFunction

; The game-time DD Thought schedule is the cooldown. Every successful rendered
; event makes one narration attempt; there is deliberately no additional chance
; roll or shared normal-Thought real-time cooldown.
Function NarrateBoundMilkMaidThought(Actor milkMaid, String renderedThought) Global
    If !IsExtensionsEnabled() || milkMaid == None || renderedThought == ""
        MMELog.MasterDiagnostic("[MME Bound Thoughts] narration skipped | invalid request")
        Return
    EndIf
    If !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        MMELog.MasterDiagnostic("[MME Bound Thoughts] narration skipped | Skyrim.Net unavailable or disabled")
        Return
    EndIf
    String settingsFile = "/MMEAlerts/Settings"
    If JsonUtil.GetIntValue(settingsFile, "enableBoundMilkMaidThoughtNarration", 1) != 1
        MMELog.MasterDiagnostic("[MME Bound Thoughts] narration skipped | disabled in MCM")
        Return
    EndIf

    Int chance = JsonUtil.GetIntValue(settingsFile, "boundMilkMaidThoughtNarrationChance", 100)
    If chance < 0
        chance = 0
    ElseIf chance > 100
        chance = 100
    EndIf
    Int chanceRoll = 1
    If chance < 100
        chanceRoll = Utility.RandomInt(1, 100)
    EndIf
    If chanceRoll > chance
        MMELog.MasterDiagnostic("[MME Bound Thoughts] narration chance failed | roll=" + chanceRoll + " | chance=" + chance + "%")
        Return
    EndIf
    MMELog.MasterDiagnostic("[MME Bound Thoughts] narration chance passed | roll=" + chanceRoll + " | chance=" + chance + "%")

    String actorName = ResolveActorName(milkMaid, "The Milk Maid")
    String content = MMENarrationText.Text("Thoughts", "narrate_bound_milk_maid_thought_1", "thought", renderedThought, "actor", actorName)
    MMELog.MasterDiagnostic("[MME Bound Thoughts] narration dispatch | target=" + actorName)
    Actor reactionSpeaker = MMEDialogueKnowledge.SelfSpeaker(milkMaid)
    Actor reactionListener = milkMaid
    If reactionSpeaker != None
        reactionListener = Game.GetPlayer()
    EndIf
    content = MMEDialogueKnowledge.Append(content, reactionSpeaker)
    Int result = SkyrimNetApi.DirectNarration(content, reactionSpeaker, reactionListener)
    MMELog.MasterDiagnostic("[MME Bound Thoughts] narration result=" + result + " | target=" + actorName)
    MMELog.Diagnostic("[MMEAlert SkyrimNet] Bound Milk Maid Thought DirectNarration result " + result + " | target=" + actorName + " | " + content)
EndFunction

; Deprecated polled milk summary; current state belongs in the actor prompt.
Function SendNearbyMilkStatuses(Actor playerActor, String statuses, Int scannedCount, Int milkmaidCount) Global
    ; Deprecated: current milk/armor state is rendered by mme_actor_milk_state.
    ; Keep the signature for external/save compatibility; never publish stale TTL state.
    Return
EndFunction

; Records a confirmed false-to-true Milkmaid transition in SkyrimNet history.
Function SendMilkmaidCreated(Actor milkMaid) Global
    ; Creation is persistent history rather than temporary context. Validate the
    ; schema and JSON-escape rendered content before calling RegisterEvent.
    If !IsExtensionsEnabled()
        Return
    EndIf
    String settingsFile = "/MMEAlerts/SkyrimNet"
    Bool diagnostic = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableSkyrimNetCreationDiagnostic", 0) == 1
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableSkyrimNetMilkmaidCreated", 1) != 1
        Return
    EndIf
    If diagnostic
        Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: milkmaid_created handler reached"))
    EndIf
    If !IsAvailable()
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: milkmaid_created failed - SkyrimNet not detected"))
        EndIf
        MMELog.Diagnostic("[MMEAlert SkyrimNet] SkyrimNet.esp is not enabled; Milkmaid creation event skipped")
        Return
    EndIf
    If milkMaid == None
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: milkmaid_created failed - actor missing"))
        EndIf
        MMELog.Diagnostic("[MMEAlert SkyrimNet] Milkmaid creation event skipped; actor was None")
        Return
    EndIf
    If JsonUtil.GetIntValue(settingsFile, "enabled", 1) != 1
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: milkmaid_created failed - bridge disabled in JSON"))
        EndIf
        MMELog.Diagnostic("[MMEAlert SkyrimNet] Milkmaid creation event skipped; JSON bridge disabled")
        Return
    EndIf

    String actorName = milkMaid.GetDisplayName()
    If actorName == ""
        actorName = MMELocalization.Text("The actor")
    EndIf
    String template = MMENarrationText.GetRaw("MilkMaidCreation", "milkmaidCreatedMessage")
    If template == ""
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: milkmaid_created failed - message empty"))
        EndIf
        MMELog.Alarm("[MMEAlert SkyrimNet] Milkmaid creation event skipped; message was empty")
        Return
    EndIf
    String content = RenderMessage(template, actorName)
    EnsureMilkmaidCreatedSchema(diagnostic)
    String actorUuid = SkyrimNetApi.GetEntityUUID(milkMaid)
    If actorUuid == ""
        actorUuid = "<empty>"
    EndIf
    If diagnostic
        Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: milkmaid_created | ") + actorName + MMELocalization.Text(" | UUID ") + actorUuid)
        Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic payload: ") + content)
    EndIf
    String eventData = MMELocalization.Text("{\"content\":\"") + EscapeJsonString(content) + "\"}"
    If diagnostic
        Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic event data: ") + eventData)
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet] Calling persistent milkmaid_created | actor " + actorName + " | UUID " + actorUuid + " | " + eventData)
    Int result = SkyrimNetApi.RegisterEvent("milkmaid_created", eventData, milkMaid, None)
    If result != 0
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: persistent event rejected [") + result + "]")
        EndIf
        MMELog.Diagnostic("[MMEAlert SkyrimNet] SkyrimNet rejected milkmaid_created for " + actorName + " (code " + result + ")")
    Else
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: persistent event accepted [0]"))
        EndIf
        MMELog.Diagnostic("[MMEAlert SkyrimNet] Sent persistent milkmaid_created event: " + content)
    EndIf
EndFunction

; Escapes user-facing actor names before embedding them in structured event JSON.
String Function EscapeJsonString(String value) Global
    value = ReplaceAll(value, "\\", "\\\\")
    value = ReplaceAll(value, "\"", "\\\"")
    value = ReplaceAll(value, StringUtil.AsChar(10), "\\n")
    value = ReplaceAll(value, StringUtil.AsChar(13), "\\r")
    value = ReplaceAll(value, StringUtil.AsChar(9), "\\t")
    Return value
EndFunction

String Function ReplaceAll(String value, String token, String replacement) Global
    Int tokenLength = StringUtil.GetLength(token)
    If tokenLength <= 0
        Return value
    EndIf
    String result = ""
    Int start = 0
    Int found = StringUtil.Find(value, token, start)
    While found >= 0
        ; Substring length zero means the entire remainder, not an empty string.
        If found > start
            result = result + StringUtil.Substring(value, start, found - start)
        EndIf
        result = result + replacement
        start = found + tokenLength
        found = StringUtil.Find(value, token, start)
    EndWhile
    If start < StringUtil.GetLength(value)
        result = result + StringUtil.Substring(value, start)
    EndIf
    Return result
EndFunction

; Gives SkyrimNet a clean body format instead of its unknown-type [event_type] fallback.
Function EnsureMilkmaidCreatedSchema(Bool diagnostic) Global
    ; Schema registration is idempotent and performed lazily so Skyrim.Net load
    ; order cannot make quest initialization permanently miss the event type.
    If SkyrimNetApi.IsEventTypeRegistered("milkmaid_created")
        Return
    EndIf
    String fieldsJson = "[{\"name\":\"content\",\"type\":0,\"required\":true,\"description\":\"Milkmaid creation description\"}]"
    String formatsJson = "{\"recent_events\":\"{{content}}\",\"raw\":\"{{content}}\",\"compact\":\"{{content}}\",\"verbose\":\"{{content}}\"}"
    Int result = SkyrimNetApi.RegisterEventSchema("milkmaid_created", "milkmaid created", "An actor became an MME Milkmaid.", fieldsJson, formatsJson, False, 0)
    If diagnostic
        If result == 0
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: milkmaid schema registered [0]"))
        Else
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: milkmaid schema rejected [") + result + "]")
        EndIf
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet] milkmaid_created schema result " + result)
EndFunction

; Publishes the player's latest drink into scene context for ninety seconds.
Function SendMilkDrink(Actor drinker, Form drinkItem) Global
    ; Build one bounded Player context event after the drink pipeline confirms a
    ; supported item. Restraint changes prose only; it never changes milk effects.
    If !IsExtensionsEnabled()
        Return
    EndIf
    String settingsFile = "/MMEAlerts/SkyrimNet"
    Bool diagnostic = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableSkyrimNetDrinkDiagnostic", 0) == 1
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableSkyrimNetMilkDrinks", 1) != 1
        Return
    EndIf
    If !IsAvailable()
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: SkyrimNet not detected"))
        EndIf
        MMELog.Diagnostic("[MMEAlert SkyrimNet] SkyrimNet.esp is not enabled; drink event skipped")
        Return
    EndIf
    If drinker == None || drinkItem == None
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: missing drinker or item"))
        EndIf
        Return
    EndIf
    If JsonUtil.GetIntValue(settingsFile, "enabled", 1) != 1
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: bridge disabled in JSON"))
        EndIf
        Return
    EndIf

    String itemName = drinkItem.GetName()
    If itemName == ""
        itemName = MMELocalization.Text("an unnamed milk")
    EndIf
    String actorName = drinker.GetDisplayName()
    If actorName == ""
        actorName = MMELocalization.Text("The player")
    EndIf

    String template = MMENarrationText.GetRaw("MilkDrinking", "drinkMessage")
    String content = MMENarrationText.Render(template, "actor", actorName, "item", itemName)
    String restrainedContent = BuildRestrainedPlayerDrinkContent(drinker, itemName)
    If restrainedContent != ""
        content = restrainedContent
    EndIf
    If diagnostic
        String buildVersion = SkyrimNetApi.GetBuildVersion()
        String buildType = SkyrimNetApi.GetBuildType()
        String actorUuid = SkyrimNetApi.GetEntityUUID(drinker)
        If actorUuid == ""
            actorUuid = "<empty>"
        EndIf
        Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: v") + buildVersion + " " + buildType + MMELocalization.Text(" | player UUID ") + actorUuid)
        Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic payload: ") + content)
    EndIf
    Int ttlMs = JsonUtil.GetIntValue(settingsFile, "drinkTtlMs", 90000)
    Int result = SkyrimNetApi.RegisterShortLivedEvent("milk_drink_player", "milk_drink", content, "{}", ttlMs, drinker, None)
    If result != 0
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: short-lived event rejected [") + result + "]")
        EndIf
        MMELog.Diagnostic("[MMEAlert SkyrimNet] SkyrimNet rejected milk drink event for " + actorName + " (code " + result + ")")
    Else
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: short-lived event accepted [0]"))
        EndIf
        MMELog.Diagnostic("[MMEAlert SkyrimNet] Sent 90-second milk drink event: " + content)
    EndIf
EndFunction

Function SendMilkingEvent(Actor milkMaid, String messageKey) Global
    ; Start/end share one implementation but retain distinct stable event IDs.
    ; Validate all gates before rendering configurable templates or calling API.
    If !IsExtensionsEnabled()
        Return
    EndIf
    Bool diagnostic = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableSkyrimNetMilkingDiagnostic", 0) == 1
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableSkyrimNetMilkingEvents", 1) != 1
        Return
    EndIf
    String eventId = "milking_start"
    String eventType = "milking_start"
    If messageKey == "endMessage"
        eventId = "milking_end"
        eventType = "milking_end"
    EndIf
    If diagnostic
        Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: ") + eventType + MMELocalization.Text(" handler reached"))
    EndIf
    If !IsAvailable()
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: ") + eventType + MMELocalization.Text(" failed - SkyrimNet not detected"))
        EndIf
        MMELog.Diagnostic("[MMEAlert SkyrimNet] SkyrimNet.esp is not enabled; milking event skipped")
        Return
    EndIf
    String settingsFile = "/MMEAlerts/SkyrimNet"
    If milkMaid == None
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: ") + eventType + MMELocalization.Text(" failed - actor missing"))
        EndIf
        MMELog.Diagnostic("[MMEAlert SkyrimNet] " + eventType + " skipped; actor was None")
        Return
    EndIf
    If JsonUtil.GetIntValue(settingsFile, "enabled", 1) != 1
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: ") + eventType + MMELocalization.Text(" failed - bridge disabled in JSON"))
        EndIf
        MMELog.Diagnostic("[MMEAlert SkyrimNet] " + eventType + " skipped; JSON bridge disabled")
        Return
    EndIf

    String actorName = milkMaid.GetDisplayName()
    If actorName == ""
        actorName = MMELocalization.Text("The Milk Maid")
    EndIf

    String template = MMENarrationText.GetRaw("Milking", messageKey)
    If template == ""
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: ") + eventType + MMELocalization.Text(" failed - message empty"))
        EndIf
        MMELog.Alarm("[MMEAlert SkyrimNet] Empty message for " + messageKey + "; event skipped")
        Return
    EndIf

    String content = RenderMessage(template, actorName)
    Int ttlMs = JsonUtil.GetIntValue(settingsFile, "milkingTtlMs", 60000)
    String actorUuid = SkyrimNetApi.GetEntityUUID(milkMaid)
    If actorUuid == ""
        actorUuid = "<empty>"
    EndIf
    If diagnostic
        Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: ") + eventType + " | " + actorName + MMELocalization.Text(" | UUID ") + actorUuid + MMELocalization.Text(" | TTL ") + ttlMs)
        Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic payload: ") + content)
        Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: calling short-lived API"))
    EndIf
    MMELog.Diagnostic("[MMEAlert SkyrimNet] Calling " + eventType + " | actor " + actorName + " | UUID " + actorUuid + " | TTL " + ttlMs + " | " + content)
    Int result = SkyrimNetApi.RegisterShortLivedEvent(eventId, eventType, content, "{}", ttlMs, milkMaid, None)
    If result != 0
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: ") + eventType + MMELocalization.Text(" rejected [") + result + "]")
        EndIf
        MMELog.Diagnostic("[MMEAlert SkyrimNet] SkyrimNet rejected " + messageKey + " for " + actorName + " (code " + result + ")")
    Else
        If diagnostic
            Debug.Notification(MMELocalization.Text("Skyrim.Net Diagnostic: ") + eventType + MMELocalization.Text(" accepted [0]"))
        EndIf
        MMELog.Diagnostic("[MMEAlert SkyrimNet] Sent 60-second " + eventType + " event: " + content)
    EndIf
EndFunction

; Returns an empty string unless MME's optional DD bridge positively reports
; armbinder/yoke arm restraint for this exact crossing actor.
String Function BuildRestrainedCapacityContent(Actor milkMaid, Int crossing) Global
    If milkMaid == None || !MMEAlertsController.AreArmsRestrained(milkMaid)
        Return ""
    EndIf
    String actorName = ResolveActorName(milkMaid, "The Milk Maid")
    If crossing == 2
        Return MMENarrationText.Text("Fullness", "build_restrained_capacity_content_1", "actor", actorName)
    ElseIf crossing == 1
        Return MMENarrationText.Text("Fullness", "build_restrained_capacity_content_2", "actor", actorName)
    EndIf
    Return ""
EndFunction

; Builds the actor-specific periodic status and performs exactly one restraint
; selection before returning either the existing normal text or its exact DD variant.
String Function BuildMilkStatus(Actor milkMaid, Int milkState) Global
    If milkMaid == None
        Return ""
    EndIf
    String actorName = ResolveActorName(milkMaid, "This Milk Maid")
    If MMEAlertsController.AreArmsRestrained(milkMaid)
        If milkState == 2
            Return MMENarrationText.Text("Fullness", "build_milk_status_1", "actor", actorName)
        ElseIf milkState == 1
            Return MMENarrationText.Text("Fullness", "build_milk_status_2", "actor", actorName)
        EndIf
        Return MMENarrationText.Text("Fullness", "build_milk_status_3", "actor", actorName)
    EndIf
    If milkState == 2
        Return MMENarrationText.Text("Fullness", "build_milk_status_4", "actor", actorName)
    ElseIf milkState == 1
        Return MMENarrationText.Text("Fullness", "build_milk_status_5", "actor", actorName)
    EndIf
    Return MMENarrationText.Text("Fullness", "build_milk_status_6", "actor", actorName)
EndFunction

String Function BuildRestrainedPlayerDrinkContent(Actor playerActor, String drinkName) Global
    If playerActor == None || !MMEAlertsController.AreArmsRestrained(playerActor)
        Return ""
    EndIf
    Return MMENarrationText.Text("MilkDrinking", "build_restrained_player_drink_content_1", "milkName", drinkName)
EndFunction

String Function ResolveActorName(Actor actorRef, String fallbackName) Global
    If actorRef == None
        Return fallbackName
    EndIf
    String actorName = actorRef.GetDisplayName()
    If actorName == ""
        ActorBase baseInfo = actorRef.GetLeveledActorBase()
        If baseInfo != None
            actorName = baseInfo.GetName()
        EndIf
    EndIf
    If actorName == ""
        actorName = fallbackName
    EndIf
    Return actorName
EndFunction

String Function RenderMessage(String template, String actorName) Global
    Return MMENarrationText.Render(template, "actor", actorName)
EndFunction

String Function RenderToken(String template, String token, String value) Global
    Int tokenIndex = StringUtil.Find(template, token)
    If tokenIndex < 0
        Return template
    EndIf

    String beforeToken = ""
    If tokenIndex > 0
        beforeToken = StringUtil.Substring(template, 0, tokenIndex)
    EndIf
    String afterToken = StringUtil.Substring(template, tokenIndex + StringUtil.GetLength(token))
    Return beforeToken + value + afterToken
EndFunction

; Text-only decorators. Existing status/role functions remain unchanged.
String Function MilkLoreText(Actor participant) Global
    TracePromptCallback("MilkLoreText", participant, "entry")
    If participant == None || !IsExtensionsEnabled() || !IsAvailable()
        Return PromptCallbackReturn("MilkLoreText", participant, "", "missing actor, Extensions disabled, or Skyrim.Net absent")
    EndIf
    ; General lore is supplied by Skyrim.Net knowledge packs. Keep confirmed identity.
    String output = ""
    If IsRealMMEMilkmaid(participant)
        output = MMENarrationText.Text("Lore", "milkmaid_lore", "actor", ResolveActorName(participant, "The Milk Maid"))
    EndIf
    Return PromptCallbackReturn("MilkLoreText", participant, output, "current lore composed")
EndFunction

String Function BreastfeedingGuidanceText(Actor participant) Global
    TracePromptCallback("BreastfeedingGuidanceText", participant, "entry")
    String role = BreastfeedingPromptRole(participant)
    If role != "source" && role != "drinker"
        Return PromptCallbackReturn("BreastfeedingGuidanceText", participant, "", "no source or drinker role")
    EndIf
    String guidance = MMENarrationText.Text("Breastfeeding", "guidance", "actor", ResolveActorName(participant, "The participant"), "role", role)
    Return PromptCallbackReturn("BreastfeedingGuidanceText", participant, guidance, "current role-aware guidance composed")
EndFunction

; Focused callback boundaries: no polling, lore dump, notification or game-state write.
Function TracePromptCallback(String callbackName, Actor target, String detail) Global
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enablePapyrusTrace", 0) != 1 || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableSkyrimNetPromptDiagnostic", 0) != 1
        Return
    EndIf
    MMELog.MasterDiagnostic("[MME Prompt Callback] callback=" + callbackName + " | actor=" + target + " | " + detail)
EndFunction

String Function PromptCallbackReturn(String callbackName, Actor target, String value, String reason) Global
    ; Preserve the exact existing callback result. Skyrim.Net owns decoding/caching.
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enablePapyrusTrace", 0) == 1 && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableSkyrimNetPromptDiagnostic", 0) == 1
        String kind = "text"
        If value == ""
            kind = "empty"
        ElseIf value == "true" || value == "false" || value == "source" || value == "drinker"
            kind = "scalar:" + value
        ElseIf StringUtil.Substring(value, 0, 1) == "{"
            kind = "object-shaped text; not a parse validation"
        EndIf
        TracePromptCallback(callbackName, target, "return | reason=" + reason + " | PapyrusType=String | shape=" + kind + " | characters=" + StringUtil.GetLength(value))
    EndIf
    Return value
EndFunction


; Save-compatible sink for older queued startup feedback. The persistent scene
; service now owns the request-bound player reaction; never request NPC speech.
Function NarrateShoutBreastfeeding(Actor npc, String route) Global
    MMELog.MasterDiagnostic("[MME Shout Voice] old NPC narration callback ignored")
EndFunction

Bool Function IsShoutPlayerVoiceEnabled() Global
    Return MMEShoutBreastfeedingBridge.IsEnabled() && IsAvailable() && JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) == 1 && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableShoutBreastfeedingNarration", 1) == 1
EndFunction

Bool Function QueueShoutPlayerLine(Actor npc, String route, String replyTag) Global
    If !IsShoutPlayerVoiceEnabled() || !MMEShoutBreastfeedingBridge.Safe(npc)
        Return False
    EndIf
    Actor playerActor = Game.GetPlayer()
    MMEAlertsController bridge = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEAlertsController
    If bridge == None
        MMEShoutBreastfeedingBridge.Alarm(playerActor, "player voice callback unavailable")
        Return False
    EndIf
    String situation = MMENarrationText.Text("ShoutBreastfeeding", route, "actor", ResolveActorName(npc, "the other participant"))
    If situation == ""
        Return False
    EndIf
    String instructions = MMENarrationText.Text("Common", "player_instructions", "actor", ResolveActorName(playerActor, "The player"))
    String contextJson = "{\"playerInstructions\":\"" + EscapeJsonString(instructions) + "\",\"speaker\":\"" + EscapeJsonString(ResolveActorName(playerActor, "The player")) + "\",\"situation\":\"" + EscapeJsonString(situation) + "\",\"milkKnowledge\":\"" + EscapeJsonString(MMEDialogueKnowledge.ForRequest(Game.GetPlayer(), "player self-comment")) + "\",\"replyTag\":\"" + EscapeJsonString(replyTag) + "\"}"
    Int queued = SkyrimNetApi.SendCustomPromptToLLM("mme_wearer_self_comment", "", contextJson, bridge, "MMEAlertsController", "OnShoutPlayerLine")
    MMELog.MasterDiagnostic("[MME Shout Voice] player generation | tag=" + replyTag + " | route=" + route + " | queue=" + queued)
    If queued != 1
        MMEShoutBreastfeedingBridge.Alarm(playerActor, "player reaction queue rejected")
    EndIf
    Return queued == 1
EndFunction

Bool Function PlayShoutPlayerLine(String line, String replyTag) Global
    If !IsShoutPlayerVoiceEnabled() || !MMEShoutBreastfeedingBridge.Safe(Game.GetPlayer())
        Return False
    EndIf
    If !SkyrimNetApi.IsPlayerTTSFinished()
        MMELog.MasterDiagnostic("[MME Shout Voice] playback skipped | player voice busy | tag=" + replyTag)
        Return False
    EndIf
    If MMEDialogueKnowledge.IsInstructionEcho(line)
        Return False
    EndIf
    Int result = SkyrimNetApi.TriggerPlayerTTS(line)
    MMELog.MasterDiagnostic("[MME Shout Voice] player-only TTS | tag=" + replyTag + " | result=" + result)
    If result != 0
        MMEShoutBreastfeedingBridge.Alarm(Game.GetPlayer(), "player reaction playback rejected")
    EndIf
    Return result == 0
EndFunction

; Explicit source speaker: NPC feeder speaks to the drinker, never vice versa.
Int Function RequestShoutFeederReaction(Actor feeder, Actor drinker, Int requestID) Global
    If !IsShoutPlayerVoiceEnabled() || !MMEShoutBreastfeedingBridge.Safe(feeder) || !MMEShoutBreastfeedingBridge.Safe(drinker) || feeder == Game.GetPlayer()
        MMELog.MasterDiagnostic("[MME BF Feeder Voice] skipped before dispatch | request=" + requestID + " | feeder unavailable or narration disabled")
        Return -1
    EndIf
    String prompt = MMENarrationText.Text("ShoutBreastfeeding", "source_reaction", "actor", ResolveActorName(feeder, "The feeder"))
    If prompt == ""
        MMEShoutBreastfeedingBridge.Alarm(feeder, "feeder reaction prompt was empty")
        Return -1
    EndIf
    prompt = MMEDialogueKnowledge.Append(prompt, feeder)
    MMEDebug service = MMEGroupShoutController.ServiceForActor(feeder)
    If service == None || service.GetBreastfeedingRequestState(requestID) != "started" || !service.IsShoutBreastfeedingSource(feeder)
        MMELog.MasterDiagnostic("[MME BF Feeder Voice] skipped before API | request=" + requestID + " | scene no longer current")
        Return -1
    EndIf
    Int result = SkyrimNetApi.DirectNarration(prompt, feeder, drinker)
    MMELog.MasterDiagnostic("[MME BF Feeder Voice] dispatch | request=" + requestID + " | speaker=" + feeder + " | listener=" + drinker + " | characters=" + StringUtil.GetLength(prompt) + " | result=" + result)
    If result != 0
        MMEShoutBreastfeedingBridge.Alarm(feeder, "Skyrim.Net rejected the feeder reaction request")
    EndIf
    Return result
EndFunction

; Dungeon text is optional and never owns sequence state or completion.
Function NarrateDungeonTrap(Actor subject, String prompt, Bool completed = False, Int kind = 2) Global
    If subject == None || subject.IsChild() || subject.IsDead() || subject.IsDisabled() || prompt == "" || !IsExtensionsEnabled() || !IsAvailable()
        Return
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        Return
    EndIf
    MMEDungeonTrapReactions.Publish(subject, prompt, completed, kind)
EndFunction

Function PublishHiddenArmorTrap(Actor subject, String description) Global
    If subject == None || description == "" || !IsExtensionsEnabled() || !IsAvailable() || JsonUtil.GetIntValue("/MMEAlerts/SkyrimNet", "enabled", 1) != 1
        Return
    EndIf
    Int result = SkyrimNetApi.RegisterShortLivedEvent("mme_hidden_armor_" + subject.GetFormID(), "mme_hidden_armor", description, "{}", 120000, subject, None)
    MMELog.MasterDiagnostic("[MME Attachment Trap] SkyrimNet event | actor=" + subject + " | result=" + result)
EndFunction
