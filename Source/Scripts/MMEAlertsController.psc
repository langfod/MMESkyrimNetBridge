Scriptname MMEAlertsController extends Quest

Function OnShoutPlayerLine(String response, Int success)
    If MMEGroupShoutController.RoutePlayerReply(response, success)
        Return
    EndIf
    MMEDebug service = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEDebug
    If service != None
        service.HandleShoutPlayerLine(response, success)
    EndIf
EndFunction

Function OnPostMilkingPlayerLine(String response, Int success)
    MMEPostMilking.PlayPlayerLine(response, success)
EndFunction

; Skyrim.Net requires an instance callback on an attached quest script.
; Keep all API calls and playback gates inside the publication boundary.
Function OnTentaclePlayerLine(String response, Int success)
    MMEAlertsSkyrimNet.PlayTentaclePlayerLine(response, success)
EndFunction

Function OnDwemerEffectPlayerLine(String response, Int success)
    MMEAlertsSkyrimNet.PlayDwemerEffectPlayerLine(response, success)
EndFunction

Function OnDwemerSuitPlayerLine(String response, Int success)
    MMEAlertsSkyrimNet.PlayDwemerSuitPlayerLine(response, success)
EndFunction

Function OnNewMilkMaidPlayerLine(String response, Int success)
    MMEAlertsSkyrimNet.PlayNewMilkMaidPlayerLine(response, success)
EndFunction

Function OnForcedMilkMaidPlayerLine(String response, Int success)
    MMEAlertsSkyrimNet.PlayForcedMilkMaidPlayerLine(response, success)
EndFunction

Function OnChestCursePlayerLine(String response, Int success)
    MMEChestCurseNarration.PlayPlayerLine(response, success)
EndFunction

Function OnMilkCravingPlayerLine(String response, Int success)
    MMEAlertsSkyrimNet.PlayMilkCravingPlayerLine(response, success)
EndFunction

; ---------------------------------------------------------------------------
; Controller-owned persistent state
; ---------------------------------------------------------------------------
; This quest is the long-lived coordinator for native events and periodic work.
; All timed features share one OnUpdate schedule below; adding an independent
; polling quest should be a last resort. Each Next* value is an absolute real-
; time deadline.
String SettingsFile = "/MMEAlerts/Settings"
String StateKey = "MMEAlerts.CapacityState"
String MilkingStateKey = "MMEAlerts.IsMilking"
String KnownMilkmaidKey = "MMEExtensions.KnownMilkmaid"
String PendingMilkmaidKey = "MMEExtensions.PendingMilkmaid"
String EffectOwnedMilkmaidKey = "MMEExtensions.PendingMilkmaid.EffectOwned"
String DhlpSuspendedKey = "MMEExtensions.DhlpSuspended"
String AutoSelfMilkingPendingKey = "MMEExtensions.AutoSelfMilking.Pending"
String AutoSelfMilkingDueKey = "MMEExtensions.AutoSelfMilking.Due"
String AutoSelfMilkingDispatchKey = "MMEExtensions.AutoSelfMilking.Dispatched"
Float NearbyRange = 2000.0
Float NextCapacityUpdate = 0.0
Float NextMilkLeakUpdate = 0.0
Float NextArousalEffectUpdate = 0.0
Float NextBodyEffectsUpdate = 0.0
Float NextMovementSlapUpdate = 0.0
Int MovementSlapInstance = -1
Int MovementSlapGeneration = 0
Int MovementSlapSession = -1
Bool MovementSlapUpdating = False
Bool MovementSlapAlarmActive = False
Bool MovementSlapNotificationAlarmActive = False
String MovementSlapLastBlockReason = "<not checked>"
Actor MovementSlapPlayer = None
MilkQUEST MovementSlapMilkController = None
Sound MovementSlapSound = None
Int MovementSoundChoice = -1
Int MovementSoundRoute = -1
Float NextSkyrimNetUpdate = 0.0
Float NextDebugUpdate = 0.0
Float NextThoughtDebugUpdate = 0.0
Float NextArmorCheck = 0.0
Float NextArmorReminder = 0.0
Int ArmorReminderRetries = 0
Float NextOStimBreastfeedingWatchdog = 0.0
Float NextSexLabFallbackCheck = 0.0
Float NextOManiaCompatibilityCheck = 0.0
Float NextInnPalaceDrink = 0.0
Location PendingInnPalaceVenue = None
Int PendingInnPalaceVenueKind = 0
Int SexLabFallbackCheckAttempts = 0
Bool OpeningDialogueAlarmActive = False
Float NextThoughtGameTime = 0.0
Float NextBoundThoughtGameTime = 0.0
Float NextInjectionGameTime = 0.0
Float NextTentacleDiscovery = 0.0
Float NextDwemerEffectGameTime = 0.0
Float NextSorenessHour
Bool sorenessDrawing
Float NextBreastBounceGameTime = 0.0
Float NextMilkCravingGameTime = 0.0
Float NextMilkCravingGiveInGameTime = 0.0
Float NextAutoSelfMilkingGameTime = 0.0
Actor ActiveMilkCravingActor = None
Actor PendingBreastBounceActor = None
Float NextBreastBouncePresentation = 0.0
String ArmorCheckReminderShownAtKey = "MMEExtensions.ArmorReminder.ShownAt"
String ArmorCheckReminderAttemptAtKey = "MMEExtensions.ArmorReminder.AttemptAt"
Bool Property OStimDialogueAvailable Auto Conditional

Bool Function IsExtensionsEnabled() Global
    Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMMEExtensions", 1) == 1
EndFunction

; True while an external mod has sent dhlp-Suspend and has not yet sent
; dhlp-Resume. DHLP is a player-scoped convention, so NPC reactions do not
; consult this flag.
Bool Function IsDhlpSuspended() Global
    Return StorageUtil.GetIntValue(None, "MMEExtensions.DhlpSuspended", 0) == 1
EndFunction

; Quest startup registers MME events and initializes the player monitor/poller.
Event OnInit()
    MMETrapArmorDialogue.SyncVendorSwitch()
    InitializeController(True)
EndEvent

; Restores event registrations and abilities; called at startup and after load.
; Internal MCM refreshes remain silent; true launch/load entry points request
; one compact engine-on status after initialization is complete.
Function InitializeController(Bool reportStatus = False)
    If reportStatus
        MMEExtensionsNative.ReportMasterLoggingState(JsonUtil.GetIntValue(SettingsFile, "enablePapyrusTrace", 0) == 1, "game initialization")
    EndIf
    RegisterForModEvent("MMEExtensions_SorenessFeedback", "OnSorenessFeedback")
    MMEMovementSounds.MigrateFullRoutes()
    MMEExhaustion.Recover()
    MMEDungeonTrapEquipment.Recover()
    MMEAutoRelief.Recover()
    RegisterForModEvent("MMEExtensions_AutoPatronOutcome", "OnAutoPatronOutcome")
    RegisterForModEvent("MMEExtensions_BreastfeedingStarted", "OnAutomaticBreastfeedingStarted")
    RegisterDeveloperChestEvent()
    If IsExtensionsEnabled()
        MMEArmorFamiliarity.Observe(MMEExtensionsNative.GetNearbyActors(2000.0))
    EndIf
    MMELocalization.Initialize()
    MMENarrationText.ReloadAll()
    MMEOriginalSettings.EnsurePreferredMilkDefault()
    MMETentacleTiers.Recover()
    UnregisterForModEvent("MMEExtensions_MaidBodyTrace")
    RegisterForModEvent("MMEExtensions_MaidBodyTrace", "OnMaidBodyTrace")
    UnregisterForModEvent("MMEExtensions_MaidBodyComplete")
    RegisterForModEvent("MMEExtensions_MaidBodyComplete", "OnMaidBodyComplete")
    MMEMaidBodyScaling.ReconcileAll("controller initialized", True)
    StopMovementSlap("controller initialization")
    MMEMovementSoundPlayback.Reset("controller initialization")
    MovementSlapPlayer = Game.GetPlayer()
    MovementSlapMilkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    MovementSlapSound = None
    MovementSoundChoice = -1
    MovementSoundRoute = -1
    UnregisterForModEvent("MMEExtensions_MovementSlapPause")
    RegisterForModEvent("MMEExtensions_MovementSlapPause", "OnMovementSlapPause")
    RegisterForModEvent("MMEExtensions_MovementAudioTrace", "OnMovementAudioTrace")
    RegisterForModEvent("MMEExtensions_MovementAudioAlarm", "OnMovementAudioAlarm")
    ; Phase 1: refresh conditional forms and recover legacy animation state
    ; before honoring the master toggle. The OStim Global must also be correct
    ; while disabled so Skyrim cannot retain a stale dialogue choice.
    RefreshOStimDialogueAvailability()
    MMELog.MasterDiagnostic("[MME Extensions DD] bridge availability | available=" + IsDeviousDevicesAvailable() + " | source=controller initialization")
    MMEArmorScript.RestorePlayerMovementIfNeeded(Game.GetPlayer(), MMEArmorScript.GetArmorDiagnostic())
    MMEArmorIntroduction.RestorePlayerMovementIfNeeded(Game.GetPlayer(), "controller initialization")
    MMEReactionAnimation.RestorePlayerMovementIfNeeded(Game.GetPlayer(), "controller initialization")
    If !IsExtensionsEnabled()
        DisableController()
        If reportStatus
            MMELog.Status("[MME Extensions] disabled | controller inactive")
        EndIf
        Return
    EndIf
    ; Re-apply the configurable stripping master toggle so MME's own stripping
    ; state stays consistent with this feature after load and init.
    MMEArmorScript.ApplyArmorStrippingMasterToggle()
    ; Phase 2: refresh framework-derived gates and register integrations. Event
    ; registration is deliberately idempotent: unregister first so save reloads
    ; and MCM upgrades cannot accumulate duplicate callbacks.
    BeginSexLabFallbackGrace("controller initialization")
    RegisterMilkingEvents()
    RegisterDhlpEvents()
    MMEDwemerArmor.ValidateConfiguration()
    MMETimedArmorLock.AuditCatalogs()
    MMETimedArmorLock.RecoverAfterLoad()
    ; Resolve or discard verification work retained across a save/load before
    ; the shared real-time scheduler is armed again.
    MMEArmorRemoval.ResolveDueVerifications(Utility.GetCurrentRealTime())
    ; Do not enter scripts whose bytecode imports SkyrimNetApi when the optional
    ; plugin is absent. Their internal guards remain defense in depth, but this
    ; outer boundary keeps the non-Skyrim.Net startup path completely isolated.
    If Game.GetModByName("SkyrimNet.esp") != 255
        MMEAlertsSkyrimNet.RegisterPromptDecorator()
        UnregisterForModEvent("MMEExtensions_NarrationEditorResult")
        RegisterForModEvent("MMEExtensions_NarrationEditorResult", "OnPromptLoreEdited")
        MMESkyrimNetVoiceControls.RegisterSelfMilkingAction()
    EndIf
    UnregisterForModEvent("MMEExtensions_Lifecycle")
    RegisterForModEvent("MMEExtensions_Lifecycle", "OnNativeLifecycle")
    UnregisterForModEvent("MMEExtensions_MMEEffectApplied")
    RegisterForModEvent("MMEExtensions_MMEEffectApplied", "OnMMEEffectApplied")
    UnregisterForModEvent("MMEExtensions_MMEEffectRemoved")
    RegisterForModEvent("MMEExtensions_MMEEffectRemoved", "OnMMEEffectRemoved")
    ; The service reminder uses Papyrus's menu event instead of the native
    ; TESTopicInfoEvent observer. Refresh this registration after every load.
    UnregisterForMenu("Dialogue Menu")
    RegisterForMenu("Dialogue Menu")
    UnregisterForMenu("Journal Menu")
    RegisterForMenu("Journal Menu")
    ; Reminder timestamps are shared through StorageUtil so redundant controller
    ; initialization cannot clear an active cooldown.
    UnregisterForModEvent("MMEExtensions_ArmorEquipped")
    RegisterForModEvent("MMEExtensions_ArmorEquipped", "OnArmorEquipped")
    UnregisterForModEvent("MMEExtensions_ArmorUnequipped")
    RegisterForModEvent("MMEExtensions_ArmorUnequipped", "OnArmorUnequipped")
    MMECustomArmorRegistry.AuditRegistry()
    MMEDwemerAttachment.ReportLegacy()
    MMEItemAttachments.ReportMigration()
    MMEMaidWeightScaling.ReconcileAll("controller initialized")
    MMEBodyEffects.Reconcile("controller initialized")
    MMEMilkingEquipmentRefit.Reconcile("controller initialized")
    UnregisterForModEvent("MMEExtensions_DungeonBossChestActivated")
    RegisterForModEvent("MMEExtensions_DungeonBossChestActivated", "OnDungeonBossChestActivated")
    UnregisterForModEvent("MMEExtensions_DungeonRegularChestActivated")
    RegisterForModEvent("MMEExtensions_DungeonRegularChestActivated", "OnDungeonRegularChestActivated")
    UnregisterForModEvent("MMEExtensions_InnPalaceEntered")
    RegisterForModEvent("MMEExtensions_InnPalaceEntered", "OnInnPalaceEntered")
    UnregisterForModEvent("MMEExtensions_InnPalaceExited")
    RegisterForModEvent("MMEExtensions_InnPalaceExited", "OnInnPalaceExited")
    UnregisterForModEvent("MME_AddMilkMaid")
    RegisterForModEvent("MME_AddMilkMaid", "OnMMEAddMilkmaidRequested")
    RefreshOManiaCompatibility()
    ; Phase 3: repair the player monitoring ability on the one known bytecode
    ; migration. Existing active effects retain their original script instance,
    ; so remove/re-add is required when the tracker implementation changes.
    UnregisterForUpdate()
    Spell monitorAbility = Game.GetFormFromFile(0x000805, "MMEAlert.esp") as Spell
    If monitorAbility != None
        ; Recreate the active effect once when its drink-tracker implementation
        ; changes. Existing saves otherwise keep the pre-tracker effect instance.
        If JsonUtil.GetIntValue(SettingsFile, "playerDrinkMonitorVersion", 0) < 12
            If Game.GetPlayer().HasSpell(monitorAbility)
                Game.GetPlayer().RemoveSpell(monitorAbility)
            EndIf
            Game.GetPlayer().AddSpell(monitorAbility, False)
            JsonUtil.SetIntValue(SettingsFile, "playerDrinkMonitorVersion", 12)
            JsonUtil.Save(SettingsFile, False)
        ElseIf !Game.GetPlayer().HasSpell(monitorAbility)
            Game.GetPlayer().AddSpell(monitorAbility, False)
        EndIf
    EndIf
    ; Phase 4: start shared schedules, then baseline existing Milk Maids. The
    ; baseline prevents established actors from being narrated as new creations.
    UpdatePolling()
    RefreshGameTimeScheduling()
    BaselineKnownMilkmaids()
    If reportStatus
        String skyrimNetState = "unavailable"
        If MMEAlertsSkyrimNet.IsAvailable()
            skyrimNetState = "available"
        EndIf
        MMELog.Status("[MME Extensions] ready | core events registered | Skyrim.Net=" + skyrimNetState)
    EndIf
EndFunction

; The native bridge has already restricted this event to curated vanilla/DLC
; boss-chest bases. The sender is the actor who activated the placed chest;
; chestIdentity uniquely keys the one-shot roll without a record override.
Event OnDungeonBossChestActivated(String eventName, String chestIdentity, Float dwemerRuinFlag, Form sender)
    Bool masterTraceEnabled = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enablePapyrusTrace", 0) == 1
    MMEExtensionsNative.ReportBossChestLoggingSetting(chestIdentity, masterTraceEnabled)
    If !MMEChestEventPool.ChestEnabled(True)
        MMELog.MasterDiagnostic("[MME Boss Chest] chest=" + chestIdentity + " | chest traps disabled")
        Return
    EndIf
    If MMEChestEventPool.CoolingDown()
        MMELog.MasterDiagnostic("[MME Boss Chest] shared cooldown | chest=" + chestIdentity)
        Return
    EndIf
    If MMEMimicPlacement.IsClaimed(chestIdentity)
        MMELog.MasterDiagnostic("[MME Boss Chest] claimed by mimic | chest=" + chestIdentity)
        Return
    EndIf
    Actor targetActor = sender as Actor
    Bool inDwemerRuin = dwemerRuinFlag >= 0.5
    MMELog.MasterDiagnostic("[MME Extensions Dungeon Chest] native boss activation | chest=" + chestIdentity + " | Dwemer ruin=" + inDwemerRuin)
    If masterTraceEnabled && MMELog.IsDiagnosticEnabled()
        MMEChestTrapTargets.ReportBossCandidates(targetActor, chestIdentity)
    EndIf
    MMEChestEventPool.HandleActivation(targetActor, chestIdentity, inDwemerRuin, True)
EndEvent

Event OnDungeonRegularChestActivated(String eventName, String chestIdentity, Float dwemerRuinFlag, Form sender)
    MMEChestEventPool.HandleActivation(sender as Actor, chestIdentity, dwemerRuinFlag >= 0.5)
EndEvent

Event OnInnPalaceEntered(String eventName, String unusedText, Float venueKindValue, Form sender)
    Location venue = sender as Location
    Int venueKind = venueKindValue as Int
    If venue == None
        Return
    EndIf
    ; Towns, inns, guild halls and palaces share one pending transaction. A
    ; move between them keeps the original deadline and entry notification;
    ; the destination becomes authoritative for the eventual exit event.
    If NextInnPalaceDrink > 0.0
        PendingInnPalaceVenue = venue
        MMEInnPalaceMilkEvent.Report("pending timer retained across supported locations | venue=" + venue.GetFormID() + " | kind=" + venueKind)
        ScheduleNextUpdate()
        Return
    EndIf
    Float due = MMEInnPalaceMilkEvent.Arm(venue, venueKind)
    If due <= 0.0
        Return
    EndIf
    Debug.Notification(MMEFlavorText.Text("venue_thirst", "Someone nearby looks thirsty for a refreshing drink of milk!", None))
    PendingInnPalaceVenue = venue
    PendingInnPalaceVenueKind = venueKind
    NextInnPalaceDrink = due
    ScheduleNextUpdate()
EndEvent

Event OnInnPalaceExited(String eventName, String unusedText, Float venueKindValue, Form sender)
    Location venue = sender as Location
    If PendingInnPalaceVenue == venue
        CancelInnPalaceDrink("player left venue")
        ScheduleNextUpdate()
    EndIf
EndEvent

Function CancelInnPalaceDrink(String reason = "canceled")
    If NextInnPalaceDrink > 0.0
        MMEInnPalaceMilkEvent.Report(reason)
    EndIf
    NextInnPalaceDrink = 0.0
    PendingInnPalaceVenue = None
    PendingInnPalaceVenueKind = 0
EndFunction

; Refresh MME's cached dialogue condition through the selected SexLab backend.
; Standard SexLab uses the original registrars; the optional P+ facade checks
; the two converted SLSB scenes without leaking P+-only types into this script.
Bool Function RefreshMMESexLabAnimationGate(String reason = "event")
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None || milkController.MilkQC == None || milkController.SexLab == None
        RefreshNewMilkMaidDialogueAvailability(False)
        MMELog.Diagnostic("[MME Extensions SexLab BF] gate refresh skipped: MME/SexLab interface unavailable | " + reason)
        Return False
    EndIf
    Bool liveGate = MMESexLabBreastfeedingBackend.IsAvailable(milkController)
    Bool oldGate = milkController.MilkQC.MME_BreasfeedingAnimationsCheck
    milkController.MilkQC.MME_BreasfeedingAnimationsCheck = liveGate
    RefreshNewMilkMaidDialogueAvailability(liveGate)
    MMELog.Diagnostic("[MME Extensions SexLab BF] refreshed MME gate " + DiagnosticBool(oldGate) + " -> " + DiagnosticBool(liveGate) + " | backend=" + MMESexLabBreastfeedingBackend.GetBackendName() + " | " + reason)
    Return liveGate
EndFunction

; SexLab can still be registering animations when this quest initializes.
; When it is the selected fallback, retry four times over one minute before
; treating missing MME breastfeeding registrars as an infrastructure failure.
Function BeginSexLabFallbackGrace(String reason = "event")
    If !IsExtensionsEnabled() || MMEOStimBreastfeeding.IsBreastfeedingEnabled()
        NextSexLabFallbackCheck = 0.0
        SexLabFallbackCheckAttempts = 0
        Return
    EndIf
    If RefreshMMESexLabAnimationGate(reason)
        NextSexLabFallbackCheck = 0.0
        SexLabFallbackCheckAttempts = 0
        Return
    EndIf
    SexLabFallbackCheckAttempts = 0
    NextSexLabFallbackCheck = Utility.GetCurrentRealTime() + 15.0
    ScheduleNextUpdate()
EndFunction

Function CheckSexLabFallbackAfterGrace()
    If MMEOStimBreastfeeding.IsBreastfeedingEnabled()
        NextSexLabFallbackCheck = 0.0
        SexLabFallbackCheckAttempts = 0
        Return
    EndIf
    SexLabFallbackCheckAttempts += 1
    If RefreshMMESexLabAnimationGate("fallback grace attempt " + SexLabFallbackCheckAttempts)
        NextSexLabFallbackCheck = 0.0
        SexLabFallbackCheckAttempts = 0
        Return
    EndIf
    If SexLabFallbackCheckAttempts < 4
        NextSexLabFallbackCheck = Utility.GetCurrentRealTime() + 15.0
        Return
    EndIf

    NextSexLabFallbackCheck = 0.0
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None || milkController.SexLab == None
        MMELog.Alarm("[MME Extensions SexLab BF] ROUTE CLOG | OStim is off but the MME/SexLab animation interface remained unavailable after 60 seconds")
        Return
    EndIf
    MMELog.Alarm("[MME Extensions SexLab BF] ROUTE CLOG | OStim is off but required breastfeeding scenes remained unavailable after 60 seconds | backend=" + MMESexLabBreastfeedingBackend.GetBackendName())
EndFunction

; Skyrim.Net resolves quest action scripts from the existing quest instance.
; Keep this entry point on the controller so upgrades work in established saves.
Function GivePlayerMilkToSpeaker(Actor target)
    MMELog.Diagnostic("[MMEAlert SkyrimNet Give Milk] dedicated action selected | player giver=" + Game.GetPlayer() + " | speaker/drinker=" + target)
    MMESkyrimNetVoiceControls.GivePlayerMilkToSpeaker(target)
EndFunction

; General action contract: the conversational speaker gives the selected actor
; a drink. Either role may be the player; the backend normalizes all four
; player/NPC combinations and rejects self-targeting.
Function GiveMilkToActor(Actor giver, Actor drinker)
    MMELog.Diagnostic("[MMEAlert SkyrimNet Give Milk] actor action selected | giver=" + giver + " | drinker=" + drinker)
    MMESkyrimNetVoiceControls.GiveMilkToActor(giver, drinker)
EndFunction

; Explicit give-and-drink contracts keep Skyrim.Net from inferring or reversing
; player/speaker roles. All routes normalize here, then enter one transaction.
Function PlayerGivesMilkToSpeakerToDrink(Actor drinker)
    MMELog.Diagnostic("[MMEAlert SkyrimNet Give Milk] route selected | PlayerGivesMilkToSpeakerToDrink | giver=" + Game.GetPlayer() + " | drinker=" + drinker)
    MMESkyrimNetVoiceControls.PlayerGivesMilkToSpeakerToDrink(drinker)
EndFunction

Function SpeakerGivesMilkToPlayerToDrink(Actor giver)
    MMELog.Diagnostic("[MMEAlert SkyrimNet Give Milk] route selected | SpeakerGivesMilkToPlayerToDrink | giver=" + giver + " | drinker=" + Game.GetPlayer())
    MMESkyrimNetVoiceControls.SpeakerGivesMilkToPlayerToDrink(giver)
EndFunction

Function SpeakerGivesMilkToActorToDrink(Actor giver, Actor drinker)
    MMELog.Diagnostic("[MMEAlert SkyrimNet Give Milk] route selected | SpeakerGivesMilkToActorToDrink | giver=" + giver + " | drinker=" + drinker)
    MMESkyrimNetVoiceControls.SpeakerGivesMilkToActorToDrink(giver, drinker)
EndFunction

; Persistent quest entry point used by the static Skyrim.Net action YAML.
Function MakeTargetNewMilkMaid(Actor target)
    MMELog.Diagnostic("[MME Extensions Create Milk Maid] action selected | target=" + target)
    MMENewMilkMaid.MakeTargetNewMilkMaid(target)
EndFunction

Function StartBreastfeedingMilkShare(Actor milkSource, Actor target)
    MMELog.Diagnostic("[MMEAlert SkyrimNet BF] dedicated action selected | semantic intent=speaker offers breast to target | speaker/source=" + milkSource + " | target/drinker=" + target)
    MMESkyrimNetVoiceControls.StartBreastfeedingMilkShare(milkSource, target, "speaker/source=" + MMEOStimBreastfeeding.GetActorName(milkSource) + " | target/drinker=" + MMEOStimBreastfeeding.GetActorName(target))
EndFunction

; Reverse Skyrim.Net contract: the conversational speaker is the drinker and
; the selected target is the source. Normalize it before entering the one shared
; OStim/SexLab backend so animation and gameplay logic are never duplicated.
Function StartBreastfeedingDrinkFromTarget(Actor drinker, Actor milkSource)
    MMELog.Diagnostic("[MMEAlert SkyrimNet BF] dedicated action selected | semantic intent=speaker drinks from target | speaker/drinker=" + drinker + " | target/source=" + milkSource)
    MMESkyrimNetVoiceControls.StartBreastfeedingMilkShare(milkSource, drinker, "speaker/drinker=" + MMEOStimBreastfeeding.GetActorName(drinker) + " | target/source=" + MMEOStimBreastfeeding.GetActorName(milkSource))
EndFunction

; Stops scheduled work and event subscriptions without removing saved state.
Function DisableController()
    MMEExhaustion.Recover()
    MMEDungeonTrapEquipment.Recover()
    MMEItemAttachments.Observe(MMEExtensionsNative.GetNearbyActors(2000.0))
    MMEExtensionsNative.CancelDwemerRequests()
    ; Runtime compatibility tags stop with observation; saved lock data survives.
    MMEExtensionsNative.ResetLockProtection()
    MMEMaidBodyScaling.ReconcileAll("Extensions disabled")
    MMEFullnessState.Reset()
    StopMovementSlap("Extensions disabled")
    MMEMovementSoundPlayback.Reset("Extensions disabled")
    NextMovementSlapUpdate = 0.0
    UnregisterForModEvent("MMEExtensions_MovementSlapPause")
    ; Symmetric teardown for every registration and deadline owned by this quest.
    ; Saved gameplay data is preserved; only active observation/scheduling stops.
    OStimDialogueAvailable = False
    GlobalVariable newMilkMaidGate = GetNewMilkMaidDialogueAvailabilityGlobal()
    If newMilkMaidGate != None
        newMilkMaidGate.SetValue(0.0)
    EndIf
    UnregisterForUpdate()
    UnregisterForModEvent("MMEExtensions_Lifecycle")
    UnregisterForModEvent("MMEExtensions_MMEEffectApplied")
    UnregisterForModEvent("MMEExtensions_MMEEffectRemoved")
    UnregisterForMenu("Dialogue Menu")
    UnregisterForModEvent("MMEExtensions_ArmorEquipped")
    UnregisterForModEvent("MMEExtensions_ArmorUnequipped")
    UnregisterForModEvent("MMEExtensions_InnPalaceEntered")
    UnregisterForModEvent("MMEExtensions_InnPalaceExited")
    UnregisterForModEvent("MME_AddMilkMaid")
    UnregisterForModEvent("OMania_Inseminated")
    UnregisterForModEvent("MilkQuest.StartMilkingMachine")
    UnregisterForModEvent("MilkQuest.StopMilkingMachine")
    UnregisterForModEvent("MME_MilkingDone")
    UnregisterForModEvent("MME_MilkCycleComplete")
    UnregisterForModEvent("dhlp-Suspend")
    UnregisterForModEvent("dhlp-Resume")
    StorageUtil.UnsetIntValue(None, DhlpSuspendedKey)
    If MMEAlertsSkyrimNet.IsAvailable()
        SkyrimNetApi.UnregisterAction("StartSelfMilking")
        SkyrimNetApi.UnregisterAction("StartMilkMaidSelfMilking")
    EndIf
    NextCapacityUpdate = 0.0
    NextMilkLeakUpdate = 0.0
    NextArousalEffectUpdate = 0.0
    NextBodyEffectsUpdate = 0.0
    MMEBodyEffects.ClearOwnedEffects(Game.GetPlayer(), "controller disabled")
    NextSkyrimNetUpdate = 0.0
    NextDebugUpdate = 0.0
    NextThoughtDebugUpdate = 0.0
    NextArmorCheck = 0.0
    NextArmorReminder = 0.0
    NextBreastBouncePresentation = 0.0
    PendingBreastBounceActor = None
    ArmorReminderRetries = 0
    MMEArmorScript.CancelPlayerArmorCheck(Game.GetPlayer())
    ; Restore MME's own stripping while MME Extensions is disabled.
    MMEArmorScript.ApplyArmorStrippingMasterToggle()
    NextOStimBreastfeedingWatchdog = 0.0
    NextSexLabFallbackCheck = 0.0
    NextOManiaCompatibilityCheck = 0.0
    CancelInnPalaceDrink("controller disabled")
    SexLabFallbackCheckAttempts = 0
    StopGameTimeScheduling()
EndFunction

; OMania is an optional dependency. The installed FOMOD marker is the sole
; opt-in switch; the external API is never entered unless its plugin is loaded.
Function RefreshOManiaCompatibility()
    UnregisterForModEvent("OMania_Inseminated")
    If MMEOManiaCompatibility.IsEnabled()
        RegisterForModEvent("OMania_Inseminated", "OnOManiaInseminated")
        MMEOManiaCompatibility.ReportBreastScalingAPIStatusOnce()
    Else
        MMEOManiaCompatibility.ReportUnavailableOnce()
    EndIf
EndFunction

; Insemination can precede implantation, so this event only accelerates the
; next authoritative IsPregnant scan; it never assumes pregnancy succeeded.
Event OnOManiaInseminated(String eventName, String strArg, Float numArg, Form sender)
    If MMEOManiaCompatibility.IsEnabled()
        MMELog.MasterDiagnostic("[MME Extensions OMania] OMania_Inseminated received; pregnancy verification scheduled")
        NextOManiaCompatibilityCheck = Utility.GetCurrentRealTime() + 2.0
        ScheduleNextUpdate()
    EndIf
EndEvent

; Menu-open is safe but may arrive just before Skyrim publishes its dialogue
; target. Defer resolution through the controller's existing one-shot scheduler
; and retry briefly instead of reading MenuTopicManager's transient pointers.
Event OnMenuOpen(String menuName)
    If menuName == "Dialogue Menu" && IsExtensionsEnabled()
		RefreshNewMilkMaidDialogueAvailability(IsMMESexLabBreastfeedingAvailable())
        CheckOpeningDialogueHealth(Game.GetDialogueTarget() as Actor)
        If JsonUtil.GetIntValue(SettingsFile, "enableArmorCheckReminder", 1) == 1
            ArmorReminderRetries = 0
            NextArmorReminder = Utility.GetCurrentRealTime() + 0.25
            ScheduleNextUpdate()
        EndIf
    EndIf
EndEvent

; Both SkyUI MCMs live inside Journal Menu. Reconcile after it closes so level
; edits made in original MME are observed without modifying MME's scripts.
Event OnMenuClose(String menuName)
    If menuName == "Journal Menu" && IsExtensionsEnabled()
        MMEMaidWeightScaling.ReconcileAll("Journal Menu closed")
        MMEMaidBodyScaling.ReconcileAll("Journal Menu closed")
        MMEBodyEffects.Reconcile("Journal Menu closed")
        MMEMilkingEquipmentRefit.Reconcile("Journal Menu closed")
    EndIf
EndEvent

; Error-only smoke alarm for the original MME opening route. A healthy route,
; an unrelated ineligible speaker, and Skyrim.Net installations stay silent.
; This specifically catches the observed compatibility failure: Skyrim.Net is
; absent and MME's global dialogue gate is closed when dialogue is attempted.
Function CheckOpeningDialogueHealth(Actor speaker)
    If Game.GetModByName("SkyrimNet.esp") != 255
        OpeningDialogueAlarmActive = False
        Return
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    String failure = ""
    If milkController == None
        failure = "MME_MilkQUEST did not resolve"
    ElseIf !milkController.IsRunning()
        failure = "MME_MilkQUEST is not running"
    ElseIf milkController.MilkQC == None
        failure = "MilkQUEST_Conditions did not resolve"
    ElseIf !milkController.MilkQC.MME_DialogueMilking
        failure = "MME_DialogueMilking is false"
    EndIf
    Form openingInfo = None
    String conditionReport = ""
    If failure == ""
        Form openingTopic = MMEExtensionsNative.GetFormByEditorID("MME_Hello_Dialogue_Topic")
        If openingTopic == None
            failure = "MME_Hello_Dialogue_Topic did not resolve"
        Else
            Form[] openingInfos = MMEExtensionsNative.GetTopicInfos(openingTopic)
            If openingInfos.Length < 1
                failure = "MME_Hello_Dialogue_Topic has no loaded INFO"
            Else
                openingInfo = openingInfos[0]
            EndIf
        EndIf
    EndIf
    If failure == "" && speaker != None && !MMEExtensionsNative.EvaluateTopicInfo(openingInfo, speaker, Game.GetPlayer())
        failure = "Skyrim rejected the Hey there INFO conditions"
        Int[] conditionResults = MMEExtensionsNative.EvaluateTopicInfoConditions(openingInfo, speaker, Game.GetPlayer())
        String[] conditionDescriptions = MMEExtensionsNative.DescribeTopicInfoConditions(openingInfo)
        Int conditionIndex = 0
        While conditionIndex < conditionResults.Length
            String description = "unknown"
            If conditionIndex < conditionDescriptions.Length
                description = conditionDescriptions[conditionIndex]
            EndIf
            conditionReport += " | CTDA[" + conditionIndex + "]=" + conditionResults[conditionIndex] + " " + description
            conditionIndex += 1
        EndWhile
    EndIf
    If failure == ""
        OpeningDialogueAlarmActive = False
        Return
    EndIf
    If !OpeningDialogueAlarmActive
        OpeningDialogueAlarmActive = True
        String speakerName = "unresolved"
        If speaker != None
            speakerName = GetActorName(speaker)
        EndIf
        MMELog.Alarm("[MME Extensions Dialogue] ROUTE CLOG | Skyrim.Net=absent | " + failure + " | speaker=" + speakerName + conditionReport)
    EndIf
EndFunction

Function TryShowServiceArmorReminder()
    Actor reminderSpeaker = Game.GetDialogueTarget() as Actor
    If reminderSpeaker == None
        ArmorReminderRetries += 1
        If ArmorReminderRetries < 4
            NextArmorReminder = Utility.GetCurrentRealTime() + 0.25
        Else
            NextArmorReminder = 0.0
            ArmorReminderRetries = 0
        EndIf
        Return
    EndIf

    NextArmorReminder = 0.0
    ArmorReminderRetries = 0
    Float reminderNow = Utility.GetCurrentRealTime()
    Float reminderCooldown = JsonUtil.GetFloatValue(SettingsFile, "armorCheckReminderCooldown", 60.0)
    If reminderCooldown < 0.0
        reminderCooldown = 0.0
    ElseIf reminderCooldown > 300.0
        reminderCooldown = 300.0
    EndIf
    Float lastReminderShown = StorageUtil.GetFloatValue(None, ArmorCheckReminderShownAtKey, -1000.0)
    Float lastReminderAttempt = StorageUtil.GetFloatValue(None, ArmorCheckReminderAttemptAtKey, -1000.0)
    If lastReminderShown > reminderNow
        lastReminderShown = -1000.0
    EndIf
    If lastReminderAttempt > reminderNow
        lastReminderAttempt = -1000.0
    EndIf
    If reminderNow - lastReminderShown >= reminderCooldown && reminderNow - lastReminderAttempt >= 2.0
        StorageUtil.SetFloatValue(None, ArmorCheckReminderAttemptAtKey, reminderNow)
        If MMEServiceArmorReminder.TryShow(reminderSpeaker)
            StorageUtil.SetFloatValue(None, ArmorCheckReminderShownAtKey, reminderNow)
        EndIf
    EndIf
EndFunction

; Own the one game-time registration on this established quest script. Thoughts
; and armor injections keep independent deadlines, but whichever is due first
; owns the next single update. Existing saves already have this VM instance,
; unlike a newly attached timer quest script.
Function RefreshGameTimeScheduling()
    Float now = Utility.GetCurrentGameTime()
    ScheduleNextThought(now)
    ScheduleNextBoundThought(now)
    ScheduleNextInjection(now)
    ScheduleNextDwemerEffect(now)
    ScheduleNextBreastBounce(now)
    RestoreMilkCravingScheduling(now)
    RestoreAutoSelfMilkingScheduling(now)
    ArmNextGameTimeUpdate(now)
EndFunction

; MCM changes refresh only the affected feature's deadline, preserving the
; other feature's already-randomized interval.
Function RefreshThoughtScheduling()
    Float now = Utility.GetCurrentGameTime()
    ScheduleNextThought(now)
    ArmNextGameTimeUpdate(now)
EndFunction

Function RefreshBoundThoughtScheduling()
    Float now = Utility.GetCurrentGameTime()
    ScheduleNextBoundThought(now)
    ArmNextGameTimeUpdate(now)
EndFunction

Function RefreshInjectionScheduling(Bool reseed = True)
    MMETentacleTiers.Recover(reseed)
    Float now = Utility.GetCurrentGameTime()
    ScheduleNextInjection(now)
    ArmNextGameTimeUpdate(now)
EndFunction

Function RefreshDwemerEffectScheduling()
    Float now = Utility.GetCurrentGameTime()
    ScheduleNextDwemerEffect(now)
    ArmNextGameTimeUpdate(now)
EndFunction

Function RefreshBreastBounceScheduling()
    Float now = Utility.GetCurrentGameTime()
    PendingBreastBounceActor = None
    NextBreastBouncePresentation = 0.0
    ScheduleNextBreastBounce(now)
    ArmNextGameTimeUpdate(now)
    ScheduleNextUpdate()
EndFunction

; MCM changes reset only an idle craving cycle. An actor who is already
; craving retains her give-in deadline unless the feature was disabled.
Function RefreshMilkCravingScheduling()
    Float now = Utility.GetCurrentGameTime()
    If !MMEMilkCravings.IsEnabled()
        CancelMilkCraving("feature disabled")
    ElseIf ActiveMilkCravingActor != None && NextMilkCravingGiveInGameTime > 0.0
        MMEMilkCravings.Report("active give-in deadline retained after settings refresh | actor=" + MMEMilkCravings.GetActorName(ActiveMilkCravingActor))
    Else
        If ActiveMilkCravingActor != None || NextMilkCravingGiveInGameTime > 0.0
            MMELog.Alarm("[MME Extensions Milk Craving] FAILURE: inconsistent active state found during settings refresh; resetting cycle")
            CancelMilkCraving("inconsistent state repaired")
        EndIf
        ScheduleNextMilkCraving(now)
    EndIf
    ArmNextGameTimeUpdate(now)
EndFunction

; MCM changes preserve already-randomized actor deadlines. Disabling the
; feature clears every pending request so no delayed scene can fire afterward.
Function RefreshAutoSelfMilkingScheduling()
    Float now = Utility.GetCurrentGameTime()
    If !MMESelfMilking.IsAutoEnabled()
        ClearAutoSelfMilkingQueue("feature disabled")
    Else
        RestoreAutoSelfMilkingScheduling(now)
    EndIf
    ArmNextGameTimeUpdate(now)
EndFunction

Function ScheduleNextThought(Float now)
    If !MMEThoughts.IsNormalThoughtsEnabled()
        NextThoughtGameTime = 0.0
        MMEThoughts.TraceDebug("normal schedule disabled")
        Return
    EndIf
    Float baseInterval = JsonUtil.GetFloatValue(SettingsFile, "milkMaidThoughtsInterval", 12.0)
    Float randomness = JsonUtil.GetFloatValue(SettingsFile, "milkMaidThoughtsRandomness", 4.0)
    Float nextInterval = MMEThoughts.CalculateNextInterval(baseInterval, randomness)
    NextThoughtGameTime = now + (nextInterval / 24.0)
    MMEThoughts.TraceDebug("normal schedule armed | next=" + nextInterval + " game hours")
EndFunction

Function ScheduleNextBoundThought(Float now)
    If !MMEThoughts.IsBoundThoughtsEnabled()
        NextBoundThoughtGameTime = 0.0
        MMEThoughts.TraceBound("schedule disabled or DD unavailable")
        Return
    EndIf
    Float baseInterval = JsonUtil.GetFloatValue(SettingsFile, "boundMilkMaidThoughtsInterval", 24.0)
    Float randomness = JsonUtil.GetFloatValue(SettingsFile, "boundMilkMaidThoughtsRandomness", 12.0)
    Float nextInterval = MMEThoughts.CalculateNextBoundInterval(baseInterval, randomness)
    NextBoundThoughtGameTime = now + (nextInterval / 24.0)
    MMEThoughts.TraceBound("schedule armed | next=" + nextInterval + " game hours")
EndFunction

Function ScheduleNextInjection(Float now)
    NextInjectionGameTime = 0.0
    If MMETentacleEffects.IsEnabled()
        NextInjectionGameTime = MMETentacleTiers.NextDue(now)
        NextTentacleDiscovery = Utility.GetCurrentRealTime() + 15.0
    Else
        NextTentacleDiscovery = 0.0
        MMETentacleTiers.Complete(True)
    EndIf
    ScheduleNextUpdate()
EndFunction

Function ScheduleNextDwemerEffect(Float now)
    If !MMEDwemerEffects.IsEnabled()
        NextDwemerEffectGameTime = 0.0
        MMEDwemerEffects.TraceDiagnostic(False, "schedule disabled")
        Return
    EndIf
    Float baseInterval = JsonUtil.GetFloatValue(SettingsFile, "dwemerEffectInterval", 12.0)
    Float variation = JsonUtil.GetFloatValue(SettingsFile, "dwemerEffectVariation", 4.0)
    Float nextInterval = MMEDwemerEffects.CalculateNextInterval(baseInterval, variation)
    NextDwemerEffectGameTime = now + (nextInterval / 24.0)
    MMEDwemerEffects.TraceDiagnostic(False, "schedule armed | next=" + nextInterval + " game hours")
EndFunction

Function ScheduleNextBreastBounce(Float now)
    If !MMEBreastBounceEffects.IsEnabled()
        NextBreastBounceGameTime = 0.0
        PendingBreastBounceActor = None
        NextBreastBouncePresentation = 0.0
        MMEBreastBounceEffects.Report("schedule disabled")
        Return
    EndIf
    Float nextInterval = MMEBreastBounceEffects.CalculateNextInterval()
    NextBreastBounceGameTime = now + (nextInterval / 24.0)
    MMEBreastBounceEffects.Report("schedule armed | next=" + nextInterval + " game hours")
EndFunction

Function RestoreMilkCravingScheduling(Float now)
    If !MMEMilkCravings.IsEnabled()
        CancelMilkCraving("schedule disabled")
        Return
    EndIf
    If ActiveMilkCravingActor != None
        If NextMilkCravingGiveInGameTime > 0.0
            NextMilkCravingGameTime = 0.0
            MMEMilkCravings.Report("active give-in deadline restored | actor=" + MMEMilkCravings.GetActorName(ActiveMilkCravingActor))
            Return
        EndIf
        MMELog.Alarm("[MME Extensions Milk Craving] FAILURE: active actor restored without a give-in deadline; resetting cycle")
        CancelMilkCraving("missing give-in deadline repaired")
    ElseIf NextMilkCravingGiveInGameTime > 0.0
        MMELog.Alarm("[MME Extensions Milk Craving] FAILURE: give-in deadline restored without an active actor; resetting cycle")
        NextMilkCravingGiveInGameTime = 0.0
    EndIf
    ScheduleNextMilkCraving(now)
EndFunction

Function ScheduleNextMilkCraving(Float now)
    If !MMEMilkCravings.IsEnabled()
        NextMilkCravingGameTime = 0.0
        Return
    EndIf
    If ActiveMilkCravingActor != None
        NextMilkCravingGameTime = 0.0
        Return
    EndIf
    Float nextInterval = MMEMilkCravings.CalculateNextInterval()
    NextMilkCravingGameTime = now + (nextInterval / 24.0)
    MMEMilkCravings.Report("cycle armed | interval=" + nextInterval + " game hours | due=" + NextMilkCravingGameTime)
EndFunction

Function CancelMilkCraving(String reason = "canceled")
    If ActiveMilkCravingActor != None
        MMEMilkCravings.ClearCraving(ActiveMilkCravingActor)
    EndIf
    ActiveMilkCravingActor = None
    NextMilkCravingGameTime = 0.0
    NextMilkCravingGiveInGameTime = 0.0
    MMEMilkCravings.Report("state cleared | reason=" + reason)
EndFunction

Function ResolveActiveMilkCraving(Float now)
    Actor cravingActor = ActiveMilkCravingActor
    NextMilkCravingGiveInGameTime = 0.0
    If cravingActor == None
        MMELog.Alarm("[MME Extensions Milk Craving] FAILURE: give-in deadline fired without an active actor")
    Else
        MMEMilkCravings.Report("give-in due | actor=" + MMEMilkCravings.GetActorName(cravingActor))
        MMEMilkCravings.ResolveCraving(cravingActor)
    EndIf
    ActiveMilkCravingActor = None
    ScheduleNextMilkCraving(Utility.GetCurrentGameTime())
EndFunction

Function ReportAutoSelfMilking(String detail)
    MMELog.MasterDiagnostic("[MME Extensions Auto Self-Milking] " + detail)
EndFunction

Bool Function IsAutoSelfMilkingDependencyFailure(String reason)
    Return reason == "MME controller unavailable" || reason == "MME MilkSelf spell unavailable"
EndFunction

; Called only on the established full-capacity crossing, never on every scan.
; StorageUtil keeps the actor queue and deadlines stable across save/load.
Function QueueAutoSelfMilking(Actor candidate)
    If !MMESelfMilking.IsAutoEnabled()
        Return
    EndIf
    String actorName = MMESelfMilking.GetActorName(candidate)
    ReportAutoSelfMilking("milk-full crossing | actor=" + actorName)
    String invalidReason = MMESelfMilking.GetInvalidReason(candidate, True, True, True)
    If invalidReason != ""
        If IsAutoSelfMilkingDependencyFailure(invalidReason)
            MMELog.Alarm("[MME Extensions Auto Self-Milking] FAILURE: " + invalidReason + " | actor=" + actorName)
        Else
            ReportAutoSelfMilking("request canceled | actor=" + actorName + " | reason=" + invalidReason)
        EndIf
        Return
    EndIf
    Float existingDue = StorageUtil.GetFloatValue(candidate, AutoSelfMilkingDueKey, 0.0)
    If existingDue > 0.0
        ReportAutoSelfMilking("duplicate request ignored | actor=" + actorName + " | due=" + existingDue)
        Return
    EndIf
    Float now = Utility.GetCurrentGameTime()
    Float delayHours = MMESelfMilking.GetAutoDelayHours()
    Float scheduledDelay = delayHours
    If scheduledDelay < 0.01
        scheduledDelay = 0.01
    EndIf
    Float due = now + (scheduledDelay / 24.0)
    StorageUtil.SetFloatValue(candidate, AutoSelfMilkingDueKey, due)
    StorageUtil.FormListAdd(None, AutoSelfMilkingPendingKey, candidate, False)
    If NextAutoSelfMilkingGameTime <= 0.0 || due < NextAutoSelfMilkingGameTime
        NextAutoSelfMilkingGameTime = due
    EndIf
    ReportAutoSelfMilking("request armed | actor=" + actorName + " | delay=" + delayHours + " game hours | due=" + due)
    ArmNextGameTimeUpdate(now)
EndFunction

Function RemoveAutoSelfMilkingRequest(Actor candidate)
    If candidate == None
        Return
    EndIf
    StorageUtil.FormListRemove(None, AutoSelfMilkingPendingKey, candidate, True)
    StorageUtil.UnsetFloatValue(candidate, AutoSelfMilkingDueKey)
EndFunction

Function ClearAutoSelfMilkingQueue(String reason = "cleared")
    MMEAutoRelief.Reset(reason)
    Int count = StorageUtil.FormListCount(None, AutoSelfMilkingPendingKey)
    Int i = count - 1
    While i >= 0
        Actor candidate = StorageUtil.FormListGet(None, AutoSelfMilkingPendingKey, i) as Actor
        If candidate != None
            StorageUtil.UnsetFloatValue(candidate, AutoSelfMilkingDueKey)
            StorageUtil.UnsetIntValue(candidate, AutoSelfMilkingDispatchKey)
        EndIf
        i -= 1
    EndWhile
    StorageUtil.FormListClear(None, AutoSelfMilkingPendingKey)
    NextAutoSelfMilkingGameTime = 0.0
    If count > 0
        ReportAutoSelfMilking("pending queue cleared | count=" + count + " | reason=" + reason)
    EndIf
EndFunction

; Rebuild the earliest deadline and prune only corrupt entries. Actor gameplay
; eligibility is deliberately rechecked when the request becomes due.
Function RestoreAutoSelfMilkingScheduling(Float now)
    If !MMESelfMilking.IsAutoEnabled()
        ClearAutoSelfMilkingQueue("schedule disabled")
        Return
    EndIf
    NextAutoSelfMilkingGameTime = 0.0
    Int restored = 0
    Int i = StorageUtil.FormListCount(None, AutoSelfMilkingPendingKey) - 1
    While i >= 0
        Actor candidate = StorageUtil.FormListGet(None, AutoSelfMilkingPendingKey, i) as Actor
        Float due = 0.0
        If candidate != None
            due = StorageUtil.GetFloatValue(candidate, AutoSelfMilkingDueKey, 0.0)
        EndIf
        If candidate == None || due <= 0.0
            StorageUtil.FormListRemoveAt(None, AutoSelfMilkingPendingKey, i)
        Else
            If NextAutoSelfMilkingGameTime <= 0.0 || due < NextAutoSelfMilkingGameTime
                NextAutoSelfMilkingGameTime = due
            EndIf
            restored += 1
        EndIf
        i -= 1
    EndWhile
    If restored > 0
        ReportAutoSelfMilking("pending queue restored | count=" + restored + " | next due=" + NextAutoSelfMilkingGameTime)
    EndIf
EndFunction

Function ResolveDueAutoSelfMilking(Float now)
    If !MMESelfMilking.IsAutoEnabled()
        ClearAutoSelfMilkingQueue("feature disabled before deadline")
        Return
    EndIf
    Int i = StorageUtil.FormListCount(None, AutoSelfMilkingPendingKey) - 1
    While i >= 0
        Actor candidate = StorageUtil.FormListGet(None, AutoSelfMilkingPendingKey, i) as Actor
        Float due = 0.0
        If candidate != None
            due = StorageUtil.GetFloatValue(candidate, AutoSelfMilkingDueKey, 0.0)
        EndIf
        If candidate == None || due <= 0.0
            StorageUtil.FormListRemoveAt(None, AutoSelfMilkingPendingKey, i)
        ElseIf now >= due
            String actorName = MMESelfMilking.GetActorName(candidate)
            RemoveAutoSelfMilkingRequest(candidate)
            String invalidReason = MMESelfMilking.GetInvalidReason(candidate, True, True, True)
            If invalidReason != ""
                If IsAutoSelfMilkingDependencyFailure(invalidReason)
                    MMELog.Alarm("[MME Extensions Auto Self-Milking] FAILURE: " + invalidReason + " | actor=" + actorName)
                Else
                    ReportAutoSelfMilking("request canceled | actor=" + actorName + " | reason=" + invalidReason)
                EndIf
            ElseIf candidate != Game.GetPlayer()
                MMEAutoRelief.Begin(candidate)
            Else
                ReportAutoSelfMilking("delay expired | actor=" + actorName + " | validation=passed")
                StorageUtil.SetIntValue(candidate, AutoSelfMilkingDispatchKey, 1)
                Bool dispatched = MMESelfMilking.StartCompatible(candidate, True, True, True)
                If dispatched
                    ReportAutoSelfMilking("compatible self-milking route dispatched | actor=" + actorName)
                Else
                    StorageUtil.UnsetIntValue(candidate, AutoSelfMilkingDispatchKey)
                    MMELog.Alarm("[MME Extensions Auto Self-Milking] FAILURE: validated request was rejected during MilkSelf dispatch | actor=" + actorName)
                EndIf
            EndIf
        EndIf
        i -= 1
    EndWhile
    RestoreAutoSelfMilkingScheduling(now)
    ScheduleNextUpdate()
EndFunction

Event OnAutoPatronOutcome(Form source, Int episode, Int epoch, Int token, String outcome, Bool feedingObserved, String reason)
    Actor target = source as Actor
    MMEAutoRelief.Outcome(target, episode, epoch, token, outcome, feedingObserved, reason)
    ScheduleNextUpdate()
EndEvent
Event OnAutomaticBreastfeedingStarted(Form source, Form drinker, String backend, Int requestID)
    Actor target = source as Actor
    If target != None && requestID > 0
        ; Published only after a confirmed backend start, never request acceptance.
        ConfirmOrCancelAutoSelfMilking(target)
    EndIf
EndEvent

Function ConfirmOrCancelAutoSelfMilking(Actor candidate)
    If candidate == None
        Return
    EndIf
    Bool queueChanged = False
    If StorageUtil.GetFloatValue(candidate, AutoSelfMilkingDueKey, 0.0) > 0.0
        RemoveAutoSelfMilkingRequest(candidate)
        ReportAutoSelfMilking("pending request cleared | actor=" + MMESelfMilking.GetActorName(candidate) + " | reason=milking started through another route")
        queueChanged = True
    EndIf
    If StorageUtil.GetIntValue(candidate, AutoSelfMilkingDispatchKey, 0) == 1
        StorageUtil.UnsetIntValue(candidate, AutoSelfMilkingDispatchKey)
        ReportAutoSelfMilking("MME milking start confirmed | actor=" + MMESelfMilking.GetActorName(candidate))
    EndIf
    If queueChanged
        Float now = Utility.GetCurrentGameTime()
        RestoreAutoSelfMilkingScheduling(now)
        ArmNextGameTimeUpdate(now)
    EndIf
EndFunction

Event OnSorenessFeedback(String eventName, String unused, Float amount, Form sender)
    If sorenessDrawing || !MMENippleSoreness.Enabled()
        Return
    EndIf
    sorenessDrawing = True
    Utility.Wait(JsonUtil.GetIntValue("/MMEAlerts/Settings", "sorenessDelay", 5))
    MMENippleSoreness.Draw()
    sorenessDrawing = False
EndEvent

Function ArmNextGameTimeUpdate(Float now)
    UnregisterForUpdateGameTime()
    Float nextDeadline = 0.0
    If NextThoughtGameTime > 0.0
        nextDeadline = NextThoughtGameTime
    EndIf
    If NextBoundThoughtGameTime > 0.0 && (nextDeadline <= 0.0 || NextBoundThoughtGameTime < nextDeadline)
        nextDeadline = NextBoundThoughtGameTime
    EndIf
    If NextInjectionGameTime > 0.0 && (nextDeadline <= 0.0 || NextInjectionGameTime < nextDeadline)
        nextDeadline = NextInjectionGameTime
    EndIf
    If NextDwemerEffectGameTime > 0.0 && (nextDeadline <= 0.0 || NextDwemerEffectGameTime < nextDeadline)
        nextDeadline = NextDwemerEffectGameTime
    EndIf
    If NextBreastBounceGameTime > 0.0 && (nextDeadline <= 0.0 || NextBreastBounceGameTime < nextDeadline)
        nextDeadline = NextBreastBounceGameTime
    EndIf
    If NextMilkCravingGameTime > 0.0 && (nextDeadline <= 0.0 || NextMilkCravingGameTime < nextDeadline)
        nextDeadline = NextMilkCravingGameTime
    EndIf
    If NextMilkCravingGiveInGameTime > 0.0 && (nextDeadline <= 0.0 || NextMilkCravingGiveInGameTime < nextDeadline)
        nextDeadline = NextMilkCravingGiveInGameTime
    EndIf
    If NextAutoSelfMilkingGameTime > 0.0 && (nextDeadline <= 0.0 || NextAutoSelfMilkingGameTime < nextDeadline)
        nextDeadline = NextAutoSelfMilkingGameTime
    EndIf
    If MMENippleSoreness.Enabled() || StorageUtil.FormListCount(None, "MME.Soreness.Tracked") > 0
        If NextSorenessHour <= 0
            NextSorenessHour = now + 1.0 / 24.0
        EndIf
        If nextDeadline <= 0 || NextSorenessHour < nextDeadline
            nextDeadline = NextSorenessHour
        EndIf
    EndIf
    Float nextTimedArmorDeadline = MMETimedArmorLock.GetNextDeadline()
    If nextTimedArmorDeadline > 0.0 && (nextDeadline <= 0.0 || nextTimedArmorDeadline < nextDeadline)
        nextDeadline = nextTimedArmorDeadline
    EndIf
    If nextDeadline <= 0.0
        Return
    EndIf
    Float delayHours = (nextDeadline - now) * 24.0
    If delayHours < 0.01
        delayHours = 0.01
    EndIf
    RegisterForSingleUpdateGameTime(delayHours)
EndFunction

Function RefreshTimedArmorScheduling()
    Float now = Utility.GetCurrentGameTime()
    ArmNextGameTimeUpdate(now)
EndFunction

Function StopGameTimeScheduling()
    UnregisterForUpdateGameTime()
    NextThoughtGameTime = 0.0
    NextBoundThoughtGameTime = 0.0
    NextInjectionGameTime = 0.0
    NextTentacleDiscovery = 0.0
    MMETentacleTiers.Complete(True)
    NextDwemerEffectGameTime = 0.0
    NextBreastBounceGameTime = 0.0
    PendingBreastBounceActor = None
    NextBreastBouncePresentation = 0.0
    CancelMilkCraving("game-time scheduling stopped")
    ClearAutoSelfMilkingQueue("game-time scheduling stopped")
EndFunction

Event OnUpdateGameTime()
    Float now = Utility.GetCurrentGameTime()
    If NextSorenessHour > 0 && now >= NextSorenessHour
        NextSorenessHour = now + 1.0 / 24.0
        MMENippleSoreness.Hour()
        SendModEvent("MMEExtensions_SorenessFeedback")
    EndIf
    Bool thoughtDue = NextThoughtGameTime > 0.0 && now >= NextThoughtGameTime
    Bool boundThoughtDue = NextBoundThoughtGameTime > 0.0 && now >= NextBoundThoughtGameTime
    Bool injectionDue = NextInjectionGameTime > 0.0 && now >= NextInjectionGameTime
    Bool dwemerEffectDue = NextDwemerEffectGameTime > 0.0 && now >= NextDwemerEffectGameTime
    Bool breastBounceDue = NextBreastBounceGameTime > 0.0 && now >= NextBreastBounceGameTime
    Bool milkCravingDue = NextMilkCravingGameTime > 0.0 && now >= NextMilkCravingGameTime
    Bool milkCravingGiveInDue = NextMilkCravingGiveInGameTime > 0.0 && now >= NextMilkCravingGiveInGameTime
    Bool autoSelfMilkingDue = NextAutoSelfMilkingGameTime > 0.0 && now >= NextAutoSelfMilkingGameTime
    Float timedArmorDeadline = MMETimedArmorLock.GetNextDeadline()
    Bool timedArmorDue = timedArmorDeadline > 0.0 && now >= timedArmorDeadline
    If !thoughtDue && !boundThoughtDue && !injectionDue && !dwemerEffectDue && !breastBounceDue && !milkCravingDue && !milkCravingGiveInDue && !autoSelfMilkingDue && !timedArmorDue
        ArmNextGameTimeUpdate(now)
        Return
    EndIf
    If timedArmorDue
        MMETimedArmorLock.ResolveDue(now)
    EndIf
    If autoSelfMilkingDue
        ResolveDueAutoSelfMilking(now)
    EndIf
    ; Resolve the already-selected actor without paying for another nearby
    ; scan. A healthy state cannot have both craving deadlines armed.
    If milkCravingGiveInDue
        ResolveActiveMilkCraving(now)
        milkCravingDue = False
    EndIf
    Actor[] nearbyActors
    If thoughtDue || boundThoughtDue || injectionDue || dwemerEffectDue || breastBounceDue || milkCravingDue
        ; Never cast None to an array: the VM rejects that cast, and the compiler
        ; can reuse its temporary for the native result, causing a type mismatch.
        nearbyActors = MMEExtensionsNative.GetNearbyActors(NearbyRange)
    EndIf
    If thoughtDue
        MMEThoughts.GenerateAndShowThought(nearbyActors, True)
        ScheduleNextThought(now)
    EndIf
    If boundThoughtDue
        MMEThoughts.TraceBound("timer due")
        MMEThoughts.GenerateAndShowBoundThought(nearbyActors)
        ScheduleNextBoundThought(now)
    EndIf
    If injectionDue
        MMETentacleTiers.Observe(nearbyActors)
        MMETentacleEffects.RunInjectionCheck(nearbyActors, False, True, True)
        ScheduleNextInjection(now)
    EndIf
    If dwemerEffectDue
        MMEDwemerEffects.RunEffectCheck(nearbyActors, False)
        ScheduleNextDwemerEffect(now)
    EndIf
    If breastBounceDue
        NextBreastBounceGameTime = 0.0
        PendingBreastBounceActor = MMEBreastBounceEffects.SelectCandidate(nearbyActors)
        If PendingBreastBounceActor != None
            Float bounceDelay = MMEBreastBounceEffects.CalculatePresentationDelay()
            If bounceDelay <= 0.0
                MMEBreastBounceEffects.Present(PendingBreastBounceActor)
                PendingBreastBounceActor = None
            Else
                NextBreastBouncePresentation = Utility.GetCurrentRealTime() + bounceDelay
                MMEBreastBounceEffects.Report("presentation armed | actor=" + MMEBreastBounceEffects.GetActorName(PendingBreastBounceActor) + " | delay=" + bounceDelay + " seconds")
                ScheduleNextUpdate()
            EndIf
        EndIf
        ScheduleNextBreastBounce(now)
    EndIf
    If milkCravingDue
        NextMilkCravingGameTime = 0.0
        Actor selectedCravingActor = MMEMilkCravings.BeginCraving(nearbyActors)
        If selectedCravingActor == None
            ScheduleNextMilkCraving(now)
        Else
            ActiveMilkCravingActor = selectedCravingActor
            Float giveInDelay = MMEMilkCravings.CalculateGiveInDelay()
            If giveInDelay <= 0.0
                MMEMilkCravings.Report("give-in delay=0 game hours | resolving immediately | actor=" + MMEMilkCravings.GetActorName(selectedCravingActor))
                ResolveActiveMilkCraving(now)
            Else
                NextMilkCravingGiveInGameTime = now + (giveInDelay / 24.0)
                MMEMilkCravings.Report("give-in armed | actor=" + MMEMilkCravings.GetActorName(selectedCravingActor) + " | delay=" + giveInDelay + " game hours | due=" + NextMilkCravingGiveInGameTime)
            EndIf
        EndIf
    EndIf
    ArmNextGameTimeUpdate(now)
EndEvent

; Manual MCM action: bypasses only the timer wait and otherwise executes the
; same production validation, chance, effects, and notification path.
Function RunArmorInjectionCheckNow()
    Actor[] nearbyActors = MMEExtensionsNative.GetNearbyActors(NearbyRange)
    MMETentacleEffects.RunInjectionCheck(nearbyActors, True)
EndFunction

Function RunDwemerEffectCheckNow()
    Actor[] nearbyActors = MMEExtensionsNative.GetNearbyActors(NearbyRange)
    MMEDwemerEffects.RunEffectCheck(nearbyActors, True)
EndFunction

; Exposes one dependency-free quest condition for the optional dialogue INFOs.
Function RefreshOStimDialogueAvailability()
    ; The ESP dialogue CTDA reads a GlobalVariable, not Papyrus directly. Keep
    ; the Conditional property and Global synchronized from the same predicate.
    OStimDialogueAvailable = MMEOStimBreastfeeding.IsDialogueEnabled()
    GlobalVariable dialogueGate = GetOStimDialogueAvailabilityGlobal()
    If dialogueGate != None
        If OStimDialogueAvailable
            dialogueGate.SetValue(1.0)
            If dialogueGate.GetValue() < 1.0
                MMELog.Alarm("[MME Extensions Dialogue] ROUTE CLOG | OStim is enabled but its dialogue gate did not open")
            EndIf
        Else
            dialogueGate.SetValue(0.0)
        EndIf
    Else
        MMELog.Alarm("[MME Extensions Dialogue] OStim availability GlobalVariable is missing")
    EndIf
    RefreshNewMilkMaidDialogueAvailability(IsMMESexLabBreastfeedingAvailable())
EndFunction

GlobalVariable Function GetOStimDialogueAvailabilityGlobal() Global
    ; This gate controls only the extension choices that require OStim.
    ; Resolve it through SKSE's stable file/local-ID API so dialogue remains
    ; available even if the optional native bridge fails to load for a session.
    Return Game.GetFormFromFile(0x00085A, "MMEAlert.esp") as GlobalVariable
EndFunction

Bool Function IsMMESexLabBreastfeedingAvailable()
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Return MMEDebug.IsOriginalMMESexLabBreastfeedingAvailable(milkController)
EndFunction

Bool OStimConversionGateAlarm = False

; Refresh both backend-specific conversion gates at existing dialogue/lifecycle
; boundaries. The general OStim gate still permits the reverse drinking route.
Function RefreshNewMilkMaidDialogueAvailability(Bool sexLabAvailable)
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Actor playerActor = Game.GetPlayer()
    Bool playerEligible = MMEOStimBreastfeeding.ValidateMilkSource(playerActor, milkController, False) && MME_Storage.getMilkCurrent(playerActor) >= 1.0
    RefreshOStimConversionGate(playerEligible, "conversion availability")
    Bool available = IsExtensionsEnabled() && !MMEOStimBreastfeeding.IsBreastfeedingEnabled() && sexLabAvailable && playerEligible
    GlobalVariable dialogueGate = GetNewMilkMaidDialogueAvailabilityGlobal()
    If dialogueGate != None
        If available
            dialogueGate.SetValue(1.0)
            If dialogueGate.GetValue() < 1.0
                MMELog.Alarm("[MME Extensions Dialogue] ROUTE CLOG | SexLab New Milk Maid route is available but its dialogue gate did not open")
            EndIf
        Else
            dialogueGate.SetValue(0.0)
        EndIf
    Else
        MMELog.Alarm("[MME Extensions Dialogue] SexLab New Milk Maid availability GlobalVariable is missing")
    EndIf
EndFunction

Function RefreshOStimConversionGate(Bool playerEligible, String reason)
    GlobalVariable gate = Game.GetFormFromFile(0x0008D0, "MMEAlert.esp") as GlobalVariable
    Actor sourceActor = Game.GetPlayer()
    If gate == None
        If !OStimConversionGateAlarm
            MMELog.Alarm("[MME Extensions Dialogue Gate] operation=refresh | actor=" + sourceActor + " | required conversion global missing")
            OStimConversionGateAlarm = True
        EndIf
        Return
    EndIf
    Float desired = 0.0
    If IsExtensionsEnabled() && MMEOStimBreastfeeding.IsDialogueEnabled() && playerEligible
        desired = 1.0
    EndIf
    Float previous = gate.GetValue()
    gate.SetValue(desired)
    If gate.GetValue() != desired
        If !OStimConversionGateAlarm
            MMELog.Alarm("[MME Extensions Dialogue Gate] operation=write/readback | actor=" + sourceActor + " | expected=" + desired + " | failed global update")
            OStimConversionGateAlarm = True
        EndIf
    Else
        OStimConversionGateAlarm = False
    EndIf
    If previous != desired
        MMELog.MasterDiagnostic("[MME Extensions Dialogue Gate] actor=" + sourceActor + " | backend=OStim | source eligible with milk=" + playerEligible + " | gate=" + previous + " -> " + desired + " | reason=" + reason)
    EndIf
EndFunction

GlobalVariable Function GetNewMilkMaidDialogueAvailabilityGlobal() Global
    Return Game.GetFormFromFile(0x00087D, "MMEAlert.esp") as GlobalVariable
EndFunction

; Records Milkmaids already present when this version starts to avoid false creation reports.
Function BaselineKnownMilkmaids()
    ; Baseline is intentionally cell-local and startup-only. The native scanner
    ; discovers future nearby actors; a permanent second actor scan is wasteful.
    Actor playerActor = Game.GetPlayer()
    RememberMilkmaid(playerActor)
    Cell currentCell = playerActor.GetParentCell()
    If currentCell == None
        Return
    EndIf
    Int count = currentCell.GetNumRefs(43)
    Int i = 0
    While i < count
        Actor candidate = currentCell.GetNthRef(i, 43) as Actor
        If candidate != None && candidate.Is3DLoaded()
            RememberMilkmaid(candidate)
        EndIf
        i += 1
    EndWhile
EndFunction

Function RememberMilkmaid(Actor candidate)
    If IsMMEMilkMaid(candidate)
        MMEActorPromptState.Refresh(candidate)
    StorageUtil.SetIntValue(candidate, KnownMilkmaidKey, 1)
    EndIf
EndFunction

; True when the actor was already recorded as an established Milkmaid.
Bool Function IsKnownMilkmaid(Actor candidate) Global
    Return candidate != None && StorageUtil.GetIntValue(candidate, "MMEExtensions.KnownMilkmaid", 0) == 1
EndFunction

; True while a candidate conversion is still awaiting MME's Milkmaid state.
Bool Function IsMilkmaidCreationPending(Actor candidate) Global
    If candidate == None || StorageUtil.GetIntValue(candidate, "MMEExtensions.PendingMilkmaid", 0) != 1
        Return False
    EndIf
    If StorageUtil.GetIntValue(candidate, "MMEExtensions.PendingMilkmaid.EffectOwned", 0) != 1
        Return True
    EndIf
    If candidate.IsUnconscious() || HasMilkmaidCreationEffect(candidate)
        Return True
    EndIf
    ; Self-heal a save/load or interrupted native removal callback.
    StorageUtil.UnsetIntValue(candidate, "MMEExtensions.PendingMilkmaid")
    StorageUtil.UnsetIntValue(candidate, "MMEExtensions.PendingMilkmaid.EffectOwned")
    Return False
EndFunction

Bool Function HasMilkmaidCreationEffect(Actor candidate) Global
    If candidate == None
        Return False
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None
        Return False
    EndIf
    MagicEffect makeMaidEffect = None
    If milkController.MME_MakeMilkmaid_Spell != None
        makeMaidEffect = milkController.MME_MakeMilkmaid_Spell.GetNthEffectMagicEffect(0)
    EndIf
    Potion lactacid = milkController.MME_Util_Potions.GetAt(0) as Potion
    MagicEffect lactacidEffect = None
    If lactacid != None
        lactacidEffect = lactacid.GetNthEffectMagicEffect(0)
    EndIf
    Return (makeMaidEffect != None && candidate.HasMagicEffect(makeMaidEffect)) || (lactacidEffect != None && candidate.HasMagicEffect(lactacidEffect))
EndFunction

; MME's DDi quest can exist even when DD is absent, including the full bridge
; selected by an older installer. Never use bridge existence as proof that
; its zadLibs dependency is loaded. No compile-time DD script dependency.
Bool Function IsDeviousDevicesAvailable() Global
    Return Game.GetModByName("Devious Devices - Assets.esm") != 255 && Quest.GetQuest("zadQuest") != None
EndFunction

; True when MME/DD reports armbinder/yoke restraint. Missing DD is expected
; and returns False before any bridge method dereferences zadLibs.
Bool Function IsFreeArmAnimationBlocked(Actor candidate) Global
    If candidate == None
        Return False
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None || milkController.DDi == None || !IsDeviousDevicesAvailable()
        Return False
    EndIf
    Return milkController.DDi.IsMilkingBlocked_Armbinder(candidate) || milkController.DDi.IsMilkingBlocked_Yoke(candidate)
EndFunction

; Narrative-facing semantic alias for the same authoritative MME/DD query.
Bool Function AreArmsRestrained(Actor candidate) Global
    Return IsFreeArmAnimationBlocked(candidate)
EndFunction

; Resolves MME's configured effects instead of relying on translated display names.
Bool Function IsMilkmaidCreationEffect(Int localEffectID)
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None
        Return False
    EndIf
    MagicEffect makeMaidEffect = None
    If milkController.MME_MakeMilkmaid_Spell != None
        makeMaidEffect = milkController.MME_MakeMilkmaid_Spell.GetNthEffectMagicEffect(0)
    EndIf
    Potion lactacid = milkController.MME_Util_Potions.GetAt(0) as Potion
    MagicEffect lactacidEffect = None
    If lactacid != None
        lactacidEffect = lactacid.GetNthEffectMagicEffect(0)
    EndIf
    If makeMaidEffect != None && makeMaidEffect.GetFormID() % 16777216 == localEffectID
        Return True
    EndIf
    Return lactacidEffect != None && lactacidEffect.GetFormID() % 16777216 == localEffectID
EndFunction

; Receives filtered MME magic-effect applications from the CommonLib bridge.
Event OnMMEEffectApplied(String eventName, String pluginName, Float localEffectForm, Form sender)
    If !IsExtensionsEnabled()
        Return
    EndIf
    Actor candidate = sender as Actor
    If candidate == None || !IsMilkmaidCreationEffect(localEffectForm as Int)
        Return
    EndIf
    If StorageUtil.GetIntValue(candidate, KnownMilkmaidKey, 0) == 1
        Return
    EndIf
    StorageUtil.SetIntValue(candidate, PendingMilkmaidKey, 1)
    StorageUtil.SetIntValue(candidate, EffectOwnedMilkmaidKey, 1)
    CheckMilkmaidCreation(candidate, "MME effect", False)
EndEvent

; Keeps armor introductions out of MME's complete Lactacid conversion window.
Event OnMMEEffectRemoved(String eventName, String pluginName, Float localEffectForm, Form sender)
    Actor candidate = sender as Actor
    If candidate != None && IsMilkmaidCreationEffect(localEffectForm as Int)
        StorageUtil.UnsetIntValue(candidate, PendingMilkmaidKey)
        StorageUtil.UnsetIntValue(candidate, EffectOwnedMilkmaidKey)
        MMELog.Diagnostic("[MME Extensions] MME Milkmaid conversion effect ended for " + GetActorName(candidate))
    EndIf
EndEvent

; Resolves the exact equipped ARMO published by the native global equip sink.
Event OnArmorEquipped(String eventName, String pluginName, Float localArmorForm, Form sender)
    ; Native events cross the DLL/Papyrus boundary as plugin name + local ID so
    ; load order is irrelevant. Resolve the actual ARMO here, then delegate all
    ; classification, settings, reactions, and narration to MMEArmorScript.
    If !IsExtensionsEnabled()
        Return
    EndIf
    Actor wearer = sender as Actor
    Bool diagnostic = MMEArmorScript.GetArmorDiagnostic()
    If wearer == None || pluginName == ""
        MMEArmorScript.ReportArmor(diagnostic, "equip rejected: actor or plugin missing")
        Return
    EndIf
    MMEActorPromptState.Refresh(wearer)
    Armor equippedArmor = Game.GetFormFromFile(localArmorForm as Int, pluginName) as Armor
    If equippedArmor == None
        MMEArmorScript.ReportArmor(diagnostic, "armor resolve failed | " + pluginName + ":" + (localArmorForm as Int))
        Return
    EndIf
    Bool chestTrapEquip = MMEChestArmorTrap.IsTrapEquipPending(wearer, equippedArmor)
    Bool alreadyTimedLocked = MMETimedArmorLock.IsLocked(wearer) && MMETimedArmorLock.GetDaysRemaining(wearer) > 0.0
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Int armorClass = MMEArmorScript.ClassifyArmor(milkController, equippedArmor, "armor story equip", wearer)
    Bool familiarEquip = MMEArmorFamiliarity.OnEquip(wearer, equippedArmor)
    Bool dwemerEquip = armorClass == 4
    Bool dwemerSeen = False
    If dwemerEquip
        dwemerSeen = MMEArmorIntroduction.HasSeenArmor(wearer, 4, equippedArmor)
    EndIf
    MMECustomArmorRegistry.HandleCustomArmorEquipped(wearer, equippedArmor)
    MMEMilkingEquipmentRefit.HandleArmorEquipped(wearer, equippedArmor)
    Bool initialLock = MMETimedArmorLock.TryLockRegisteredEquip(wearer, equippedArmor)
    ; Chest traps establish their lock synchronously before this equip event.
    ; Their exact, short-lived origin marker authorizes only that first story.
    If chestTrapEquip && MMETimedArmorLock.GetLockedArmor(wearer) == equippedArmor
        initialLock = True
        ; Claim before either first/repeat story can wait. This also covers
        ; first introductions when repeat trap stories are disabled.
        MMEChestArmorTrap.ClearTrapEquip(wearer, "initial story claimed")
    EndIf
    If alreadyTimedLocked && !initialLock
        MMELog.MasterDiagnostic("[MME Extensions Armor Introduction] equip presentation suppressed: active timed armor lock | actor=" + GetActorName(wearer))
        MMEArmorScript.HandleFamiliarArmorEquipped(wearer, equippedArmor)
        Return
    EndIf
    If familiarEquip && !chestTrapEquip
        ; Gameplay hooks above still run; the quiet path retains stripping checks.
        MMEArmorScript.HandleFamiliarArmorEquipped(wearer, equippedArmor)
        Return
    EndIf
    Bool trapStoryAttempted = False
    If chestTrapEquip && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableRepeatTrapArmorStories", 1) == 1
        trapStoryAttempted = True
        MMELog.MasterDiagnostic("[MME Extensions Armor Introduction] chest trap requested repeatable story | actor=" + GetActorName(wearer))
        Bool trapStoryPlayed = MMEArmorIntroduction.TryTrapEquipContext(wearer, equippedArmor, "Automatic Trap Equip", initialLock)
        MMEChestArmorTrap.ClearTrapEquip(wearer, "repeatable trap story handled equip")
        chestTrapEquip = False
        If trapStoryPlayed
            MMELog.MasterDiagnostic("[MME Extensions Armor Introduction] chest trap story completed | actor=" + GetActorName(wearer))
            Return
        EndIf
        MMELog.MasterDiagnostic("[MME Extensions Armor Introduction] chest trap story safely rejected; ordinary introduction suppressed | actor=" + GetActorName(wearer))
    EndIf
    If !trapStoryAttempted && (!alreadyTimedLocked || chestTrapEquip) && MMEArmorIntroduction.TryAutomaticEquipContext(wearer, equippedArmor, initialLock)
        If chestTrapEquip
            MMEChestArmorTrap.ClearTrapEquip(wearer, "first introduction consumed equip")
        EndIf
        MMELog.MasterDiagnostic("[MME Extensions Armor Introduction] ordinary equip reaction suppressed after successful introduction | actor=" + GetActorName(wearer))
        Return
    EndIf
    If !trapStoryAttempted && !chestTrapEquip && !alreadyTimedLocked && armorClass >= 1 && armorClass <= 4 \
        && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableRepeatOrdinaryArmorStories", 1) == 1
        MMELog.MasterDiagnostic("[MME Extensions Armor Introduction] ordinary equip requested repeatable story | actor=" + GetActorName(wearer) + " | class=" + armorClass)
        If MMEExtensionsAPI.TryRepeatArmorEquipStory(wearer, equippedArmor)
            MMELog.MasterDiagnostic("[MME Extensions Armor Introduction] ordinary equip story completed | actor=" + GetActorName(wearer) + " | class=" + armorClass)
            Return
        EndIf
        MMELog.MasterDiagnostic("[MME Extensions Armor Introduction] ordinary equip story safely rejected; normal armor reaction continues | actor=" + GetActorName(wearer) + " | class=" + armorClass)
    ElseIf alreadyTimedLocked && !chestTrapEquip && armorClass >= 1 && armorClass <= 4
        MMELog.MasterDiagnostic("[MME Extensions Armor Introduction] repeat story skipped for existing timed-lock equip | actor=" + GetActorName(wearer) + " | class=" + armorClass)
    EndIf
    If dwemerEquip
        String dwemerEquipEvent = "reequip"
        If !dwemerSeen
            dwemerEquipEvent = "firstEquip"
            MMEArmorIntroduction.MarkSeenArmor(wearer, 4, equippedArmor, "NPC/compatibility first equip narration")
        EndIf
        MMEAlertsSkyrimNet.NarrateDwemerSuitEvent(wearer, equippedArmor, dwemerEquipEvent)
        If chestTrapEquip
            MMEChestArmorTrap.ClearTrapEquip(wearer, "Dwemer narration handled equip")
        EndIf
        Return
    EndIf
    MMEArmorScript.HandleArmorEquipped(wearer, equippedArmor)
    If chestTrapEquip
        MMEChestArmorTrap.ClearTrapEquip(wearer, "equip handler complete")
    EndIf
EndEvent

; Cleans up JSON-backed Living/Parasite effects after the exact ARMO leaves.
Event OnArmorUnequipped(String eventName, String pluginName, Float localArmorForm, Form sender)
    If !IsExtensionsEnabled()
        Return
    EndIf
    Actor wearer = sender as Actor
    If wearer == None || pluginName == ""
        MMELog.MasterDiagnostic("[MME Extensions Custom Armor] unequip rejected: actor or plugin missing")
        Return
    EndIf
    Armor unequippedArmor = Game.GetFormFromFile(localArmorForm as Int, pluginName) as Armor
    If unequippedArmor == None
        MMELog.MasterDiagnostic("[MME Extensions Custom Armor] armor resolve failed on unequip | " + pluginName + ":" + (localArmorForm as Int))
        Return
    EndIf
    MMEActorPromptState.Refresh(wearer)
    MMEArmorFamiliarity.OnUnequip(wearer, unequippedArmor)
    MMEArmorRemoval.HandleArmorUnequipped(wearer, unequippedArmor)
    If MMETimedArmorLock.HandleUnequip(wearer, unequippedArmor)
        MMELog.MasterDiagnostic("[MME Extensions Timed Armor] ordinary unequip cleanup suppressed after protected re-equip | actor=" + GetActorName(wearer))
        Return
    EndIf
    MMECustomArmorRegistry.HandleCustomArmorUnequipped(wearer, unequippedArmor)
    If MMECustomArmorRegistry.ClassifyCustomArmor(unequippedArmor) == 4 || (MMEArmorFamiliarity.IsBodyArmor(unequippedArmor) && !MMEDwemerAttachment.Has(wearer, wearer.GetWornForm(Armor.GetMaskForSlot(32)) as Armor))
        MMEDwemerArmor.HandleArmorRemoved(wearer)
    EndIf
EndEvent

; Adds coverage for third-party mods using MME's public creation request.
Event OnMMEAddMilkmaidRequested(Form sender)
    If !IsExtensionsEnabled()
        Return
    EndIf
    CheckMilkmaidCreation(sender as Actor, "MME_AddMilkMaid")
EndEvent

; Waits for MME, validates a real false-to-true transition, and publishes it once.
Function CheckMilkmaidCreation(Actor candidate, String source, Bool ownsPendingMarker = True, Bool narrateCreation = True)
    If candidate != None && candidate == Game.GetPlayer()
        RefreshNewMilkMaidDialogueAvailability(IsMMESexLabBreastfeedingAvailable())
    EndIf
    ; This routine reconciles several creation signals that may arrive in either
    ; order. MilkQUEST membership is authoritative; effect/pending markers only
    ; explain whether conversion is still underway and who may clear the state.
    Bool diagnostic = JsonUtil.GetIntValue(SettingsFile, "enableMilkmaidCreationDiagnostic", 1) == 1
    If candidate == None
        If diagnostic
            Debug.Notification(MMELocalization.Text("Milkmaid Creation: failed - actor missing"))
        EndIf
        Return
    EndIf
    If StorageUtil.GetIntValue(candidate, KnownMilkmaidKey, 0) == 1
        If diagnostic
            Debug.Notification(MMELocalization.Text("Milkmaid Creation: ") + GetActorName(candidate) + MMELocalization.Text(" was already a Milkmaid"))
        EndIf
        Return
    EndIf
    If ownsPendingMarker && StorageUtil.GetIntValue(candidate, PendingMilkmaidKey, 0) == 1
        Return
    EndIf
    If ownsPendingMarker
        StorageUtil.SetIntValue(candidate, PendingMilkmaidKey, 1)
    EndIf
    If diagnostic
        Debug.Notification(MMELocalization.Text("Milkmaid Creation: detected ") + source + MMELocalization.Text(" on ") + GetActorName(candidate))
    EndIf
    Utility.Wait(1.5)
    If ownsPendingMarker
        StorageUtil.UnsetIntValue(candidate, PendingMilkmaidKey)
    EndIf
    If !IsMMEMilkMaid(candidate)
        If diagnostic
            Debug.Notification(MMELocalization.Text("Milkmaid Creation: conversion failed for ") + GetActorName(candidate))
        EndIf
        Return
    EndIf
    StorageUtil.SetIntValue(candidate, KnownMilkmaidKey, 1)
    ; All native Lactacid, dialogue, ordinary-milk, Skyrim.Net action, and
    ; third-party MME_AddMilkMaid routes converge here after the transition is
    ; authoritative. The forced API calls the same deduplicated helper at its
    ; animation start so it does not wait until that ten-second scene ends.
    MMEReactionSounds.PlayNewMilkMaidMoan(candidate)
    If diagnostic
        Debug.Notification(MMELocalization.Text("MME Extensions - ") + GetActorName(candidate) + MMELocalization.Text(" is a new Milkmaid!"))
    EndIf
    MMEAlertsSkyrimNet.SendMilkmaidCreated(candidate)
    If MMEChestMilkTrap.HasOwnedContext(candidate)
        MMEChestMilkTrap.TryNarrateContext(candidate)
    ElseIf narrateCreation
        MMEAlertsSkyrimNet.NarrateMilkmaidCreated(candidate)
    EndIf
    Int handle = ModEvent.Create("MMEExtensions_MilkmaidCreated")
    If handle
        ModEvent.PushForm(handle, candidate)
        ModEvent.Send(handle)
    EndIf
    ; Cosmetic weight work is deliberately last. A compatibility failure here
    ; must never suppress conversion feedback, narration, or the public event.
    MMEMaidWeightScaling.ReconcileActor(candidate, "Milk Maid created")
    MMEMaidBodyScaling.ReconcileActor(candidate, "Milk Maid created")
    If candidate == Game.GetPlayer()
        MMEMilkingEquipmentRefit.Reconcile("Milk Maid created")
    EndIf
EndFunction

; Routine native footprints share the existing master Papyrus trace gate.
Event OnMaidBodyTrace(String eventName, String detail, Float numArg, Form sender)
    MMELog.MasterDiagnostic("[MME Extensions Maid Body] actor=" + sender + " | " + detail)
EndEvent

; Completion remains registered while disabled so pending cleanup can finish.
Event OnMaidBodyComplete(String eventName, String token, Float success, Form sender)
    MMEMaidBodyScaling.CompleteActor(sender as Actor, token as Int, success == 1.0)
EndEvent

; Receives low-cost lifecycle signals from the optional CommonLibSSE-NG DLL.
Event OnNativeLifecycle(String eventName, String reason, Float numArg, Form sender)
    If IsExtensionsEnabled()
        MMEArmorFamiliarity.Observe(MMEExtensionsNative.GetNearbyActors(2000.0))
    EndIf
    If reason == "load"
        ; Existing saves do not reliably rerun quest/effect initialization.
        MMEAutoRelief.Recover()
        RegisterForModEvent("MMEExtensions_AutoPatronOutcome", "OnAutoPatronOutcome")
        RegisterForModEvent("MMEExtensions_BreastfeedingStarted", "OnAutomaticBreastfeedingStarted")
        MMELog.MasterDiagnostic("[MME Auto Relief] load recovery | outcome listeners restored")
        RegisterDeveloperChestEvent()
        MMEDungeonSurprise activeTrap = StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active") as MMEDungeonSurprise
        If activeTrap != None
            activeTrap.Recover()
        EndIf
        MMEGroupShoutController group = MMEGroupShoutController.Get()
        If group != None
            group.Recover()
        EndIf
        MMEShoutBreastfeedingBridge.MigrateLearnedShout()
        ; Confirm the master logging flag in each enabled save-load log.
        MMELog.MasterDiagnostic("[MME Extensions DEBUG] Master Papyrus Logging ON")
        ; Runtime callbacks are not restored from a save. This path is required
        ; even when quest OnInit/MCM upgrades/player-effect load do not run.
        ; Keep it before the master-off return; disabled callbacks render empty.
        MMELog.MasterDiagnostic("[MME Actor Prompt] save-load recovery entry | MME enabled=" + IsExtensionsEnabled())
        If Game.GetModByName("SkyrimNet.esp") != 255
            MMELog.MasterDiagnostic("[MME Actor Prompt] save-load recovery dispatch | initializing direct prompt state")
            MMEAlertsSkyrimNet.RegisterPromptDecorator()
            UnregisterForModEvent("MMEExtensions_NarrationEditorResult")
            RegisterForModEvent("MMEExtensions_NarrationEditorResult", "OnPromptLoreEdited")
            MMELog.MasterDiagnostic("[MME Actor Prompt] save-load recovery returned | direct transport refreshed")
        Else
            MMELog.MasterDiagnostic("[MME Actor Prompt] save-load recovery skipped | optional Skyrim.Net absent")
        EndIf
        ; Existing saves need new listeners even without an MCM version update
        ; or an ActiveMagicEffect OnPlayerLoadGame callback.
        UnregisterForModEvent("MMEExtensions_MaidBodyTrace")
        RegisterForModEvent("MMEExtensions_MaidBodyTrace", "OnMaidBodyTrace")
        UnregisterForModEvent("MMEExtensions_MaidBodyComplete")
        RegisterForModEvent("MMEExtensions_MaidBodyComplete", "OnMaidBodyComplete")
        MMEMaidBodyScaling.ReconcileAll("save loaded", True)
        RegisterForModEvent("MMEExtensions_SorenessFeedback", "OnSorenessFeedback")
    MMEMovementSounds.MigrateFullRoutes()
        MMETimedArmorLock.RecoverAfterLoad()
        MMEExhaustion.Recover()
        MMEDungeonTrapEquipment.Recover()
        ResetMovementSlapAfterLoad()
        MMEArmorIntroduction.RestorePlayerMovementIfNeeded(Game.GetPlayer(), "native load event")
        MMEReactionAnimation.RestorePlayerMovementIfNeeded(Game.GetPlayer(), "native load event")
    EndIf
    If !IsExtensionsEnabled()
        Return
    EndIf
    If reason == "load"
        MMEDwemerAttachment.ReportLegacy()
        MMEItemAttachments.ReportMigration()
        ; Loading inside a venue establishes a baseline rather than pretending
        ; the player just entered. Any pre-save real-time deadline is discarded.
        CancelInnPalaceDrink("save loaded")
        UnregisterForMenu("Dialogue Menu")
        RegisterForMenu("Dialogue Menu")
        ; The native lifecycle signal survives saves whose permanent player
        ; ActiveMagicEffect predates its OnPlayerLoadGame handler. Rebuild the
        ; authoritative real-time deadlines here as well so arousal monitoring
        ; cannot remain silently stopped after loading one of those saves.
        UpdatePolling()
        MMELog.MasterDiagnostic("[MME Extensions Lifecycle] real-time polling rebuilt after load | nextArousalScan=" + NextArousalEffectUpdate)
        If MMEArousalEffects.IsEnabled() && NextArousalEffectUpdate <= 0.0
            MMELog.Alarm("[MME Extensions Arousal Effects] FAILURE: load recovery left enabled arousal monitoring without a scheduled scan")
        EndIf
    EndIf
    RefreshMMESexLabAnimationGate("lifecycle " + reason)
    MMEMaidBodyScaling.ReconcileAll("lifecycle " + reason)
    RefreshCapacity(reason)
    If JsonUtil.GetIntValue(SettingsFile, "enableLifecycleDiagnostic", 0) == 1
        Debug.Notification(MMELocalization.Text("MME Extensions: detected ") + reason)
        MMELog.Diagnostic("[MME Extensions Lifecycle] detected " + reason)
        ShowDebugCapacitySnapshot()
    EndIf
EndEvent

; Subscribes to MME's global events; requires PapyrusUtil ModEvent support.
Function RegisterMilkingEvents()
    ; MME emits these events for every actor, regardless of which animation
    ; variant or milking device is in use.
    UnregisterForModEvent("MilkQuest.StartMilkingMachine")
    UnregisterForModEvent("MilkQuest.StopMilkingMachine")
    UnregisterForModEvent("MME_MilkingDone")
    UnregisterForModEvent("MME_MilkCycleComplete")
    RegisterForModEvent("MilkQuest.StartMilkingMachine", "OnMMEMilkingStart")
    RegisterForModEvent("MilkQuest.StopMilkingMachine", "OnMMEMilkingStop")
    RegisterForModEvent("MME_MilkingDone", "OnMMEMilkingDone")
    RegisterForModEvent("MME_MilkCycleComplete", "OnMMEMilkCycleComplete")
    MMEMilkingDiagnostics.ResetWatchdogs()
EndFunction

; Subscribes to the DHLP Suspend/Resume convention used by other mods before
; they temporarily claim the player. MME Extensions only listens: it never
; sends dhlp-Suspend or dhlp-Resume, so it takes on no ownership or cleanup
; responsibilities beyond clearing its own transient flag.
Function RegisterDhlpEvents()
    ; Registration is idempotent for the same reason as the other controller
    ; ModEvents: unregister first so reloads and MCM upgrades cannot accumulate
    ; duplicate callbacks. A fresh registration also clears any stale suspend
    ; state left behind by a mod that never resumed before the save was loaded.
    UnregisterForModEvent("dhlp-Suspend")
    RegisterForModEvent("dhlp-Suspend", "OnDhlpSuspend")
    UnregisterForModEvent("dhlp-Resume")
    RegisterForModEvent("dhlp-Resume", "OnDhlpResume")
    StorageUtil.UnsetIntValue(None, DhlpSuspendedKey)
EndFunction

; Records an external mod's request to treat the player as temporarily claimed.
Event OnDhlpSuspend(String eventName, String strArg, Float numArg, Form sender)
    SetDhlpSuspended(True, sender)
EndEvent

; Releases the external claim so player reactions may start again.
Event OnDhlpResume(String eventName, String strArg, Float numArg, Form sender)
    SetDhlpSuspended(False, sender)
EndEvent

; Single writer for the transient DHLP flag. StorageUtil keeps the value
; readable from the Global safety gate without needing a controller reference.
Function SetDhlpSuspended(Bool suspended, Form sender)
    If suspended
        StorageUtil.SetIntValue(None, DhlpSuspendedKey, 1)
        MMELog.Diagnostic("[MME Extensions DHLP] suspended by " + DhlpSenderLabel(sender))
    Else
        StorageUtil.UnsetIntValue(None, DhlpSuspendedKey)
        MMELog.Diagnostic("[MME Extensions DHLP] resumed by " + DhlpSenderLabel(sender))
    EndIf
EndFunction

String Function DhlpSenderLabel(Form sender)
    If sender == None
        Return "<unknown>"
    EndIf
    String label = sender.GetName()
    If label == ""
        label = "<unnamed form>"
    EndIf
    Return label
EndFunction

; Accepts only loaded MME Milk Maids within the fixed local reaction radius.
Bool Function IsNearbyMilkMaid(Actor candidate)
    If !IsMMEMilkMaid(candidate) || !candidate.Is3DLoaded()
        Return False
    EndIf
    Return Game.GetPlayer().GetDistance(candidate) <= NearbyRange
EndFunction

; Handles MME's authoritative start broadcast and suppresses duplicate starts.
Event OnMMEMilkingStart(Form actorForm, Int animationSpeed, Int milkingType)
    If !IsExtensionsEnabled()
        Return
    EndIf
    Actor milkMaid = actorForm as Actor
    MMEFullnessState.Block(milkMaid, "mme-milking", True)
    ; Dwemer Mode 4 resets MME's animation flag before this authoritative
    ; start event. Reassert its prepared standing event here so its ordering
    ; matches MME's original Living/Parasite Mode-3 sequence.
    MMEDwemerArmor.HandleMMEMilkingStart(milkMaid)
    ConfirmOrCancelAutoSelfMilking(milkMaid)
    If !IsNearbyMilkMaid(milkMaid)
        Return
    EndIf
    ; MME can repeat stage events, so only react to the first start for an actor.
    If StorageUtil.GetIntValue(milkMaid, MilkingStateKey, 0) == 1
        Return
    EndIf
    StorageUtil.SetIntValue(milkMaid, MilkingStateKey, 1)
    If JsonUtil.GetIntValue(SettingsFile, "enableMilkingEventDebug", 1) == 1
        Debug.Notification(MMELocalization.Text("MME Alerts - MILKING START: ") + GetActorName(milkMaid))
        MMELog.Diagnostic("[MMEAlert] MILKING START: " + GetActorName(milkMaid))
    EndIf
    PlayMilkingReaction(milkMaid, True)
    If !MMEDwemerArmor.IsSequenceActive(milkMaid)
        MMEAlertsSkyrimNet.SendMilkingStart(milkMaid)
    Else
        MMELog.MasterDiagnostic("[MME Extensions Dwemer Suit Narration] generic milking_start suppressed")
    EndIf
    PublishMilkingEvent("MMEAlerts_MilkingStart", milkMaid)
EndEvent

; Handles MME's animation-adjacent stop broadcast for timely ending audio.
Event OnMMEMilkingStop(Form actorForm, Int animationSpeed, Int milkingType)
    If !IsExtensionsEnabled()
        Return
    EndIf
    Actor milkMaid = actorForm as Actor
    FinishMilking(milkMaid)
EndEvent

; Provides an authoritative completion fallback if the earlier stop was missed.
Event OnMMEMilkingDone(Form actorForm, Int bottles, Int boobgasmCount, Int cumCount)
    MMEFullnessState.Block(actorForm as Actor, "mme-milking", False)
    MMEFullnessState.Refresh(actorForm as Actor)
    If !IsExtensionsEnabled()
        Return
    EndIf
    ; Completion is a fallback when MME's earlier stop event was missed. The
    ; per-actor state prevents the normal stop/done pair from playing twice.
    Actor milkMaid = actorForm as Actor
    FinishMilking(milkMaid)
    If milkMaid != None && StorageUtil.GetIntValue(milkMaid, "MME.Source.LastMethod", 0) != 5
        MMEPostMilking.NarrateLast(milkMaid)
    EndIf
    MMEMaidWeightScaling.ReconcileActor(milkMaid, "MME milking completed")
    MMEMaidBodyScaling.ReconcileActor(milkMaid, "MME milking completed")
    If milkMaid == Game.GetPlayer()
        MMEBodyEffects.Reconcile("MME milking completed")
        MMEMilkingEquipmentRefit.Reconcile("MME milking completed")
    EndIf
EndEvent

; MME sends this after completing its normal production batch. The event has no
; actor payload, so the dedicated Dwemer service performs one native nearby scan.
; SendModEvent appends the fourth sender argument to the three explicit values.
Event OnMMEMilkCycleComplete(String eventName, String strArg, Float numArg, Form sender)
    MMEFullnessState.RefreshNearby()
    MMEMilkingDiagnostics.Trace("completion event received | sender=" + sender)
    If !IsExtensionsEnabled()
        MMEMilkingDiagnostics.Trace("completion ignored | Extensions disabled")
        Return
    EndIf
    MMEMaidWeightScaling.ReconcileAll("MME milk cycle completed")
    MMEMaidBodyScaling.ReconcileAll("MME milk cycle completed")
    MMEBodyEffects.Reconcile("MME milk cycle completed")
    MMEMilkingEquipmentRefit.Reconcile("MME milk cycle completed")
    MMEDwemerArmor.ProcessNearbyDwemerArmor()
EndEvent

; Clears per-actor session state and emits one nearby end reaction at most.
Function FinishMilking(Actor milkMaid)
    If milkMaid == None || StorageUtil.GetIntValue(milkMaid, MilkingStateKey, 0) != 1
        Return
    EndIf
    StorageUtil.UnsetIntValue(milkMaid, MilkingStateKey)
    MMEFullnessState.Block(milkMaid, "mme-milking", False)
    MMEFullnessState.Refresh(milkMaid)
    If milkMaid == Game.GetPlayer()
        RefreshNewMilkMaidDialogueAvailability(IsMMESexLabBreastfeedingAvailable())
    EndIf
    If IsNearbyMilkMaid(milkMaid)
        If JsonUtil.GetIntValue(SettingsFile, "enableMilkingEventDebug", 1) == 1
            Debug.Notification(MMELocalization.Text("MME Alerts - MILKING END: ") + GetActorName(milkMaid))
            MMELog.Diagnostic("[MMEAlert] MILKING END: " + GetActorName(milkMaid))
        EndIf
        PlayMilkingReaction(milkMaid, False)
        If !MMEDwemerArmor.IsSequenceActive(milkMaid)
            MMEAlertsSkyrimNet.SendMilkingEnd(milkMaid)
        Else
            MMELog.MasterDiagnostic("[MME Extensions Dwemer Suit Narration] generic milking_end suppressed")
        EndIf
        PublishMilkingEvent("MMEAlerts_MilkingEnd", milkMaid)
    EndIf
EndFunction

; Plays the ESP-defined Hot start or Mild end pool using shared MCM settings.
Function PlayMilkingReaction(Actor sourceActor, Bool starting)
    If JsonUtil.GetIntValue(SettingsFile, "enableReactionSounds", 1) != 1 || JsonUtil.GetIntValue(SettingsFile, "enableMilkingMoans", 1) != 1
        Return
    EndIf
    Int localFormID = 0x000854 ; Mild/low SOUN marker for completion
    If starting
        localFormID = 0x000856 ; Hot SOUN marker for start
    EndIf
    localFormID = MMEReactionSounds.GetMarkerFormID(sourceActor, localFormID)
    Sound reaction = Game.GetFormFromFile(localFormID, "MMEAlert.esp") as Sound
    If reaction == None
        MMELog.Alarm("[MMEAlert] milking sound marker did not resolve: " + localFormID)
        Return
    EndIf
    Int instance = reaction.Play(sourceActor)
    If instance > 0
        Sound.SetInstanceVolume(instance, JsonUtil.GetFloatValue(SettingsFile, "reactionSoundVolume", 100.0) / 100.0)
    Else
        MMELog.Diagnostic("[MMEAlert] milking Sound.Play returned " + instance)
    EndIf
EndFunction

; Publishes a stable actor-only event for the future native/SkyrimNet bridge.
Function PublishMilkingEvent(String eventName, Actor milkMaid)
    ; Stable handoff point for the future native/SkyrimNet bridge.
    Int handle = ModEvent.Create(eventName)
    If handle
        ModEvent.PushForm(handle, milkMaid)
        ModEvent.Send(handle)
    EndIf
EndFunction

; Synchronizes optional capacity polling with its persisted MCM toggle.
Function UpdatePolling()
    MMEFullnessState.Configure()
    MMEMovementSounds.Invalidate()
    MovementSlapLastBlockReason = "<not checked>"
    StopMovementSlap("scheduler settings changed")
    MMEMovementSoundPlayback.Reset("scheduler settings changed")
    NextMovementSlapUpdate = 0.0
    ; Rebuild absolute deadlines from MCM settings. This function owns the only
    ; recurring capacity/Skyrim.Net/debug schedules; armor checks remain
    ; event-driven one-shots inserted into the same deadline set.
    UnregisterForUpdate()
    If !IsExtensionsEnabled()
        NextCapacityUpdate = 0.0
        NextMilkLeakUpdate = 0.0
        NextArousalEffectUpdate = 0.0
        NextBodyEffectsUpdate = 0.0
        NextSkyrimNetUpdate = 0.0
        NextDebugUpdate = 0.0
        NextThoughtDebugUpdate = 0.0
        NextSexLabFallbackCheck = 0.0
        NextOManiaCompatibilityCheck = 0.0
        SexLabFallbackCheckAttempts = 0
        Return
    EndIf
    Float now = Utility.GetCurrentRealTime()
    If IsMovementSlapEnabled()
        NextMovementSlapUpdate = now + 0.5
    EndIf
    If JsonUtil.GetIntValue(SettingsFile, "enableCapacityPolling", 1) == 1
        NextCapacityUpdate = now + JsonUtil.GetFloatValue(SettingsFile, "pollingInterval", 15.0)
    Else
        NextCapacityUpdate = 0.0
    EndIf
    NextMilkLeakUpdate = 0.0
    If MMEMilkLeakAPI.Manager() != None
        NextMilkLeakUpdate = now + 15.0
    EndIf
    If MMEArousalEffects.IsEnabled()
        NextArousalEffectUpdate = now + MMEArousalEffects.GetScanInterval()
        MMELog.MasterDiagnostic("[MME Extensions Arousal Effects] scheduler armed | interval=" + MMEArousalEffects.GetScanInterval() + " seconds")
    Else
        NextArousalEffectUpdate = 0.0
        MMELog.MasterDiagnostic("[MME Extensions Arousal Effects] scheduler inactive | feature disabled or arousal framework unavailable")
    EndIf
    If MMEBodyEffects.IsAnyFeatureEnabled()
        NextBodyEffectsUpdate = now + MMEBodyEffects.GetUpdateInterval()
        MMELog.MasterDiagnostic("[MME Extensions Body] scheduler armed | interval=" + MMEBodyEffects.GetUpdateInterval() + " seconds")
    Else
        NextBodyEffectsUpdate = 0.0
        MMEBodyEffects.Reconcile("body scheduler disabled")
    EndIf
    ; Legacy deadline retained for saved fields; actor state is prompt-rendered.
    NextSkyrimNetUpdate = 0.0
    If JsonUtil.GetIntValue(SettingsFile, "enableDebugMilkReport", 0) == 1
        NextDebugUpdate = now + 5.0
    Else
        NextDebugUpdate = 0.0
    EndIf
    If JsonUtil.GetIntValue(SettingsFile, "enableMilkMaidThoughtsDebug", 0) == 1
        NextThoughtDebugUpdate = now + 15.0
    Else
        NextThoughtDebugUpdate = 0.0
    EndIf
    If MMEOManiaCompatibility.IsEnabled()
        NextOManiaCompatibilityCheck = now + 2.0
    Else
        NextOManiaCompatibilityCheck = 0.0
    EndIf
    ScheduleNextUpdate()
EndFunction

; Schedules the debounced player armor stripping check three seconds from now.
; Re-scheduling cancels the previous single update, so rapid successive drinks
; collapse into one check timed after the most recent drink.
Function RequestPlayerArmorCheck()
    ; Debounce at the deadline level. Rapid drinks overwrite NextArmorCheck, but
    ; the StorageUtil generation token remains the authority consumed by the
    ; eventual Armor Stripping Check.
    Float now = Utility.GetCurrentRealTime()
    NextArmorCheck = now + 3.0
    MMEArmorScript.Report(MMEArmorScript.GetDiagnostic(), "timer armed | delay=3 seconds | due=" + NextArmorCheck)
    ScheduleNextUpdate()
EndFunction

Function RequestOStimBreastfeedingWatchdog()
    NextOStimBreastfeedingWatchdog = Utility.GetCurrentRealTime() + 1.0
    ScheduleNextUpdate()
EndFunction

Function ScheduleNextUpdate()
    ; Select the earliest absolute deadline across all controller-owned work.
    ; Overdue candidates are clamped positive: RegisterForSingleUpdate ignores
    ; non-positive delays, which previously allowed a due armor check to vanish.
    Float now = Utility.GetCurrentRealTime()
    Float delay = 0.0
    Float candidate = 0.0
    Float autoReliefDeadline = MMEAutoRelief.NextDeadline()
    If autoReliefDeadline > 0.0
        delay = autoReliefDeadline - now
        If delay < 0.01
            delay = 0.01
        EndIf
    EndIf
    Float tentacleDeadline = MMETentacleTiers.NextCompletion()
    If MMETentacleEffects.IsEnabled() && NextTentacleDiscovery <= 0.0
        NextTentacleDiscovery = now + 15.0
    EndIf
    If NextTentacleDiscovery > 0.0
        candidate = NextTentacleDiscovery - now
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
        If delay < 0.01
            delay = 0.01
        EndIf
    EndIf
    If tentacleDeadline > 0.0 && (delay <= 0.0 || tentacleDeadline - now < delay)
        delay = tentacleDeadline - now
        If delay < 0.01
            delay = 0.01
        EndIf
    EndIf
    Float armorRemovalDeadline = MMEArmorRemoval.GetNextVerificationDeadline()
    If armorRemovalDeadline > 0.0
        candidate = armorRemovalDeadline - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If NextCapacityUpdate > 0.0
        candidate = NextCapacityUpdate - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        delay = candidate
    EndIf
    If NextMilkLeakUpdate > 0.0
        candidate = NextMilkLeakUpdate - now
        If candidate < 0.01
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If NextArousalEffectUpdate > 0.0
        candidate = NextArousalEffectUpdate - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If NextBodyEffectsUpdate > 0.0
        candidate = NextBodyEffectsUpdate - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If NextDebugUpdate > 0.0
        candidate = NextDebugUpdate - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If NextThoughtDebugUpdate > 0.0
        candidate = NextThoughtDebugUpdate - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If NextArmorCheck > 0.0
        candidate = NextArmorCheck - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If NextArmorReminder > 0.0
        candidate = NextArmorReminder - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If NextOStimBreastfeedingWatchdog > 0.0
        candidate = NextOStimBreastfeedingWatchdog - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If NextSexLabFallbackCheck > 0.0
        candidate = NextSexLabFallbackCheck - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If NextOManiaCompatibilityCheck > 0.0
        candidate = NextOManiaCompatibilityCheck - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If NextInnPalaceDrink > 0.0
        candidate = NextInnPalaceDrink - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If NextMovementSlapUpdate > 0.0
        candidate = NextMovementSlapUpdate - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If NextBreastBouncePresentation > 0.0
        candidate = NextBreastBouncePresentation - now
        If candidate <= 0.0
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    Float promptRetry = MMEActorPromptState.NextRetry()
    If promptRetry > 0.0
        candidate = promptRetry - now
        If candidate < 0.01
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    Float promptExpiry = MMEActorPromptState.NextExpiry()
    If promptExpiry > 0.0
        candidate = promptExpiry - now
        If candidate < 0.01
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    Float wardrobeDeadline = MMEDungeonTrapEquipment.RetryDeadline()
    If wardrobeDeadline > 0.0
        candidate = wardrobeDeadline - now
        If candidate < 0.01
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    Float exhaustionDeadline = MMEExhaustion.NextDeadline()
    If exhaustionDeadline > 0.0
        candidate = exhaustionDeadline - now
        If candidate < 0.01
            candidate = 0.01
        EndIf
        If delay <= 0.0 || candidate < delay
            delay = candidate
        EndIf
    EndIf
    If delay > 0.0
        ; The dialogue-menu armor reminder needs a short retry. All other work
        ; is intentionally throttled to one second to avoid tight Papyrus loops.
        Float minimumDelay = 1.0
        If NextMovementSlapUpdate > 0.0
            minimumDelay = 0.5
        EndIf
        If NextArmorReminder > 0.0
            minimumDelay = 0.25
        EndIf
        If delay < minimumDelay
            delay = minimumDelay
        EndIf
        RegisterForSingleUpdate(delay)
    EndIf
EndFunction

; Services independent local-capacity and SkyrimNet status schedules.
Event OnUpdate()
    MMEAutoRelief.Tick()
    MMEExhaustion.Tick()
    MMEDungeonTrapEquipment.TickRetries()
    MMEActorPromptState.ExpireRecent()
    MMEActorPromptState.DrainRefreshRetries()
    If !IsExtensionsEnabled()
        MMEFullnessState.Reset()
    StopMovementSlap("Extensions disabled")
        MMEMovementSoundPlayback.Reset("Extensions disabled during update")
        NextMovementSlapUpdate = 0.0
    EndIf
    MMEMilkingDiagnostics.CheckWatchdogs()
    ; Snapshot due flags before executing work so each deadline is serviced at
    ; most once per callback. Capacity and Skyrim.Net share the same actor scan.
    If !IsExtensionsEnabled()
        NextArousalEffectUpdate = 0.0
        NextBodyEffectsUpdate = 0.0
        MMEBodyEffects.ClearOwnedEffects(Game.GetPlayer(), "Extensions disabled")
        NextArmorCheck = 0.0
        NextArmorReminder = 0.0
        NextBreastBouncePresentation = 0.0
        PendingBreastBounceActor = None
        NextSexLabFallbackCheck = 0.0
        NextOManiaCompatibilityCheck = 0.0
        CancelInnPalaceDrink("extensions disabled")
        SexLabFallbackCheckAttempts = 0
        ArmorReminderRetries = 0
        MMEArmorScript.CancelPlayerArmorCheck(Game.GetPlayer())
        Return
    EndIf
    MMEOriginalSettings.EnsurePreferredMilkDefault()
    Float now = Utility.GetCurrentRealTime()
    Float armorRemovalDeadline = MMEArmorRemoval.GetNextVerificationDeadline()
    Bool armorRemovalDue = armorRemovalDeadline > 0.0 && now >= armorRemovalDeadline
    MMETentacleTiers.Complete()
    Bool tentacleDiscoveryDue = NextTentacleDiscovery > 0.0 && now >= NextTentacleDiscovery
    Bool milkLeakDue = NextMilkLeakUpdate > 0.0 && now >= NextMilkLeakUpdate
    Bool capacityDue = NextCapacityUpdate > 0.0 && now >= NextCapacityUpdate
    Bool arousalEffectDue = NextArousalEffectUpdate > 0.0 && now >= NextArousalEffectUpdate
    Bool bodyEffectsDue = NextBodyEffectsUpdate > 0.0 && now >= NextBodyEffectsUpdate
    If NextMovementSlapUpdate > 0.0 && now >= NextMovementSlapUpdate
        UpdateMovementSlap()
        If IsMovementSlapEnabled()
            NextMovementSlapUpdate = Utility.GetCurrentRealTime() + 0.5
        Else
            NextMovementSlapUpdate = 0.0
        EndIf
    EndIf
    Bool debugDue = NextDebugUpdate > 0.0 && now >= NextDebugUpdate
    Bool thoughtDebugDue = NextThoughtDebugUpdate > 0.0 && now >= NextThoughtDebugUpdate
    Bool armorReminderDue = NextArmorReminder > 0.0 && now >= NextArmorReminder
    Bool ostimBreastfeedingDue = NextOStimBreastfeedingWatchdog > 0.0 && now >= NextOStimBreastfeedingWatchdog
    Bool sexLabFallbackDue = NextSexLabFallbackCheck > 0.0 && now >= NextSexLabFallbackCheck
    Bool oManiaCompatibilityDue = NextOManiaCompatibilityCheck > 0.0 && now >= NextOManiaCompatibilityCheck
    Bool innPalaceDrinkDue = NextInnPalaceDrink > 0.0 && now >= NextInnPalaceDrink
    Bool breastBouncePresentationDue = NextBreastBouncePresentation > 0.0 && now >= NextBreastBouncePresentation
    If armorRemovalDue
        MMEArmorRemoval.ResolveDueVerifications(now)
    EndIf
    If milkLeakDue || capacityDue || thoughtDebugDue || arousalEffectDue || tentacleDiscoveryDue
        ScanNearbyMilkMaids(False, capacityDue, thoughtDebugDue, arousalEffectDue)
    EndIf
    If milkLeakDue
        NextMilkLeakUpdate = now + 15.0
    EndIf
    If tentacleDiscoveryDue
        NextTentacleDiscovery = 0.0
        ScheduleNextInjection(Utility.GetCurrentGameTime())
        ArmNextGameTimeUpdate(Utility.GetCurrentGameTime())
    EndIf
    If bodyEffectsDue
        MMEBodyEffects.Reconcile("shared scheduler")
    EndIf
    ; Advance recurring deadlines from this callback's timestamp. One-shot
    ; armor deadlines are cleared only when their work is consumed.
    If capacityDue
        NextCapacityUpdate = now + JsonUtil.GetFloatValue(SettingsFile, "pollingInterval", 15.0)
    EndIf
    If arousalEffectDue
        If MMEArousalEffects.IsEnabled()
            NextArousalEffectUpdate = now + MMEArousalEffects.GetScanInterval()
        Else
            NextArousalEffectUpdate = 0.0
        EndIf
    EndIf
    If bodyEffectsDue
        If MMEBodyEffects.IsAnyFeatureEnabled()
            NextBodyEffectsUpdate = now + MMEBodyEffects.GetUpdateInterval()
        Else
            NextBodyEffectsUpdate = 0.0
        EndIf
    EndIf
    NextSkyrimNetUpdate = 0.0
    If debugDue
        ShowDebugCapacitySnapshot()
        NextDebugUpdate = now + 5.0
    EndIf
    If thoughtDebugDue
        NextThoughtDebugUpdate = now + 15.0
    EndIf
    If armorReminderDue
        TryShowServiceArmorReminder()
    EndIf
    If ostimBreastfeedingDue
        NextOStimBreastfeedingWatchdog = 0.0
        MMEDebug breastfeedingService = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEDebug
        If breastfeedingService != None
            breastfeedingService.HandleWatchdogUpdate()
        EndIf
    EndIf
    If sexLabFallbackDue
        NextSexLabFallbackCheck = 0.0
        CheckSexLabFallbackAfterGrace()
    EndIf
    If oManiaCompatibilityDue
        NextOManiaCompatibilityCheck = 0.0
        MMEOManiaCompatibility.ConvertOneNearbyPregnancy(NearbyRange)
        If MMEOManiaCompatibility.IsEnabled()
            NextOManiaCompatibilityCheck = Utility.GetCurrentRealTime() + JsonUtil.GetFloatValue(MMEOManiaCompatibility.GetConfigFile(), "scanIntervalSeconds", 10.0)
        EndIf
    EndIf
    If innPalaceDrinkDue
        Location venue = PendingInnPalaceVenue
        Int venueKind = PendingInnPalaceVenueKind
        ; Clear first so the forced equip and its callbacks cannot consume this
        ; deadline twice. The service starts cooldown only after consumption.
        CancelInnPalaceDrink("timer fired")
        MMEInnPalaceMilkEvent.ProcessDue(venue, venueKind, NearbyRange)
    EndIf
    If breastBouncePresentationDue
        Actor bounceActor = PendingBreastBounceActor
        PendingBreastBounceActor = None
        NextBreastBouncePresentation = 0.0
        MMEBreastBounceEffects.Present(bounceActor)
    EndIf
    ; Earlier scan/diagnostic work may be latent. Re-read real time so an
    ; armor timer that became due during this update fires in this same pass.
    now = Utility.GetCurrentRealTime()
    Bool armorDue = NextArmorCheck > 0.0 && now >= NextArmorCheck
    If armorDue
        ; Clear the deadline before calling the armor script. That script may
        ; trigger animation/equip activity, which must not re-enter this check.
        NextArmorCheck = 0.0
        MMEArmorScript.Report(MMEArmorScript.GetDiagnostic(), "timer fired")
        MMEArmorScript.CheckPlayerArmorNow(Game.GetPlayer())
    EndIf
    ; Recompute from all remaining deadlines. ScheduleNextUpdate handles work
    ; that became overdue while a latent scan or diagnostic was running.
    ScheduleNextUpdate()
EndEvent

; Public entry used by the stateless armor-removal facade. It only recomputes
; the existing shared timer and creates no additional polling registration.
Function RefreshArmorRemovalScheduling()
    ScheduleNextUpdate()
EndFunction

String Function DiagnosticBool(Bool value)
    If value
        Return "yes"
    EndIf
    Return "no"
EndFunction

; Audits MME's original SexLab breastfeeding route only. This runs from the
; native Hey there INFO event after Fragment_00 has refreshed MME's condition
; quest; it observes live records and state but never starts or alters a scene.
; Audits only the independent OStim alternatives. A route can pass its CTDAs
; yet remain absent when its INFO was incorrectly placed in an original MME
; response chain; that structural distinction is deliberately surfaced.
; Reports the exact live values used by MME's two breastfeeding INFOs. The
; snapshot repeats only when its state changes, so selecting MME's opening
; line exposes the before/after Fragment_00 refresh without notification spam.
; Lets player lifecycle events request an immediate capacity rescan.
Function RefreshCapacity(String reason = "event")
    If !IsExtensionsEnabled()
        Return
    EndIf
    ScanNearbyMilkMaids(False, True)
EndFunction

; Validates MME membership through its StorageUtil level key.
Bool Function IsMMEMilkMaid(Actor candidate)
    If candidate == None || candidate.IsDead() || candidate.IsDisabled()
        Return False
    EndIf
    Return StorageUtil.HasFloatValue(candidate, "MME.MilkMaid.Level")
EndFunction

; Resolves a safe actor display name for notifications and diagnostics.
String Function GetActorName(Actor candidate)
    String actorName = candidate.GetDisplayName()
    If actorName == ""
        ActorBase baseActor = candidate.GetLeveledActorBase()
        If baseActor != None
            actorName = baseActor.GetName()
        EndIf
    EndIf
    If actorName == ""
        actorName = "This Milk Maid"
    EndIf
    Return actorName
EndFunction

; Formats current milk capacity for the optional debug snapshot.
String Function EvaluateMilkMaid(Actor candidate)
    If !IsMMEMilkMaid(candidate)
        Return ""
    EndIf
    Float maximum = MME_Storage.getMilkMaximum(candidate)
    If maximum <= 0.0
        Return GetActorName(candidate) + ": invalid maximum"
    EndIf
    Float current = MME_Storage.getMilkCurrent(candidate)
    If current >= maximum
        Return GetActorName(candidate) + ": full (100% or above)"
    ElseIf current >= maximum * 0.5
        Return GetActorName(candidate) + ": 50% or above"
    EndIf
    Return GetActorName(candidate) + ": below 50%"
EndFunction

; Reports the player and nearby loaded Milk Maids; intended only for debugging.
Function ShowDebugCapacitySnapshot()
    Actor playerActor = Game.GetPlayer()
    String report = EvaluateMilkMaid(playerActor)
    Cell currentCell = playerActor.GetParentCell()
    If currentCell != None
        Int count = currentCell.GetNumRefs(43)
        Int i = 0
        While i < count
            Actor candidate = currentCell.GetNthRef(i, 43) as Actor
            If candidate != None && candidate != playerActor && candidate.Is3DLoaded() && playerActor.GetDistance(candidate) <= 2000.0
                String result = EvaluateMilkMaid(candidate)
                If result != ""
                    If report != ""
                        report = report + " | "
                    EndIf
                    report = report + result
                EndIf
            EndIf
            i += 1
        EndWhile
    EndIf
    If report == ""
        Debug.Notification(MMELocalization.Text("MME Alerts DEBUG - no evaluable Milk Maids nearby."))
    Else
        Debug.Notification(MMELocalization.Text("MME Alerts DEBUG - ") + report)
    EndIf
EndFunction

; Returns 0 for no crossing, 1 for crossing 50%, and 2 for crossing 100%.
; First observation establishes a baseline and never produces a reaction.
Int Function UpdateCapacityState(Actor candidate)
    If !IsMMEMilkMaid(candidate)
        StorageUtil.UnsetIntValue(candidate, StateKey)
        Return 0
    EndIf
    Float maximum = MME_Storage.getMilkMaximum(candidate)
    If maximum <= 0.0
        Return 0
    EndIf
    Float current = MME_Storage.getMilkCurrent(candidate)
    Int currentState = 0
    If current >= maximum
        currentState = 2
    ElseIf current >= maximum * 0.5
        currentState = 1
    EndIf
    Int previousState = StorageUtil.GetIntValue(candidate, StateKey, -1)
    StorageUtil.SetIntValue(candidate, StateKey, currentState)
    If previousState < 0
        Return 0
    ElseIf previousState < 2 && currentState == 2
        MMEPostMilking.RecordFull(candidate)
        Return 2
    ElseIf previousState == 0 && currentState == 1
        Return 1
    EndIf
    Return 0
EndFunction

; Evaluates one actor and queues a threshold reaction for the current scan.
Int Function ProcessActor(Actor candidate, Actor[] reactionActors, Int[] reactionKinds, Bool processLocalReactions = True)
    If candidate == None || !candidate.Is3DLoaded() || !IsMMEMilkMaid(candidate)
        Return 0
    EndIf
    Int crossing = UpdateCapacityState(candidate)
    If crossing == 0
        Return 0
    EndIf
    MMESkyrimNetVoiceControls.PlayFullnessSelfMilkAnimation(candidate, crossing)
    If crossing == 2
        QueueAutoSelfMilking(candidate)
    EndIf
    If !processLocalReactions
        Return crossing
    EndIf
    Int slot = reactionKinds.Find(0)
    If slot >= 0
        reactionActors[slot] = candidate
        reactionKinds[slot] = crossing
    EndIf
    If JsonUtil.GetIntValue(SettingsFile, "enableCapacityNotifications", 1) == 1
        If crossing == 2 && candidate != Game.GetPlayer()
            Debug.Notification(MMEAutoRelief.FullNotification(candidate))
        ElseIf crossing == 2
            Debug.Notification(MMEFlavorText.Text("capacity_full", GetActorName(candidate) + "'s tits are full! Watch out for those watermelons!", candidate, "actor", GetActorName(candidate)))
        Else
            Debug.Notification(MMEFlavorText.Text("capacity_half", GetActorName(candidate) + "'s tits are half-full! Walking normally is optional.", candidate, "actor", GetActorName(candidate)))
        EndIf
    EndIf
    Return crossing
EndFunction

; Scans the current cell and selects one highest-priority capacity sound.
Function ScanNearbyMilkMaids(Bool publishSkyrimNet = False, Bool processReactions = True, Bool runRapidThought = False, Bool processArousalEffects = False)
    ; publishSkyrimNet is a retired compatibility argument; never publishes AI state.
    ; Phase 1: scan the player and current cell once for gameplay consumers. Only
    ; loaded actors inside NearbyRange are considered; MME membership is checked
    ; again by ProcessActor/Skyrim.Net helpers before publication.
    Actor[] reactionActors = new Actor[128]
    Int[] reactionKinds = new Int[128]
    Actor[] nearbyActors = MMEExtensionsNative.GetNearbyActors(NearbyRange)
    MMETentacleTiers.Observe(nearbyActors)
    MMEMilkLeakAPI.Observe(nearbyActors)
    MMEArmorFamiliarity.Observe(nearbyActors)
    MMEActorPromptState.Observe(nearbyActors)
    If processReactions
        MMEFullnessState.Observe(nearbyActors)
    EndIf
    If processArousalEffects
        MMEArousalEffects.ProcessNearbyActors(nearbyActors)
    EndIf
    If runRapidThought
        MMEThoughts.RunFastDebug(nearbyActors)
    EndIf
    If nearbyActors.Length == 0
        MMELog.Diagnostic("[MME Extensions Native Scan] scanner returned no actors; capacity scan skipped")
        If JsonUtil.GetIntValue(SettingsFile, "enableNativeScanDiagnostic", 0) == 1
            Debug.Notification(MMELocalization.Text("Native Scan failed: no actors returned"))
        EndIf
        Return
    EndIf
    ; Thought-only deadlines exit after the shared pipeline consumes the native
    ; result; capacity/status enumeration remains reserved for its own deadlines.
    If !processReactions
        Return
    EndIf

    ; Retired after native/Papyrus parity testing passed:
    ; Cell.GetNumRefs(43) + Cell.GetNthRef() enumeration previously ran here.
    ; MME validation and all capacity behavior remain in ProcessActor below.
    ; Phase 2: gameplay capacity crossings only. AI state is prompt-rendered.
    Actor halfFullNarrationActor = None
    Actor fullNarrationActor = None
    Int i = 0
    While i < nearbyActors.Length
        Actor candidate = nearbyActors[i]
        If processReactions
            Int crossing = ProcessActor(candidate, reactionActors, reactionKinds, processReactions)
            If crossing == 2 && fullNarrationActor == None
                fullNarrationActor = candidate
            ElseIf crossing == 1 && halfFullNarrationActor == None
                halfFullNarrationActor = candidate
            EndIf
        EndIf
        ; Configurable stripping piggybacks on the shared scan but is player-only
        ; for now. NPCs keep MME's original stripping until a later version.
        If processReactions && candidate == Game.GetPlayer() && MMEArmorScript.IsConfigurableArmorStrippingEnabled()
            MMEArmorScript.EvaluateArmorStrippingForActor(candidate, MME_Storage.getMilkCurrent(candidate), "poll")
        EndIf
        i += 1
    EndWhile
    If fullNarrationActor != None
        MMEAlertsSkyrimNet.NarrateMilkFull(fullNarrationActor)
    EndIf
    If halfFullNarrationActor != None
        MMEAlertsSkyrimNet.NarrateMilkHalfFull(halfFullNarrationActor)
    EndIf
    If JsonUtil.GetIntValue(SettingsFile, "enableNativeScanDiagnostic", 0) == 1
        Debug.Notification(MMELocalization.Text("Native Scan active: ") + nearbyActors.Length + MMELocalization.Text(" nearby actors"))
    EndIf

    ; Phase 3: play reactions after enumeration. Delaying animation work until
    ; the scan ends avoids actor-state mutations while iterating references.
    ; One sound per scan. A full crossing has priority over a half crossing.
    Actor soundActor = None
    Int soundKind = 0
    Int j = 0
    While j < reactionKinds.Length
        If reactionKinds[j] > soundKind
            soundKind = reactionKinds[j]
            soundActor = reactionActors[j]
        EndIf
        j += 1
    EndWhile
    If soundActor != None && JsonUtil.GetIntValue(SettingsFile, "enableCapacityReactions", 1) == 1
        PlayCapacityReaction(soundActor, soundKind)
    EndIf
EndFunction

; Converts MME capacity into compact scene-context prose for SkyrimNet.
String Function EvaluateMilkMaidFlavor(Actor candidate)
    If !IsMMEMilkMaid(candidate)
        Return ""
    EndIf
    Float maximum = MME_Storage.getMilkMaximum(candidate)
    If maximum <= 0.0
        Return ""
    EndIf
    Float current = MME_Storage.getMilkCurrent(candidate)
    Int milkState = 0
    If current >= maximum
        milkState = 2
    ElseIf current >= maximum * 0.5
        milkState = 1
    EndIf
    Return MMEAlertsSkyrimNet.BuildMilkStatus(candidate, milkState)
EndFunction

; Plays Medium/Hot capacity pools; sound records must exist in MMEAlert.esp.
Function PlayCapacityReaction(Actor sourceActor, Int crossing)
    If JsonUtil.GetIntValue(SettingsFile, "enableReactionSounds", 1) != 1 || JsonUtil.GetIntValue(SettingsFile, "enableFullnessMoans", 1) != 1
        Return
    EndIf
    Int localFormID = 0x000855 ; Medium SOUN marker
    If crossing == 2
        localFormID = 0x000856 ; Hot SOUN marker
    EndIf
    localFormID = MMEReactionSounds.GetMarkerFormID(sourceActor, localFormID)
    Sound reaction = Game.GetFormFromFile(localFormID, "MMEAlert.esp") as Sound
    If reaction == None
        MMELog.Alarm("[MMEAlert] capacity sound marker did not resolve: " + localFormID)
        Return
    EndIf
    Int instance = reaction.Play(sourceActor)
    If instance > 0
        Sound.SetInstanceVolume(instance, JsonUtil.GetFloatValue(SettingsFile, "reactionSoundVolume", 100.0) / 100.0)
    Else
        MMELog.Diagnostic("[MMEAlert] capacity Sound.Play returned " + instance)
    EndIf
EndFunction

; One player-only sound instance; no actor scans or additional update registration.
Bool Function IsMovementSlapEnabled()
    Return IsExtensionsEnabled() && JsonUtil.GetIntValue(SettingsFile, "enableMovementSlap", 1) == 1 && JsonUtil.GetIntValue(SettingsFile, "enableReactionSounds", 1) == 1
EndFunction

String Function GetMovementSlapBlockReason()
    If !IsMovementSlapEnabled()
        Return "sound setting disabled"
    EndIf
    If JsonUtil.GetFloatValue(SettingsFile, "reactionSoundVolume", 100.0) <= 0.0
        Return "muted"
    EndIf
    If Utility.IsInMenuMode() || !Game.IsMovementControlsEnabled()
        Return "player not moving on foot or controls/menu blocked"
    EndIf
    If MovementSlapPlayer == None || MovementSlapMilkController == None
        Return "player or MME unavailable"
    EndIf
    If !MMEArmorScript.IsValidMilkMaid(MovementSlapPlayer, MovementSlapMilkController)
        Return "player is not a valid Milk Maid"
    EndIf
    ; Verified against original MME_Storage: these are its authoritative keys.
    ; Read directly on this hot path because the original getters emit an
    ; unconditional trace. Preserve its one-time maximum upgrade initializer.
    If !StorageUtil.HasFloatValue(MovementSlapPlayer, "MME.MilkMaid.MilkMaximum")
        MME_Storage.getMilkMaximum(MovementSlapPlayer)
    EndIf
    Float maximum = StorageUtil.GetFloatValue(MovementSlapPlayer, "MME.MilkMaid.MilkMaximum", 0.0)
    Float current = StorageUtil.GetFloatValue(MovementSlapPlayer, "MME.MilkMaid.MilkCount", 0.0)
    If maximum <= 0.0
        Return "milk capacity unavailable"
    EndIf
    If IsDhlpSuspended() || MMEAnimationSafety.GetOwner(MovementSlapPlayer) != "" || MMEAnimationSafety.IsMMEMilking(MovementSlapPlayer, MovementSlapMilkController)
        Return "player animation or milking owns actor"
    EndIf
    If MovementSlapMilkController.SexLab != None && MovementSlapMilkController.SexLab.IsActorActive(MovementSlapPlayer)
        Return "SexLab scene active"
    EndIf
    If MMEOStimIntegration.IsActorInScene(MovementSlapPlayer)
        Return "OStim scene active"
    EndIf
    Return ""
EndFunction

Function UpdateMovementSlap()
    MMEMovementSoundPlayback.Update()
    If MovementSlapUpdating
        Return
    EndIf
    MovementSlapUpdating = True
    String reason = GetMovementSlapBlockReason()
    If reason != MovementSlapLastBlockReason
        MMELog.MasterDiagnostic("[MME Extensions Movement Slap] eligibility changed | actor=PLAYER | reason=" + reason)
        MovementSlapLastBlockReason = reason
    EndIf
    If reason != ""
        StopMovementSlap(reason)
        MovementSlapUpdating = False
        Return
    EndIf
    Float currentMilk = StorageUtil.GetFloatValue(MovementSlapPlayer, "MME.MilkMaid.MilkCount", 0.0)
    Float maximumMilk = StorageUtil.GetFloatValue(MovementSlapPlayer, "MME.MilkMaid.MilkMaximum", 0.0)
    Int baseRoute = MMEMovementSounds.BaseRoute(currentMilk, maximumMilk)
    MMEMovementSounds.Configure(MovementSlapPlayer, baseRoute, False)
    Int instance = MMEExtensionsNative.GetMovementAudioInstance(MovementSlapPlayer)
    Bool started = instance >= 0 && instance != MovementSlapInstance
    MovementSlapInstance = instance
    MovementSlapSession = MMEExtensionsNative.GetMovementSlapSession()
    If started
        TryMovementSlapNotification()
    EndIf
    MovementSlapUpdating = False
EndFunction

Function StopMovementSlap(String reason)
    MMEExtensionsNative.RemoveMovementAudio(Game.GetPlayer())
    MovementSlapGeneration += 1
    Int instance = MovementSlapInstance
    MovementSlapInstance = -1
    If instance >= 0 && MovementSlapSession == MMEExtensionsNative.GetMovementSlapSession()
        Sound.StopInstance(instance)
        MMELog.MasterDiagnostic("[MME Extensions Movement Slap] stop | actor=PLAYER | reason=" + reason)
    EndIf
EndFunction

Event OnMovementSlapPause(String eventName, String menuName, Float unusedValue, Form sender)
    StopMovementSlap("menu opened: " + menuName)
    MMEMovementSoundPlayback.StopAll("menu opened: " + menuName)
EndEvent

Function ResetMovementSlapAfterLoad()
    MMEFullnessState.Reset()
    MMEFullnessState.RefreshNearby()
    RegisterForModEvent("MMEExtensions_MovementAudioTrace", "OnMovementAudioTrace")
    RegisterForModEvent("MMEExtensions_MovementAudioAlarm", "OnMovementAudioAlarm")
    MMEMovementSounds.Invalidate()
    ; Audio handles are session-local. Skyrim clears audio on load; never stop
    ; a saved numeric handle that may now belong to an unrelated sound.
    StopMovementSlap("load callback")
    MMEMovementSoundPlayback.Reset("load callback")
    MovementSlapSession = MMEExtensionsNative.GetMovementSlapSession()
    MovementSlapUpdating = False
    MovementSlapAlarmActive = False
    MovementSlapNotificationAlarmActive = False
    MovementSlapLastBlockReason = "<not checked>"
    MovementSlapPlayer = Game.GetPlayer()
    MovementSlapMilkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    MovementSlapSound = None
    MovementSoundChoice = -1
    MovementSoundRoute = -1
    MMELog.MasterDiagnostic("[MME Extensions Movement Slap] reset session handles after load | actor=PLAYER")
EndFunction

; Called only after a new eligible loop starts, never on each movement tick.
; The player-scoped StorageUtil timestamp survives loads. Cooldown and toggle
; affect HUD flavor only and never stop, delay or gate the sound loop.
Function TryMovementSlapNotification()
    Float milkMaximum = StorageUtil.GetFloatValue(MovementSlapPlayer, "MME.MilkMaid.MilkMaximum", 0.0)
    If milkMaximum <= 0.0 || StorageUtil.GetFloatValue(MovementSlapPlayer, "MME.MilkMaid.MilkCount", 0.0) <= milkMaximum * 0.5
        Return
    EndIf

    Int generation = MovementSlapGeneration
    Int instance = MovementSlapInstance
    MMELog.MasterDiagnostic("[MME Extensions Movement Slap] notification entry | actor=PLAYER | instance=" + instance)
    If JsonUtil.GetIntValue(SettingsFile, "enableMovementSlapNotifications", 1) != 1
        MMELog.MasterDiagnostic("[MME Extensions Movement Slap] notification skipped | actor=PLAYER | reason=notification toggle disabled")
        Return
    EndIf
    If MovementSlapPlayer == None || instance < 0
        MMELog.MasterDiagnostic("[MME Extensions Movement Slap] notification skipped | actor=PLAYER | reason=no owned playback")
        Return
    EndIf
    Float hours = JsonUtil.GetFloatValue(SettingsFile, "movementSlapNotificationCooldownHours", 8.0)
    If hours < 0.0
        hours = 0.0
    ElseIf hours > 48.0
        hours = 48.0
    EndIf
    Float now = Utility.GetCurrentGameTime()
    String cooldownKey = "MMEExtensions.MovementSlap.LastNotificationGameTime"
    Float last = StorageUtil.GetFloatValue(MovementSlapPlayer, cooldownKey, -1.0)
    Float remaining = hours - ((now - last) * 24.0)
    If hours > 0.0 && last >= 0.0 && now >= last && remaining > 0.0
        MMELog.MasterDiagnostic("[MME Extensions Movement Slap] notification skipped | actor=PLAYER | reason=cooldown active | remaining game hours=" + remaining)
        Return
    EndIf
    String configFile = "/MMEAlerts/BreastBounceNotifications"
    String notificationText = ""
    If MMENarrationOverrides.FileAvailable(configFile)
        String[] entries = MMENarrationOverrides.Pool(configFile, ".movement", MovementSlapPlayer)
        If entries.Length > 0
            notificationText = entries[Utility.RandomInt(0, entries.Length - 1)]
        EndIf
    EndIf
    If notificationText == ""
        If !MovementSlapNotificationAlarmActive
            MMELog.Alarm("[MME Extensions Movement Slap] notification failed | actor=PLAYER | reason=BreastBounceNotifications.json movement pool missing, malformed or empty")
            MovementSlapNotificationAlarmActive = True
        EndIf
        Return
    EndIf
    String blockReason = GetMovementSlapBlockReason()
    If generation != MovementSlapGeneration || instance != MovementSlapInstance || blockReason != ""
        MMELog.MasterDiagnostic("[MME Extensions Movement Slap] notification skipped | actor=PLAYER | reason=playback interrupted | eligibility=" + blockReason)
        Return
    EndIf
    ; Reserve this presentation before submitting the notification. Menu/load
    ; callbacks cannot cause another playback start to spend the same window.
    StorageUtil.SetFloatValue(MovementSlapPlayer, cooldownKey, now)
    Debug.Notification(notificationText)
    MovementSlapNotificationAlarmActive = False
    MMELog.MasterDiagnostic("[MME Extensions Movement Slap] notification shown | actor=PLAYER | eligible=True | cooldown game hours=" + hours + " | game day=" + now)
EndFunction

Event OnPromptLoreEdited(String eventName, String reply, Float numArg, Form sender)
    ; Editor completion is infrequent; resolve the current personal text again.
    MMEActorPromptState.Initialize()
EndEvent

Event OnMovementAudioTrace(String eventName, String detail, Float unused, Form sender)
    MMELog.MasterDiagnostic("[MME Movement Native] " + detail)
EndEvent

Event OnMovementAudioAlarm(String eventName, String detail, Float unused, Form sender)
    MMELog.Alarm("[MME Movement Native] " + detail)
EndEvent

Event OnMimicCellReady(String eventName, String unused, Float value, Form sender)
    MMEDungeonTrapEquipment.Recover()
    MMEMimicPlacement.Scan(sender as Cell)
EndEvent

Function RegisterDeveloperChestEvent()
    UnregisterForModEvent("MMEExtensions_MimicCellReady")
    RegisterForModEvent("MMEExtensions_MimicCellReady", "OnMimicCellReady")
    MMEMimicPlacement.Scan(Game.GetPlayer().GetParentCell())
    UnregisterForModEvent("MMEExtensions_DevMimicChestOpened")
    RegisterForModEvent("MMEExtensions_DevMimicChestOpened", "OnDeveloperMimicChestOpened")
    MMEDevQuickStart.ReportMimicReadiness()
EndFunction

Event OnDeveloperMimicChestOpened(String eventName, String identity, Float unused, Form sender)
    MMEDevQuickStart.HandleMimicTest(sender as Actor, identity)
EndEvent
