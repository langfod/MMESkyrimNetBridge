Scriptname MMEArmorScript Hidden

; ---------------------------------------------------------------------------
; Player post-drink Armor Stripping Check
; ---------------------------------------------------------------------------
; The first half of this file mirrors only MME's capacity-related slot-32 strip
; decision after an Extensions-managed drink. It does not run MilkCycle because
; MilkCycle also changes production, progression, effects, and arousal. The
; second half is an independent per-equip reaction/classification pipeline.

; Records the post-drink value before MME's storage API can clamp it. Rapid
; drinks share one debounce window, so retain the highest attempt until the
; delayed pass consumes it. The overflow bit is diagnostic only: it records
; whether the attempt exceeded MME capacity without mutating MME state.
Function MarkPlayerDrinkAttempt(Actor target, Float attemptedMilk, Bool attemptedOverflow) Global
    If target == Game.GetPlayer()
        Float pendingAttempt = StorageUtil.GetFloatValue(target, "MMEExtensions.ArmorCheck.AttemptedMilk", attemptedMilk)
        If !StorageUtil.HasFloatValue(target, "MMEExtensions.ArmorCheck.AttemptedMilk") || attemptedMilk > pendingAttempt
            StorageUtil.SetFloatValue(target, "MMEExtensions.ArmorCheck.AttemptedMilk", attemptedMilk)
        EndIf
        If attemptedOverflow
            StorageUtil.SetIntValue(target, "MMEExtensions.PostDrinkOverflow.Pending", 1)
        EndIf
        Report(False, "drink attempt retained | attemptedMilk=" + attemptedMilk + " | overflowAttempt=" + attemptedOverflow)
    EndIf
EndFunction

Bool Function HasPendingPlayerOverflow(Actor target) Global
    Return target == Game.GetPlayer() && StorageUtil.GetIntValue(target, "MMEExtensions.PostDrinkOverflow.Pending", 0) == 1
EndFunction

Bool Function HasPendingPlayerDrinkAttempt(Actor target) Global
    Return target == Game.GetPlayer() && StorageUtil.HasFloatValue(target, "MMEExtensions.ArmorCheck.AttemptedMilk")
EndFunction

Function ClearPendingPlayerDrinkAttempt(Actor target) Global
    If target == Game.GetPlayer()
        StorageUtil.UnsetFloatValue(target, "MMEExtensions.ArmorCheck.AttemptedMilk")
        StorageUtil.UnsetIntValue(target, "MMEExtensions.PostDrinkOverflow.Pending")
    EndIf
EndFunction

; Cancels both halves of the deferred transaction. Controller shutdown uses
; this so a disabled/re-enabled extension cannot consume an old drink attempt.
Function CancelPlayerArmorCheck(Actor target) Global
    If target == Game.GetPlayer()
        StorageUtil.UnsetIntValue(target, "MMEExtensions.ArmorCheck.Generation")
        ClearPendingPlayerDrinkAttempt(target)
    EndIf
EndFunction

; Queues the debounced player post-drink pass after a real milk gain or an
; attempted overflow. This function is non-latent: it only bumps a token and
; asks the controller quest to schedule its own single update.
Function SchedulePlayerArmorCheck(Actor target) Global
    ; Phase 1: only player drinks own this delayed strip path. NPC drinks use
    ; MME's normal actor processing and must not share the player's debounce key.
    If target != Game.GetPlayer()
        Return
    EndIf
    Bool diagnostic = GetDiagnostic()
    MMEAlertsController controller = Game.GetFormFromFile(0x000800, "MMEAlert.esp") as MMEAlertsController
    If controller == None
        Report(diagnostic, "PLAYER armor check skipped: controller unavailable")
        ClearPendingPlayerDrinkAttempt(target)
        Return
    EndIf
    ; Phase 2: bump a persistent generation before arming the controller timer.
    ; Multiple drinks collapse to the latest deadline; the token proves there is
    ; still real work when a stale/duplicate OnUpdate callback eventually fires.
    If StorageUtil.GetIntValue(target, "MMEExtensions.ArmorCheck.Generation", 0) > 0
        Report(diagnostic, "PLAYER armor check superseded by newer drink")
    EndIf
    StorageUtil.SetIntValue(target, "MMEExtensions.ArmorCheck.Generation", StorageUtil.GetIntValue(target, "MMEExtensions.ArmorCheck.Generation", 0) + 1)
    controller.RequestPlayerArmorCheck()
    Report(diagnostic, "queued | generation=" + StorageUtil.GetIntValue(target, "MMEExtensions.ArmorCheck.Generation", 0))
EndFunction

; Runs the deferred check using only the current live state.
Function CheckPlayerArmorNow(Actor target) Global
    ; Phase 1: consume exactly one queued request and its attempted-overflow bit.
    ; Clear both before further work so every early exit remains one-shot.
    If target != Game.GetPlayer()
        Return
    EndIf
    Bool diagnostic = GetDiagnostic()
    If StorageUtil.GetIntValue(target, "MMEExtensions.ArmorCheck.Generation", 0) <= 0
        Report(diagnostic, "timer fired but request token was missing")
        ClearPendingPlayerDrinkAttempt(target)
        Return
    EndIf
    StorageUtil.SetIntValue(target, "MMEExtensions.ArmorCheck.Generation", 0)
    Bool attemptedOverflow = HasPendingPlayerOverflow(target)
    Float attemptedMilk = StorageUtil.GetFloatValue(target, "MMEExtensions.ArmorCheck.AttemptedMilk", MME_Storage.getMilkCurrent(target))
    ClearPendingPlayerDrinkAttempt(target)
    Report(False, "running | actor=PLAYER | storedMilk=" + MME_Storage.getMilkCurrent(target) + " | attemptedMilk=" + attemptedMilk + " | overflowAttempt=" + attemptedOverflow)

    ; Phase 2: the configurable stripping feature owns the player strip decision.
    ; This delayed pass observes stored and attempted milk only; it never writes
    ; MME's MilkCurrent. MME's own MilkCycle owns any overflow/leak math.
    If !IsConfigurableArmorStrippingEnabled()
        Report(diagnostic, "decision=BLOCKED | configurable armor stripping is disabled")
        Return
    EndIf

    ; Phase 3: reuse the same strip path as the capacity polling loop. The
    ; effective value is the higher of stored and attempted milk so an
    ; MME-clamped write still triggers the correct threshold decision.
    Float storedMilk = MME_Storage.getMilkCurrent(target)
    Float effectiveMilk = storedMilk
    If attemptedMilk > effectiveMilk
        effectiveMilk = attemptedMilk
    EndIf
    EvaluateArmorStrippingForActor(target, effectiveMilk, "drink")
EndFunction

; True when the configurable armor-stripping feature replaces MME's original
; slot-32 stripping. The same toggle drives ApplyArmorStrippingMasterToggle.
Bool Function IsConfigurableArmorStrippingEnabled() Global
    Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableExtensionsArmorStripping", 1) == 1
EndFunction

; Temporary workaround: when enabled, the configurable strip path ignores MME
; armor protection classification and strips slot 32 whenever the fullness
; threshold says strip. Framework safety (DD, SexLab no-strip) still applies.
Bool Function IsStripAllArmorEnabled() Global
    Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableStripAllArmor", 0) == 1
EndFunction

; Reusable configurable strip path shared by the delayed post-drink check and
; the capacity polling loop. Observes milk only; never writes MME milk state.
Bool Function EvaluateArmorStrippingForActor(Actor target, Float effectiveMilk, String sourceLabel) Global
    If target != Game.GetPlayer() || !MMEAlertsController.IsExtensionsEnabled() || !IsConfigurableArmorStrippingEnabled()
        Return False
    EndIf
    Bool diagnostic = GetDiagnostic()
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None
        MMELog.Alarm("[MMEAlert Armor Stripping] MME controller unavailable; cannot evaluate stripping")
        Return False
    EndIf
    If !IsValidMilkMaid(target, milkController)
        ReportArmorStrip(diagnostic, sourceLabel + " decision=BLOCKED | actor is not a valid Milk Maid")
        Return False
    EndIf

    Int bodyMask = Armor.GetMaskForSlot(32)
    Armor slotArmor = target.GetWornForm(bodyMask) as Armor
    If slotArmor == None
        ReportArmorStrip(diagnostic, sourceLabel + " slot=32 | armor=<none> | decision=BLOCKED")
        Return False
    EndIf
    If MMETimedArmorLock.IsLocked(target) && MMETimedArmorLock.GetLockedArmor(target) == slotArmor
        ReportArmorStrip(diagnostic, sourceLabel + " decision=BLOCKED | protection=active timed armor bond")
        MMELog.MasterDiagnostic("[MME Extensions Timed Armor] armor stripping bypassed | actor=" + GetActorName(target) + " | armor=" + GetArmorName(slotArmor))
        Return False
    EndIf
    Int armorCategory = GetArmorStripCategory(slotArmor)
    String armorKind = GetArmorStripCategoryLabel(armorCategory)
    ReportArmorStrip(diagnostic, sourceLabel + " slot=32 | armor=" + GetArmorName(slotArmor) + " | type=" + armorKind)
    If !IsArmorStripCategoryEnabled(armorCategory)
        ReportArmorStrip(diagnostic, sourceLabel + " type=" + armorKind + " | decision=BLOCKED | category toggle disabled")
        Return False
    EndIf
    String protectionReason = ""
    Bool refitProtectionBypassed = False
    If IsStripAllArmorEnabled()
        ; Temporary override: bypass MME armor protection classification. The
        ; reason is still resolved so diagnostics can prove what was ignored.
        String bypassedProtection = GetMMEArmorProtectionReason(milkController, slotArmor, sourceLabel, target)
        If bypassedProtection != "" && diagnostic
            MMELog.Diagnostic("[MMEAlert Armor Stripping] " + sourceLabel + " override=Strip All Armor | actor=" + GetActorName(target) + " | armor=" + GetArmorName(slotArmor) + " | formID=" + slotArmor.GetFormID() + " | MME protection ignored=" + bypassedProtection)
        EndIf
    ElseIf MMEMilkingEquipmentRefit.ShouldBypassMilkingEquipmentProtection(target, slotArmor, milkController)
        ; A player whose personal Maid Level outgrew ordinary registered
        ; MilkingEquipment or unlocked class-4 Dwemer Armor temporarily follows
        ; normal fullness thresholds. Timed locks were rejected above; DD and
        ; SexLab protections remain authoritative below.
        refitProtectionBypassed = True
        MMELog.MasterDiagnostic("[MME Extensions Milking Refit] stripping uses ordinary " + armorKind + " rules | armor=" + GetArmorName(slotArmor) + " | source=" + sourceLabel)
    Else
        protectionReason = GetMMEArmorProtectionReason(milkController, slotArmor, sourceLabel, target)
    EndIf
    If protectionReason != ""
        ReportArmorStrip(diagnostic, sourceLabel + " decision=BLOCKED | protection=" + protectionReason)
        If diagnostic
            MMELog.Diagnostic("[MMEAlert Armor Stripping] " + sourceLabel + " actor=" + GetActorName(target) + " | armor=" + GetArmorName(slotArmor) + " | formID=" + slotArmor.GetFormID() + " | protection=" + protectionReason)
        EndIf
        Return False
    EndIf
    If MMEAlertsController.IsDeviousDevicesAvailable() && milkController.DDi != None && milkController.DDi.IsMilkingBlocked_Suit(target)
        ReportArmorStrip(diagnostic, sourceLabel + " decision=BLOCKED | protection=DD/special armor")
        Return False
    EndIf
    If !IsStripSafeByFramework(milkController, slotArmor)
        ReportArmorStrip(diagnostic, sourceLabel + " decision=BLOCKED | protection=SexLab no-strip")
        Return False
    EndIf

    Float threshold = GetArmorThresholdForCategory(armorCategory)
    ; Thresholds are fullness percentages (0-100). Category toggles forbid a
    ; type independently; 100 means strip at full, and fullness can legitimately exceed
    ; 100% when MME stores more milk than the current maximum.
    Float maximum = MME_Storage.getMilkMaximum(target)
    If maximum <= 0.0
        ReportArmorStrip(diagnostic, sourceLabel + " decision=BLOCKED | milk maximum unavailable")
        Return False
    EndIf
    Float fullnessPct = (effectiveMilk / maximum) * 100.0
    Float flatThreshold = GetFlatMilkThresholdForCategory(armorCategory)
    Bool fullnessPassed = fullnessPct >= threshold
    Bool flatPassed = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableFlatMilkStripping", 0) == 1 && effectiveMilk > flatThreshold
    ReportArmorStrip(diagnostic, sourceLabel + " actor=PLAYER | category=" + armorKind + " | milk=" + effectiveMilk + " | flatThreshold=" + flatThreshold + " | flatPassed=" + flatPassed + " | fullnessPassed=" + fullnessPassed)
    If !fullnessPassed && !flatPassed
        ReportArmorStrip(diagnostic, sourceLabel + " type=" + armorKind + " | fullness=" + fullnessPct + "% | threshold=" + threshold + "% | decision=KEEP")
        Return False
    EndIf
    If flatPassed && !fullnessPassed
        sourceLabel += " (flat milk > " + flatThreshold + ")"
    EndIf

    ; Strip, then verify Skyrim actually changed slot 32. A successful Papyrus
    ; call is not proof: quests or equipment systems may re-equip immediately.
    ReportArmorStrip(diagnostic, sourceLabel + " type=" + armorKind + " | fullness=" + fullnessPct + "% | threshold=" + threshold + "% | decision=STRIP")
    target.UnequipItem(slotArmor)
    If target.GetWornForm(bodyMask) == slotArmor
        ReportArmorStrip(diagnostic, sourceLabel + " result=BLOCKED | engine retained " + armorKind)
        Return False
    EndIf
    ReportArmorStrip(diagnostic, sourceLabel + " result=STRIPPED | " + armorKind + " | fullness=" + fullnessPct + "% | percentThreshold=" + threshold + "% | flatPassed=" + flatPassed)
    ; Only a verified removal may trigger the optional post-strip reactions.
    HandleSuccessfulArmorStrip(target, slotArmor, fullnessPct, threshold, sourceLabel, refitProtectionBypassed)
    Return True
EndFunction

; Dispatches the optional post-strip reactions once the shared evaluator has
; verified that the armor actually left slot 32. Reachable from every route
; (drink/equip/poll) through the one shared evaluator.
Function HandleSuccessfulArmorStrip(Actor wearer, Armor strippedArmor, Float fullnessPct, Float thresholdPct, String sourceLabel, Bool refitRemoval = False) Global
    If refitRemoval
        ; The refit service owns the one actionable HUD message. Avoid stacking
        ; it with the generic capacity notification for the same removal.
        MMEMilkingEquipmentRefit.HandleSuccessfulRemoval(wearer, strippedArmor)
    Else
        HandleArmorStripNotification(wearer, strippedArmor)
    EndIf
    PlayArmorStripMoan(wearer)
    MMEAlertsSkyrimNet.NarrateArmorStrip(wearer, strippedArmor, sourceLabel, fullnessPct, thresholdPct)
EndFunction

; Normal gameplay notification, independent of diagnostics and Skyrim.Net.
Function HandleArmorStripNotification(Actor wearer, Armor strippedArmor) Global
    Bool diagnostic = GetArmorStripNotificationDiagnostic()
    String armorName = ""
    If strippedArmor != None
        armorName = strippedArmor.GetName()
    EndIf
    If armorName == ""
        armorName = "armor"
    EndIf
    ReportArmorStripReaction(diagnostic, "[MME Extensions Armor Strip Notification]", "Armor Strip Notification: trigger | " + armorName)
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableArmorStripNotification", 1) != 1
        ReportArmorStripReaction(diagnostic, "[MME Extensions Armor Strip Notification]", "Armor Strip Notification: skipped - feature disabled")
        Return
    EndIf
    Debug.Notification(MMEFlavorText.Text("armor_strip", "Your " + armorName + " flies off! Your tits exceeded its rated capacity!", wearer, "armorName", armorName))
    ReportArmorStripReaction(diagnostic, "[MME Extensions Armor Strip Notification]", "Armor Strip Notification: SHOWN | " + armorName)
EndFunction

; Strong reaction moan after a verified strip. Reuses the HOT pool and the
; shared reaction-sounds switch and volume.
Int Function PlayArmorStripMoan(Actor wearer) Global
    Bool diagnostic = GetArmorStripMoanDiagnostic()
    ReportArmorStripReaction(diagnostic, "[MME Extensions Armor Strip Moan]", "Armor Strip Moan: trigger detected")
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableArmorStripMoan", 1) != 1
        ReportArmorStripReaction(diagnostic, "[MME Extensions Armor Strip Moan]", "Armor Strip Moan: skipped - feature disabled")
        Return 0
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableReactionSounds", 1) != 1
        ReportArmorStripReaction(diagnostic, "[MME Extensions Armor Strip Moan]", "Armor Strip Moan: skipped - global sounds disabled")
        Return 0
    EndIf
    If wearer == None || wearer.IsDead() || wearer.IsDisabled() || !wearer.Is3DLoaded()
        ReportArmorStripReaction(diagnostic, "[MME Extensions Armor Strip Moan]", "Armor Strip Moan: failed - actor unavailable")
        Return -1
    EndIf
    Sound reaction = MMEReactionSounds.Resolve(wearer, 0x000856)
    If reaction == None
        ReportArmorStripReaction(diagnostic, "[MME Extensions Armor Strip Moan]", "Armor Strip Moan: failed - HOT sound unresolved")
        Return -1
    EndIf
    Int instance = reaction.Play(wearer)
    If instance > 0
        Sound.SetInstanceVolume(instance, JsonUtil.GetFloatValue("/MMEAlerts/Settings", "reactionSoundVolume", 100.0) / 100.0)
        ReportArmorStripReaction(diagnostic, "[MME Extensions Armor Strip Moan]", "Armor Strip Moan: PLAYED | instance=" + instance)
        Return 1
    EndIf
    ReportArmorStripReaction(diagnostic, "[MME Extensions Armor Strip Moan]", "Armor Strip Moan: failed - Sound.Play returned " + instance)
    Return -1
EndFunction

Bool Function GetArmorStripNotificationDiagnostic() Global
    Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableArmorStripNotificationDiagnostic", 0) == 1
EndFunction

Bool Function GetArmorStripMoanDiagnostic() Global
    Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableArmorStripMoanDiagnostic", 0) == 1
EndFunction

; Reaction diagnostics emit a matching log line plus a HUD notification only
; while the dedicated diagnostic toggle is enabled. Never affects gameplay.
Function ReportArmorStripReaction(Bool diagnostic, String logChannel, String reportText) Global
    If !diagnostic
        Return
    EndIf
    MMELog.Diagnostic(logChannel + " | " + reportText)
    Debug.Notification(reportText)
EndFunction

; Gated strip reporter. Both the log line and the HUD notification respect the
; single Armor Stripping diagnostic toggle so the polling route stays quiet
; when diagnostics are disabled.
Function ReportArmorStrip(Bool showNotification, String reportText) Global
    If !showNotification
        Return
    EndIf
    MMELog.Diagnostic("[MMEAlert Armor Stripping] " + reportText)
    Debug.Notification(MMELocalization.Text("Armor Stripping: ") + reportText)
EndFunction

; Applies the override master toggle without destroying MME's own setting.
; While the override is owned, MME stripping is forced off; when ownership ends
; the previously saved MME ArmorStrippingDisabled state is restored once.
Function ApplyArmorStrippingMasterToggle() Global
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None
        Return
    EndIf
    String ownershipKey = "MMEExtensions.ArmorStripping.Overriding"
    String savedStateKey = "MMEExtensions.ArmorStripping.SavedMMEState"
    Bool extensionsEnabled = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMMEExtensions", 1) == 1
    Bool overrideActive = extensionsEnabled && IsConfigurableArmorStrippingEnabled()
    Bool currentlyOwned = StorageUtil.GetIntValue(None, ownershipKey, 0) == 1
    If overrideActive
        If !currentlyOwned
            ; Take ownership exactly once: remember MME's live setting before
            ; forcing it off. Reloads and re-inits never overwrite the snapshot.
            StorageUtil.SetIntValue(None, savedStateKey, milkController.ArmorStrippingDisabled as Int)
            StorageUtil.SetIntValue(None, ownershipKey, 1)
        EndIf
        milkController.ArmorStrippingDisabled = True
    ElseIf currentlyOwned
        ; Release ownership and restore MME's previous stripping state.
        milkController.ArmorStrippingDisabled = StorageUtil.GetIntValue(None, savedStateKey, 0) == 1
        StorageUtil.UnsetIntValue(None, ownershipKey)
        StorageUtil.UnsetIntValue(None, savedStateKey)
    EndIf
EndFunction

; Classifies slot-32 armor and returns the active fullness-percentage
; threshold. When the configurable stripping feature is enabled the MCM sliders
; supply the values; otherwise MME's fixed thresholds apply.
Float Function GetArmorThreshold(Armor slotArmor) Global
    If slotArmor == None
        Return 0.0
    EndIf
    Return GetArmorThresholdForCategory(GetArmorStripCategory(slotArmor))
EndFunction

; 1=clothing/fallback, 2=light, 3=heavy. Heavy wins if a malformed armor carries
; both standard Skyrim keywords; untyped slot-32 outfits preserve the historic
; clothing fallback.
Int Function GetArmorStripCategory(Armor slotArmor) Global
    If slotArmor == None
        Return 1
    EndIf
    If slotArmor.HasKeyword(Game.GetFormFromFile(0x6BBD2, "Skyrim.esm") as Keyword)
        Return 3
    ElseIf slotArmor.HasKeyword(Game.GetFormFromFile(0x6BBD3, "Skyrim.esm") as Keyword)
        Return 2
    EndIf
    Return 1
EndFunction

String Function GetArmorStripCategoryLabel(Int armorCategory) Global
    If armorCategory == 3
        Return "heavy armor"
    ElseIf armorCategory == 2
        Return "light armor"
    EndIf
    Return "clothes"
EndFunction

Bool Function IsArmorStripCategoryEnabled(Int armorCategory) Global
    String settingsFile = "/MMEAlerts/Settings"
    If armorCategory == 3
        Return JsonUtil.GetIntValue(settingsFile, "enableArmorStripHeavy", 1) == 1
    ElseIf armorCategory == 2
        Return JsonUtil.GetIntValue(settingsFile, "enableArmorStripLight", 1) == 1
    EndIf
    Return JsonUtil.GetIntValue(settingsFile, "enableArmorStripClothing", 1) == 1
EndFunction

Float Function GetArmorThresholdForCategory(Int armorCategory) Global
    String settingsFile = "/MMEAlerts/Settings"
    If JsonUtil.GetIntValue(settingsFile, "enableExtensionsArmorStripping", 1) == 1
        If armorCategory == 3
            Return JsonUtil.GetFloatValue(settingsFile, "armorStripHeavyPercent", 70.0)
        ElseIf armorCategory == 2
            Return JsonUtil.GetFloatValue(settingsFile, "armorStripLightPercent", 85.0)
        EndIf
        Return JsonUtil.GetFloatValue(settingsFile, "armorStripClothingPercent", 100.0)
    EndIf
    If armorCategory == 3
        Return 4.0
    ElseIf armorCategory == 2
        Return 8.0
    EndIf
    Return 12.0
EndFunction

; =============================================================================
; MME armor registries (source of truth)
; -----------------------------------------------------------------------------
; MME stores three display-name registries directly on MilkQUEST:
;   String[] MilkingEquipment
;   String[] BasicLivingArmor
;   String[] ParasiteLivingArmor
; Each array is created with 10 entries; unused slots hold "Empty". MME matches
; an equipped cuirass by Armor.GetName() against these arrays with .Find()
; (see MME source: 00_Core/Scripts/Source/MilkQUEST.psc, MME_CheckForSpriggan.psc,
; MilkAMPLAScr.psc, MilkAMPurgeScr.psc). MilkAMPLAScr.psc is the AM Parasite
; Living Armor spell: it adds/removes the worn armor's name in
; ParasiteLivingArmor directly.
; Extensions reads MME's live arrays (never a mirror) so AM registrations work
; automatically. Because cross-script access can surface None/garbage, every
; lookup also verifies the returned index: index >= 0 AND entries[index] equals
; the searched name. "Empty"/"empty"/blank/None always mean no match.
; =============================================================================
; Framework-neutral overflow gate: protects MME's milking/living/special armor.
Bool Function IsSpecialMMEArmor(MilkQUEST milkController, Armor slotArmor) Global
    ; User-added MilkingEquipment entries are protected just like MME's native
    ; armor.
    Return GetMMEArmorProtectionReason(milkController, slotArmor) != ""
EndFunction

; Returns a stable diagnostic reason for the first applicable MME protection.
; MME's arrays intentionally use display-name identity. Empty names and MME's
; "Empty" sentinel are never
; armor identities and must not match malformed or unused array entries.
; `source`/`wearer` are forensic labels only: they tag the Papyrus log with the
; caller path (drink/poll/equip) and the actor being evaluated, without
; changing the decision.
String Function GetMMEArmorProtectionReason(MilkQUEST milkController, Armor slotArmor, String source = "unknown", Actor wearer = None) Global
    Return ResolveArmorProtectionReason(milkController, slotArmor, source, wearer, True)
EndFunction

; Returns only protection that is inherent to MME: its direct armor forms,
; Basic/Parasite registries, and established special-name rules. The removable
; MilkingEquipment registry is deliberately excluded. This lets management
; front-ends preserve protected armor even if malformed data also registers the
; same display name as ordinary MilkingEquipment.
String Function GetMMEProtectedArmorReason(MilkQUEST milkController, Armor slotArmor, String source = "unknown", Actor wearer = None) Global
    Return ResolveArmorProtectionReason(milkController, slotArmor, source, wearer, False)
EndFunction

; Single implementation behind both protection entry points. The final flag
; gates only the removable MilkingEquipment result; every stronger protection
; uses the exact same classifier and precedence as the stripping path.
; Every array lookup happens exactly once here, and the
; exact same local variables drive both the forensic log and the decision, so
; the evidence can never disagree with the code path that actually ran.
String Function ResolveArmorProtectionReason(MilkQUEST milkController, Armor slotArmor, String source, Actor wearer, Bool includeMilkingEquipment) Global
    If milkController == None || slotArmor == None
        Return "invalid MME/armor state"
    EndIf
    ; Direct MME form properties are unambiguous and never consult the arrays.
    If slotArmor == milkController.MilkCuirass
        Return "MilkCuirass"
    ElseIf slotArmor == milkController.MilkCuirassFuta
        Return "MilkCuirassFuta"
    ElseIf slotArmor == milkController.TITS4 || slotArmor == milkController.TITS6 || slotArmor == milkController.TITS8
        Return "MME breast armor"
    EndIf
    String armorName = slotArmor.GetName()
    If armorName == "" || armorName == "Empty"
        Return ""
    EndIf
    ; MME arrays store only display names. Generic names such as "clothes" can
    ; therefore leak from a stale/mistaken registration onto unrelated forms.
    ; Direct MME forms above and framework protections below remain unaffected.
    ; OG MME accesses each MilkQUEST array property directly. Passing one of
    ; these cross-script arrays as a String[] argument can produce None in some
    ; MME builds, so every lookup below deliberately preserves OG's access form.
    Int milkingIndex = -1 ; Legacy global names are migration-only
    Int basicIndex = -1 ; Legacy global names are migration-only
    Int parasiteIndex = -1 ; Legacy global names are migration-only
    Int customClass = MMECustomArmorRegistry.ClassifyForActor(wearer, slotArmor)
    ; Native arrays and MME's established name rules always outrank the
    ; user-managed MilkingEquipment registry.
    String reason = ""
    If basicIndex >= 0
        reason = "registry=BasicLivingArmor | index=" + basicIndex + " | storedName=" + armorName
    ElseIf parasiteIndex >= 0
        reason = "registry=ParasiteLivingArmor | index=" + parasiteIndex + " | storedName=" + armorName
    ElseIf customClass > 0
        reason = "registry=CustomArmorRegistry | class=" + MMECustomArmorRegistry.GetClassLabel(customClass)
    ElseIf StringUtil.Find(armorName, "Milk") >= 0
        reason = "MME name rule=Milk"
    ElseIf StringUtil.Find(armorName, "Cow") >= 0
        reason = "MME name rule=Cow"
    ElseIf StringUtil.Find(armorName, "Spriggan") >= 0 \
    || StringUtil.Find(armorName, "Living Arm") >= 0 \
    || StringUtil.Find(armorName, "Hermaeus Mora") >= 0 \
    || (StringUtil.Find(armorName, "HM Priestess") >= 0 || MMEArmorNames.IsMoraChestName(armorName)) \
    || StringUtil.Find(armorName, "Tentacle Armor") >= 0 \
    || StringUtil.Find(armorName, "Tentacle Parasite") >= 0 \
    || StringUtil.Find(armorName, "Dwemer milking device") >= 0 \
    || StringUtil.Find(armorName, "Cow Harness") >= 0 \
    || StringUtil.Find(armorName, "Milking Cuirass") >= 0 \
    || StringUtil.Find(armorName, "Milker") >= 0
        reason = "MME special name rule"
    ElseIf includeMilkingEquipment && milkingIndex >= 0
        reason = "registry=MilkingEquipment | index=" + milkingIndex + " | storedName=" + armorName
    EndIf
    If GetArmorLookupDiagnostic()
        ReportArmorLookupForensics(milkController, slotArmor, source, wearer, armorName, milkingIndex, basicIndex, parasiteIndex, reason)
    EndIf
    Return reason
EndFunction

; Diagnostic gate for the point-in-time armor lookup forensics. Log-only, off
; by default, and independent of the HUD-spamming stripping diagnostics.
Bool Function GetArmorLookupDiagnostic() Global
    Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableArmorLookupForensics", 0) == 1
EndFunction

; Save-compatibility shim for suspended stacks created by earlier builds. New
; MME registry code never passes a MilkQUEST array through this parameter.
Int Function FindArmorNameSafe(String armorName, String[] entries) Global
    If entries == None || armorName == "" || armorName == "Empty" || armorName == "empty"
        Return -1
    EndIf
    Int index = entries.Find(armorName)
    If index < 0 || index >= entries.Length || entries[index] != armorName
        Return -1
    EndIf
    Return index
EndFunction

; Forensic log emitted at the exact instant an armor protection/classification
; decision is made. The find results passed in are the SAME locals the caller
; used for its decision. Papyrus log only; never a HUD notification.
Function ReportArmorLookupForensics(MilkQUEST milkController, Armor slotArmor, String source, Actor wearer, String armorName, Int milkingIndex, Int basicIndex, Int parasiteIndex, String decision) Global
    String actorLabel = "<none>"
    If wearer != None
        If wearer == Game.GetPlayer()
            actorLabel = "Player"
        Else
            actorLabel = wearer.GetDisplayName()
        EndIf
    EndIf
    String controllerIdentity = "<none>"
    If milkController != None
        controllerIdentity = milkController.GetName() + " | formID=" + milkController.GetFormID()
    EndIf
    MMELog.Diagnostic("[MME Extensions Armor Lookup]")
    MMELog.Diagnostic("[MME Extensions Armor Lookup] source=" + source)
    MMELog.Diagnostic("[MME Extensions Armor Lookup] actor=" + actorLabel)
    MMELog.Diagnostic("[MME Extensions Armor Lookup] armor=" + armorName)
    If slotArmor != None
        MMELog.Diagnostic("[MME Extensions Armor Lookup] armorFormID=" + slotArmor.GetFormID())
    EndIf
    MMELog.Diagnostic("[MME Extensions Armor Lookup] milkController=" + controllerIdentity)
    DumpArmorLookupArray("MilkingEquipment", armorName, milkingIndex, milkController)
    DumpArmorLookupArray("BasicLivingArmor", armorName, basicIndex, milkController)
    DumpArmorLookupArray("ParasiteLivingArmor", armorName, parasiteIndex, milkController)
    String decisionLabel = decision
    If decisionLabel == ""
        decisionLabel = "<none>"
    EndIf
    MMELog.Diagnostic("[MME Extensions Armor Lookup] decision=" + decisionLabel)
EndFunction

; Logs one MME string array plus the exact Find() result used for the decision.
; Dumps every entry so stale/duplicate array data is visible in one block.
Function DumpArmorLookupArray(String arrayName, String armorName, Int foundIndex, MilkQUEST milkController) Global
    If milkController == None
        MMELog.Diagnostic("[MME Extensions Armor Lookup] " + arrayName + " = <controller missing>")
        Return
    EndIf
    Int entryCount = milkController.MilkingEquipment.Length
    If arrayName == "BasicLivingArmor"
        entryCount = milkController.BasicLivingArmor.Length
    ElseIf arrayName == "ParasiteLivingArmor"
        entryCount = milkController.ParasiteLivingArmor.Length
    EndIf
    MMELog.Diagnostic("[MME Extensions Armor Lookup] " + arrayName + ".length=" + entryCount)
    Int i = 0
    While i < entryCount
        String stored = milkController.MilkingEquipment[i]
        If arrayName == "BasicLivingArmor"
            stored = milkController.BasicLivingArmor[i]
        ElseIf arrayName == "ParasiteLivingArmor"
            stored = milkController.ParasiteLivingArmor[i]
        EndIf
        If stored == ""
            stored = "<empty>"
        EndIf
        MMELog.Diagnostic("[MME Extensions Armor Lookup] " + arrayName + "[" + i + "]=" + stored)
        i += 1
    EndWhile
    MMELog.Diagnostic("[MME Extensions Armor Lookup] " + arrayName + ".Find(\"" + armorName + "\")=" + foundIndex)
EndFunction

; These three helpers intentionally take MilkQUEST, not String[]. Runtime logs
; proved that passing an MME array property across another function boundary can
; cast it to None, while OG MME's direct MilkQ.Array.Find() syntax is reliable.
Int Function FindMilkingEquipmentNameDirect(MilkQUEST milkController, String armorName) Global
    If milkController == None || armorName == "" || armorName == "Empty" || armorName == "empty"
        Return -1
    EndIf
    Int index = milkController.MilkingEquipment.Find(armorName)
    If index < 0 || index >= milkController.MilkingEquipment.Length || milkController.MilkingEquipment[index] != armorName
        Return -1
    EndIf
    Return index
EndFunction

; Save-compatibility shims. OG MME accepts every non-empty display name.
Bool Function IsAmbiguousOrdinaryArmorName(String armorName) Global
    Return False
EndFunction

String Function GetIgnoredAmbiguousRegistration(MilkQUEST milkController, Armor slotArmor) Global
    Return ""
EndFunction

Int Function FindBasicLivingArmorNameDirect(MilkQUEST milkController, String armorName) Global
    If milkController == None || armorName == "" || armorName == "Empty" || armorName == "empty"
        Return -1
    EndIf
    Int index = milkController.BasicLivingArmor.Find(armorName)
    If index < 0 || index >= milkController.BasicLivingArmor.Length || milkController.BasicLivingArmor[index] != armorName
        Return -1
    EndIf
    Return index
EndFunction

Int Function FindParasiteLivingArmorNameDirect(MilkQUEST milkController, String armorName) Global
    If milkController == None || armorName == "" || armorName == "Empty" || armorName == "empty"
        Return -1
    EndIf
    Int index = milkController.ParasiteLivingArmor.Find(armorName)
    If index < 0 || index >= milkController.ParasiteLivingArmor.Length || milkController.ParasiteLivingArmor[index] != armorName
        Return -1
    EndIf
    Return index
EndFunction

; Isolates the framework-specific strippability gate so the overflow algorithm
; stays framework-neutral. Returns True when a strip is permitted.
Bool Function IsStripSafeByFramework(MilkQUEST milkController, Armor slotArmor) Global
    ; SexLab is optional. When present, its no-strip policy is authoritative;
    ; when absent, lack of SexLab must not disable ordinary MME armor stripping.
    If milkController == None || milkController.SexLab == None
        Return True
    EndIf
    Return milkController.SexLab.IsStrippable(slotArmor)
EndFunction

; MME's Actor[] registries are reliable inside MilkQUEST, but some installed
; MME builds do not expose those arrays safely to other Papyrus scripts. Use
; the public state written by AssignSlotMaid/MaidRemove instead: the faction is
; authoritative when available and the initialized StorageUtil level is the
; compatibility fallback used throughout MME itself.
Bool Function IsMMEMilkMaid(Actor target, MilkQUEST milkController = None) Global
    If target == None
        Return False
    EndIf
    If milkController == None
        milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    EndIf
    If milkController != None && milkController.MilkMaidFaction != None && target.IsInFaction(milkController.MilkMaidFaction)
        Return True
    EndIf
    Return StorageUtil.HasFloatValue(target, "MME.MilkMaid.Level")
EndFunction

; OG AM Milk Armor purges only when MilkingEquipment has fewer than five slots.
; Extensions never purges; it fails closed at that same boundary. Basic and
; Parasite remain direct protection lookups but are not management-size gates.
Bool Function AreArmorRegistriesSafeForManagement(MilkQUEST milkController) Global
    If milkController == None
        Return False
    EndIf
    Return milkController.MilkingEquipment.Length >= 5
EndFunction

; Returns the first exact native sentinel with OG's direct property syntax.
Int Function FindMilkingEquipmentEmptySlotDirect(MilkQUEST milkController) Global
    If !AreArmorRegistriesSafeForManagement(milkController)
        Return -1
    EndIf
    Int index = milkController.MilkingEquipment.Find("Empty")
    If index < 0 || index >= milkController.MilkingEquipment.Length || milkController.MilkingEquipment[index] != "Empty"
        Return -1
    EndIf
    Return index
EndFunction

; Count exact display-name registrations so management refuses malformed
; duplicates instead of partially removing one and leaving another active.
Int Function CountMilkingEquipmentMatchesDirect(MilkQUEST milkController, String armorName) Global
    If !AreArmorRegistriesSafeForManagement(milkController) || armorName == "" \
        || armorName == "Empty" || armorName == "empty"
        Return -1
    EndIf
    Int matches = 0
    Int index = 0
    While index < milkController.MilkingEquipment.Length
        If milkController.MilkingEquipment[index] == armorName
            matches += 1
        EndIf
        index += 1
    EndWhile
    Return matches
EndFunction

; OG AM Basic Living Armor purges when this registry has fewer than five
; entries. Vendor dialogue must not schedule that purge, so fail closed at the
; same boundary and leave every MME array untouched.
Bool Function IsBasicLivingArmorRegistrySafeForManagement(MilkQUEST milkController) Global
    If milkController == None
        Return False
    EndIf
    Return milkController.BasicLivingArmor.Length >= 5
EndFunction

Int Function FindBasicLivingArmorEmptySlotDirect(MilkQUEST milkController) Global
    If !IsBasicLivingArmorRegistrySafeForManagement(milkController)
        Return -1
    EndIf
    Int index = milkController.BasicLivingArmor.Find("Empty")
    If index < 0 || index >= milkController.BasicLivingArmor.Length || milkController.BasicLivingArmor[index] != "Empty"
        Return -1
    EndIf
    Return index
EndFunction

Int Function CountBasicLivingArmorMatchesDirect(MilkQUEST milkController, String armorName) Global
    If !IsBasicLivingArmorRegistrySafeForManagement(milkController) || armorName == "" \
        || armorName == "Empty" || armorName == "empty"
        Return -1
    EndIf
    Int matches = 0
    Int index = 0
    While index < milkController.BasicLivingArmor.Length
        If milkController.BasicLivingArmor[index] == armorName
            matches += 1
        EndIf
        index += 1
    EndWhile
    Return matches
EndFunction

; Living Armor management deliberately excludes BasicLivingArmor itself from
; protection so an exactly-once entry can be removed. Every incompatible MME
; category remains fail-closed, including MilkingEquipment, basic living armor,
; native MME forms, and MME's established special-name rules.
String Function GetMMEProtectedForBasicLivingArmorReason(MilkQUEST milkController, Armor slotArmor) Global
    If milkController == None || slotArmor == None
        Return "invalid MME/armor state"
    EndIf
    If slotArmor == milkController.MilkCuirass
        Return "MilkCuirass"
    ElseIf slotArmor == milkController.MilkCuirassFuta
        Return "MilkCuirassFuta"
    ElseIf slotArmor == milkController.TITS4 || slotArmor == milkController.TITS6 || slotArmor == milkController.TITS8
        Return "MME breast armor"
    EndIf
    String armorName = slotArmor.GetName()
    If armorName == "" || armorName == "Empty" || armorName == "empty"
        Return ""
    EndIf
    Int milkingIndex = FindMilkingEquipmentNameDirect(milkController, armorName)
    Int parasiteIndex = FindParasiteLivingArmorNameDirect(milkController, armorName)
    Int customClass = MMECustomArmorRegistry.ClassifyCustomArmor(slotArmor)
    If customClass > 0
        Return "registry=CustomArmorRegistry | class=" + MMECustomArmorRegistry.GetClassLabel(customClass)
    ElseIf milkingIndex >= 0
        Return "registry=MilkingEquipment | index=" + milkingIndex
    ElseIf parasiteIndex >= 0
        Return "registry=ParasiteLivingArmor | index=" + parasiteIndex
    ElseIf StringUtil.Find(armorName, "Milk") >= 0 || StringUtil.Find(armorName, "Cow") >= 0 \
        || StringUtil.Find(armorName, "Spriggan") >= 0 || StringUtil.Find(armorName, "Living Arm") >= 0 \
        || StringUtil.Find(armorName, "Hermaeus Mora") >= 0 || (StringUtil.Find(armorName, "HM Priestess") >= 0 || MMEArmorNames.IsMoraChestName(armorName)) \
        || StringUtil.Find(armorName, "Tentacle Armor") >= 0 || StringUtil.Find(armorName, "Tentacle Parasite") >= 0 \
        || StringUtil.Find(armorName, "Dwemer milking device") >= 0 || StringUtil.Find(armorName, "Cow Harness") >= 0 \
        || StringUtil.Find(armorName, "Milking Cuirass") >= 0 || StringUtil.Find(armorName, "Milker") >= 0
        Return "MME special name rule"
    EndIf
    Return ""
EndFunction

; OG AM Parasite Living Armor purges when this registry has fewer than five
; entries. Vendor dialogue must not schedule that purge, so fail closed at the
; same boundary and leave every MME array untouched.
Bool Function IsParasiteLivingArmorRegistrySafeForManagement(MilkQUEST milkController) Global
    If milkController == None
        Return False
    EndIf
    Return milkController.ParasiteLivingArmor.Length >= 5
EndFunction

Int Function FindParasiteLivingArmorEmptySlotDirect(MilkQUEST milkController) Global
    If !IsParasiteLivingArmorRegistrySafeForManagement(milkController)
        Return -1
    EndIf
    Int index = milkController.ParasiteLivingArmor.Find("Empty")
    If index < 0 || index >= milkController.ParasiteLivingArmor.Length || milkController.ParasiteLivingArmor[index] != "Empty"
        Return -1
    EndIf
    Return index
EndFunction

Int Function CountParasiteLivingArmorMatchesDirect(MilkQUEST milkController, String armorName) Global
    If !IsParasiteLivingArmorRegistrySafeForManagement(milkController) || armorName == "" \
        || armorName == "Empty" || armorName == "empty"
        Return -1
    EndIf
    Int matches = 0
    Int index = 0
    While index < milkController.ParasiteLivingArmor.Length
        If milkController.ParasiteLivingArmor[index] == armorName
            matches += 1
        EndIf
        index += 1
    EndWhile
    Return matches
EndFunction

; Living Armor management deliberately excludes ParasiteLivingArmor itself from
; protection so an exactly-once entry can be removed. Every incompatible MME
; category remains fail-closed, including MilkingEquipment, parasite armor,
; native MME forms, and MME's established special-name rules.
String Function GetMMEProtectedForParasiteLivingArmorReason(MilkQUEST milkController, Armor slotArmor) Global
    If milkController == None || slotArmor == None
        Return "invalid MME/armor state"
    EndIf
    If slotArmor == milkController.MilkCuirass
        Return "MilkCuirass"
    ElseIf slotArmor == milkController.MilkCuirassFuta
        Return "MilkCuirassFuta"
    ElseIf slotArmor == milkController.TITS4 || slotArmor == milkController.TITS6 || slotArmor == milkController.TITS8
        Return "MME breast armor"
    EndIf
    String armorName = slotArmor.GetName()
    If armorName == "" || armorName == "Empty" || armorName == "empty"
        Return ""
    EndIf
    Int milkingIndex = FindMilkingEquipmentNameDirect(milkController, armorName)
    Int basicIndex = FindBasicLivingArmorNameDirect(milkController, armorName)
    Int customClass = MMECustomArmorRegistry.ClassifyCustomArmor(slotArmor)
    If customClass > 0
        Return "registry=CustomArmorRegistry | class=" + MMECustomArmorRegistry.GetClassLabel(customClass)
    ElseIf milkingIndex >= 0
        Return "registry=MilkingEquipment | index=" + milkingIndex
    ElseIf basicIndex >= 0
        Return "registry=BasicLivingArmor | index=" + basicIndex
    ElseIf StringUtil.Find(armorName, "Milk") >= 0 || StringUtil.Find(armorName, "Cow") >= 0 \
        || StringUtil.Find(armorName, "Spriggan") >= 0 || StringUtil.Find(armorName, "Living Arm") >= 0 \
        || StringUtil.Find(armorName, "Hermaeus Mora") >= 0 || (StringUtil.Find(armorName, "HM Priestess") >= 0 || MMEArmorNames.IsMoraChestName(armorName)) \
        || StringUtil.Find(armorName, "Tentacle Armor") >= 0 || StringUtil.Find(armorName, "Tentacle Parasite") >= 0 \
        || StringUtil.Find(armorName, "Dwemer milking device") >= 0 || StringUtil.Find(armorName, "Cow Harness") >= 0 \
        || StringUtil.Find(armorName, "Milking Cuirass") >= 0 || StringUtil.Find(armorName, "Milker") >= 0
        Return "MME special name rule"
    EndIf
    Return ""
EndFunction

Bool Function IsMMEMilkSlave(Actor target, MilkQUEST milkController = None) Global
    If target == None
        Return False
    EndIf
    If milkController == None
        milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    EndIf
    If milkController != None && milkController.MilkSlaveFaction != None && target.IsInFaction(milkController.MilkSlaveFaction)
        Return True
    EndIf
    Return IsMMEMilkMaid(target, milkController) && StorageUtil.GetIntValue(target, "MME.MilkMaid.IsSlave", 0) == 1
EndFunction

Bool Function IsValidMilkMaid(Actor target, MilkQUEST milkController) Global
    If target == None || target.IsDead() || target.IsDisabled() || milkController == None
        Return False
    EndIf
    Return IsMMEMilkMaid(target, milkController)
EndFunction

; Optional Devious Devices category check. Keyword.GetKeyword resolves by
; editor ID without a compile-time dependency on zadLibs; when DD is absent it
; returns None and the feature fails closed.
Keyword Function ResolveDeviousHeavyBondageKeyword() Global
    Return Keyword.GetKeyword("zad_DeviousHeavyBondage")
EndFunction

Bool Function HasDeviousHeavyBondage(Actor target) Global
    If target == None
        Return False
    EndIf
    Keyword heavyBondage = ResolveDeviousHeavyBondageKeyword()
    Return heavyBondage != None && target.WornHasKeyword(heavyBondage)
EndFunction

Bool Function GetDiagnostic() Global
    Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableArmorOverflowDiagnostic", 0) == 1
EndFunction

Function Report(Bool showNotification, String reportText) Global
    MMELog.Diagnostic("[MMEAlert Armor Stripping] " + reportText)
EndFunction

; MME's own configured armor-name arrays are the source of truth.
; 0 unsupported, 1 Milking Armor, 2 AM Living Armor, 3 AM Living Parasite,
; 4 independent Dwemer Armor.
Int Function ClassifyArmor(MilkQUEST milkController, Armor equippedArmor, String source = "unknown", Actor wearer = None) Global
    Int armorClass = ClassifyOriginalArmor(milkController, equippedArmor, source, wearer)
    If armorClass == 0
        armorClass = MMECustomArmorRegistry.ClassifyForActor(wearer, equippedArmor, GetArmorLookupDiagnostic())
    EndIf
    Return armorClass
EndFunction

; Separate entry point keeps existing compiled callers' parameter contracts intact.
Int Function ClassifyArmorQuiet(MilkQUEST milkController, Armor equippedArmor, Actor wearer = None) Global
    Int armorClass = ClassifyOriginalArmorInternal(milkController, equippedArmor, "actor prompt", wearer, True)
    If armorClass == 0
        armorClass = MMECustomArmorRegistry.ClassifyForActor(wearer, equippedArmor, False)
    EndIf
    Return armorClass
EndFunction

; Original MME-only classification is kept separate so the compatibility
; equip handler can prove that MME itself will not also apply the same effects.
Int Function ClassifyOriginalArmor(MilkQUEST milkController, Armor equippedArmor, String source = "unknown", Actor wearer = None) Global
    Return ClassifyOriginalArmorInternal(milkController, equippedArmor, source, wearer, False)
EndFunction

Int Function ClassifyOriginalArmorInternal(MilkQUEST milkController, Armor equippedArmor, String source, Actor wearer, Bool quiet) Global
    ; Direct form properties identify MME's canonical cuirasses even if renamed.
    ; Array matching intentionally uses the live display name because that is how
    ; MME exposes configurable third-party Milking/Living/Parasite equipment.
    ; OG MME intentionally keys configurable armor by display name, including
    ; generic names such as "clothes".
    If milkController == None || equippedArmor == None
        Return 0
    EndIf
    If equippedArmor == milkController.MilkCuirass || equippedArmor == milkController.MilkCuirassFuta
        Return 1
    EndIf
    String armorName = equippedArmor.GetName()
    If armorName == "" || armorName == "Empty" || armorName == "empty"
        Return 0
    EndIf
    Int milkingIndex = -1 ; Legacy global names are migration-only
    Int basicIndex = -1 ; Legacy global names are migration-only
    Int parasiteIndex = -1 ; Legacy global names are migration-only
    Int armorClass = 0
    If basicIndex >= 0
        armorClass = 2
    ElseIf parasiteIndex >= 0
        armorClass = 3
    ElseIf milkingIndex >= 0
        armorClass = 1
    Else
        armorClass = GetSpecialArmorNameClass(armorName)
    EndIf
    If !quiet && GetArmorLookupDiagnostic()
        ReportArmorLookupForensics(milkController, equippedArmor, source, wearer, armorName, milkingIndex, basicIndex, parasiteIndex, GetArmorTypeLabel(armorClass))
    EndIf
    Return armorClass
EndFunction

; Mirrors MME's established display-name compatibility after its exact arrays
; have had priority. Tentacle families use the high-intensity parasite path.
Int Function GetSpecialArmorNameClass(String armorName) Global
    If armorName == "" || armorName == "Empty"
        Return 0
    EndIf
    If StringUtil.Find(armorName, "Tentacle Armor") >= 0 || StringUtil.Find(armorName, "Tentacle Parasite") >= 0
        Return 3
    EndIf
    If StringUtil.Find(armorName, "Spriggan") >= 0 \
    || StringUtil.Find(armorName, "Living Arm") >= 0 \
    || StringUtil.Find(armorName, "Hermaeus Mora") >= 0 \
    || (StringUtil.Find(armorName, "HM Priestess") >= 0 || MMEArmorNames.IsMoraChestName(armorName))
        Return 2
    EndIf
    Return 0
EndFunction

String Function GetArmorTypeLabel(Int armorClass) Global
    If armorClass == 1
        Return "Milking Armor"
    ElseIf armorClass == 2
        Return "Living Armor"
    ElseIf armorClass == 3
        Return "Living Parasite"
    ElseIf armorClass == 4
        Return "Dwemer Armor"
    EndIf
    Return "Unsupported"
EndFunction

; Technical match detail used by Skyrim.Net armor diagnostics.
String Function GetArmorClassificationSource(MilkQUEST milkController, Armor equippedArmor) Global
    If milkController == None || equippedArmor == None
        Return "none"
    EndIf
    If equippedArmor == milkController.MilkCuirass
        Return "MilkCuirass"
    ElseIf equippedArmor == milkController.MilkCuirassFuta
        Return "MilkCuirassFuta"
    EndIf
    String armorName = equippedArmor.GetName()
    If armorName == "" || armorName == "Empty"
        Return "none"
    EndIf
    ; These checks mirror MME's original direct MilkQ.Array.Find() detection.
    Int basicIndex = FindBasicLivingArmorNameDirect(milkController, armorName)
    If basicIndex >= 0
        Return "BasicLivingArmor"
    EndIf
    Int parasiteIndex = FindParasiteLivingArmorNameDirect(milkController, armorName)
    If parasiteIndex >= 0
        Return "ParasiteLivingArmor"
    EndIf
    Int milkingIndex = FindMilkingEquipmentNameDirect(milkController, armorName)
    If milkingIndex >= 0
        Return "MilkingEquipment"
    EndIf
    Int customClass = MMECustomArmorRegistry.ClassifyCustomArmor(equippedArmor)
    If customClass > 0
        Return "CustomArmorRegistry=" + MMECustomArmorRegistry.GetClassLabel(customClass)
    EndIf
    If StringUtil.Find(armorName, "Tentacle Armor") >= 0
        Return "MME special name rule=Tentacle Armor"
    ElseIf StringUtil.Find(armorName, "Tentacle Parasite") >= 0
        Return "MME special name rule=Tentacle Parasite"
    ElseIf StringUtil.Find(armorName, "Spriggan") >= 0
        Return "MME special name rule=Spriggan"
    ElseIf StringUtil.Find(armorName, "Living Arm") >= 0
        Return "MME special name rule=Living Arm"
    ElseIf StringUtil.Find(armorName, "Hermaeus Mora") >= 0
        Return "MME special name rule=Hermaeus Mora"
    ElseIf (StringUtil.Find(armorName, "HM Priestess") >= 0 || MMEArmorNames.IsMoraChestName(armorName))
        Return "MME special name rule=HM Priestess"
    EndIf
    Return "none"
EndFunction

; One per-equip reaction path for every supported MME armor family. Armor type
; only selects settings and Standing/Kneeling; safety and playback stay shared.
Function HandleArmorEquipped(Actor wearer, Armor equippedArmor) Global
    HandleArmorEquipInternal(wearer, equippedArmor, False)
EndFunction

Function HandleFamiliarArmorEquipped(Actor wearer, Armor equippedArmor) Global
    HandleArmorEquipInternal(wearer, equippedArmor, True)
EndFunction

Function HandleArmorEquipInternal(Actor wearer, Armor equippedArmor, Bool suppressPresentation) Global
    ; Phase 1: classify the exact native equip-event ARMO and reject unsupported
    ; items before resolving settings, sounds, animations, or Skyrim.Net work.
    Bool diagnostic = GetArmorDiagnostic()
    String role = "NPC"
    If wearer == Game.GetPlayer()
        role = "PLAYER"
    EndIf
    ReportArmor(diagnostic, "detected | actor=" + GetActorName(wearer) + " | role=" + role + " | armor=" + GetArmorName(equippedArmor))

    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    Int armorClass = ClassifyArmor(milkController, equippedArmor, "equip", wearer)
    String armorType = GetArmorTypeLabel(armorClass)
    ReportArmor(diagnostic, "identified=" + armorType)

    ; Equip-time configurable stripping for the player. When the override is on,
    ; a freshly worn ordinary body armor is evaluated immediately so an
    ; over-threshold player does not wait for the next drink or fullness poll.
    ; The shared evaluator declines protected MME/special armor, which then
    ; continues its normal equip reaction path below.
    If wearer == Game.GetPlayer() && IsConfigurableArmorStrippingEnabled() && equippedArmor == wearer.GetWornForm(Armor.GetMaskForSlot(32))
        If EvaluateArmorStrippingForActor(wearer, MME_Storage.getMilkCurrent(wearer), "equip")
            ReportArmor(diagnostic, "equip-time strip removed the body armor; reaction path ends")
            Return
        EndIf
    EndIf

    If armorClass == 0
        NotifyArmorDebug(diagnostic, role + " | Unsupported | " + GetArmorName(equippedArmor))
        Return
    EndIf
    If armorClass == 4
        ; Dedicated Dwemer armor intentionally owns its own threshold, story,
        ; and milking sequence. Do not inherit Milking/Living equip reactions.
        ReportArmor(diagnostic, "reaction delegated to dedicated Dwemer Armor system")
        Return
    EndIf
    ; Phase 2: require real live MilkQUEST membership for both Player and NPC.
    ; Classification says what an item is; it does not establish actor eligibility.
    If milkController == None || wearer == None || !IsMMEMilkMaid(wearer, milkController)
        ReportArmor(diagnostic, "reaction does not apply: actor is not an MME Milk Maid | " + role + " | " + armorType)
        NotifyArmorDebug(diagnostic, role + " " + armorType + " | reaction=NO (not Milk Maid)")
        Return
    EndIf
    ReportArmor(diagnostic, "reaction applies | " + role + " | " + armorType)

    If suppressPresentation || (MMETimedArmorLock.IsLocked(wearer) && MMETimedArmorLock.GetDaysRemaining(wearer) > 0.0)
        ReportArmor(diagnostic, "familiar outfit or active timed lock: equip story, moan, narration and animation suppressed")
        Return
    EndIf

    ; Phase 3: resolve independent role/type settings and play the equip moan.
    ; Milking Armor uses MILD; both Living families use HIGH because their
    ; invasive equip reaction is intentionally stronger.
    String settingPrefix = GetArmorSettingPrefix(armorClass, wearer == Game.GetPlayer())
    Int moanResult = PlayArmorEquipMoan(wearer, settingPrefix + "EquipMoan", role, armorType, armorClass, diagnostic)
    String moanState = "DISABLED"
    If moanResult > 0
        moanState = "PLAYED"
    ElseIf moanResult < 0
        moanState = "FAILED"
    EndIf

    MMEAlertsSkyrimNet.NarrateArmorEquip(wearer, equippedArmor)

    ; Phase 4: map armor family to the shared reaction executor. Milking Armor
    ; reuses Standing (drink/50% capacity); Living and Parasite reuse Kneeling.
    ; Do not fork per-armor animation ownership or first-equip state here.
    String animationKind = "Standing"
    If armorClass == 2 || armorClass == 3
        animationKind = "Kneeling"
    EndIf
    String animationKey = settingPrefix + "EquipAnimation"
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", animationKey, GetDefaultArmorAnimation(wearer)) != 1
        ReportArmor(diagnostic, "animation disabled | " + role + " | " + armorType + " | requested=" + animationKind)
        NotifyArmorDebug(diagnostic, role + " " + armorType + " | moan=" + moanState + " | animation=OFF | " + animationKind)
        Return
    EndIf

    ; Phase 5: delegate safety, ownership, playback, and restoration to the one
    ; shared animation pipeline. This handler owns only the three-second hold.
    String owner = "ArmorReaction." + role
    String requestLabel = "Armor " + role + " " + armorType
    ReportArmor(diagnostic, "animation requested=" + animationKind + " | " + role + " | " + armorType)
    Bool animationStarted = False
    If animationKind == "Standing"
        animationStarted = MMEReactionAnimation.StartStanding(wearer, owner, requestLabel, diagnostic)
    Else
        animationStarted = MMEReactionAnimation.StartKneeling(wearer, owner, requestLabel, diagnostic)
    EndIf
    If !animationStarted
        ReportArmor(diagnostic, "animation rejected by shared pipeline | " + role + " | " + armorType + " | requested=" + animationKind)
        Return
    EndIf
    ReportArmor(diagnostic, "animation started | " + role + " | " + armorType + " | requested=" + animationKind)
    MMEReactionAnimation.Finish(wearer, animationStarted, owner, 3.0, requestLabel, diagnostic)
    NotifyArmorDebug(diagnostic, role + " " + armorType + " | moan=" + moanState + " | animation=STARTED | " + animationKind)
EndFunction

String Function GetArmorSettingPrefix(Int armorClass, Bool isPlayer) Global
    String rolePrefix = "NPC"
    If isPlayer
        rolePrefix = "Player"
    EndIf
    If armorClass == 2
        Return "enable" + rolePrefix + "LivingArmor"
    ElseIf armorClass == 3
        Return "enable" + rolePrefix + "LivingParasite"
    EndIf
    Return "enable" + rolePrefix + "MilkingArmor"
EndFunction

Int Function GetDefaultArmorAnimation(Actor wearer) Global
    If wearer == Game.GetPlayer()
        Return 0
    EndIf
    Return 1
EndFunction

; Returns 1 when the moan played, 0 when disabled, and -1 on failure.
Int Function PlayArmorEquipMoan(Actor wearer, String moanKey, String role, String armorType, Int armorClass, Bool diagnostic) Global
    ; Select the sound pool from classification before applying toggles so debug
    ; output remains useful even when playback is disabled.
    Int localSoundForm = 0x000854
    String soundPool = "MILD"
    If armorClass == 2 || armorClass == 3
        localSoundForm = 0x000856
        soundPool = "HIGH"
    EndIf
    ReportArmor(diagnostic, "equip moan pool=" + soundPool + " | " + role + " | " + armorType)
    ; The global sound switch and per-role/per-family switch are both required.
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableReactionSounds", 1) != 1 || JsonUtil.GetIntValue("/MMEAlerts/Settings", moanKey, 1) != 1
        ReportArmor(diagnostic, "equip moan disabled | pool=" + soundPool + " | " + role + " | " + armorType)
        Return 0
    EndIf
    If wearer == None || wearer.IsDead() || wearer.IsDisabled() || !wearer.Is3DLoaded()
        ReportArmor(diagnostic, "equip moan failed: actor unavailable | pool=" + soundPool + " | " + role + " | " + armorType)
        Return -1
    EndIf
    Sound reaction = MMEReactionSounds.Resolve(wearer, localSoundForm)
    If reaction == None
        ReportArmor(diagnostic, "equip moan failed: " + soundPool + " sound form unresolved | " + role + " | " + armorType)
        Return -1
    EndIf
    ; Sound.Play returns an instance handle, which is required for the shared
    ; volume setting. A non-positive handle is a real playback failure.
    Int instance = reaction.Play(wearer)
    If instance > 0
        Sound.SetInstanceVolume(instance, JsonUtil.GetFloatValue("/MMEAlerts/Settings", "reactionSoundVolume", 100.0) / 100.0)
        ReportArmor(diagnostic, "equip moan played | pool=" + soundPool + " | " + role + " | " + armorType + " | instance=" + instance)
        Return 1
    EndIf
    ReportArmor(diagnostic, "equip moan failed | pool=" + soundPool + " | " + role + " | " + armorType + " | result=" + instance)
    Return -1
EndFunction

; Upgrade recovery for saves made while the retired ZaZ/player-lock armor
; intro was active. New armor reactions never lock player movement.
Function RestorePlayerMovementIfNeeded(Actor wearer, Bool diagnostic = False) Global
    ; Upgrade-only cleanup for saves made by the retired armor intro. Current
    ; reactions never SetDontMove; retaining this recovery prevents a legacy
    ; interrupted animation from permanently immobilizing the Player.
    If wearer != Game.GetPlayer()
        Return
    EndIf
    If StorageUtil.GetIntValue(wearer, "MMEExtensions.MilkingArmor.PlayerMovementLocked", 0) == 1
        wearer.SetDontMove(False)
        StorageUtil.UnsetIntValue(wearer, "MMEExtensions.MilkingArmor.PlayerMovementLocked")
        ReportArmor(diagnostic, "PLAYER movement restored after legacy intro")
    EndIf
    If MMEAnimationSafety.GetOwner(wearer) == "MilkingArmorIntro"
        MMEAnimationSafety.Release(wearer, "MilkingArmorIntro")
        ReportArmor(diagnostic, "PLAYER legacy armor animation ownership released")
    EndIf
EndFunction

String Function GetActorName(Actor wearer) Global
    If wearer == None
        Return "<missing actor>"
    EndIf
    String actorName = wearer.GetDisplayName()
    If actorName == ""
        actorName = "Unknown actor"
    EndIf
    Return actorName
EndFunction

String Function GetArmorName(Armor equippedArmor) Global
    If equippedArmor == None
        Return "<missing armor>"
    EndIf
    String armorName = equippedArmor.GetName()
    If armorName == ""
        armorName = MMELocalization.Text("<unnamed armor>")
    EndIf
    Return armorName
EndFunction

Bool Function GetArmorDiagnostic() Global
    Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableArmorDebug", 0) == 1
EndFunction

Function ReportArmor(Bool diagnostic, String reportText) Global
    If !diagnostic
        Return
    EndIf
    MMELog.Diagnostic("[MME Extensions Armor] " + reportText)
EndFunction

Function NotifyArmorDebug(Bool diagnostic, String reportText) Global
    If !diagnostic
        Return
    EndIf
    MMELog.Diagnostic("[MME Extensions Armor] " + reportText)
    Debug.Notification(MMELocalization.Text("Armor Debug: ") + reportText)
EndFunction

Float Function GetFlatMilkThresholdForCategory(Int armorCategory) Global
    String settingKey = "armorStripClothingMilk"
    Float defaultMilk = 12.0
    If armorCategory == 3
        settingKey = "armorStripHeavyMilk"
        defaultMilk = 4.0
    ElseIf armorCategory == 2
        settingKey = "armorStripLightMilk"
        defaultMilk = 8.0
    EndIf
    Float threshold = JsonUtil.GetFloatValue("/MMEAlerts/Settings", settingKey, defaultMilk)
    If threshold < 0.0
        Return 0.0
    ElseIf threshold > 100.0
        Return 100.0
    EndIf
    Return threshold
EndFunction

; Item-level protection for externally animated creature encounters. No scene is started.
String Function GetDungeonStripBlockReason(Actor wearer, Armor item) Global
    If wearer == None || item == None
        Return "invalid actor/item"
    EndIf
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None
        Return "MME controller unavailable"
    EndIf
    If MMETimedArmorLock.IsLocked(wearer) && MMETimedArmorLock.GetLockedArmor(wearer) == item
        Return "active timed armor bond"
    EndIf
    String reason = GetMMEArmorProtectionReason(milkController, item, "dungeon trap", wearer)
    If reason != ""
        Return reason
    EndIf
    If !IsStripSafeByFramework(milkController, item)
        Return "SexLab/backend no-strip policy"
    EndIf
    If Game.GetModByName("OStim.esp") != 255
        Keyword noStripKeyword = Game.GetFormFromFile(0x000DB1, "OStim.esp") as Keyword
        If noStripKeyword == None
            Return "OStim no-strip prerequisite unavailable"
        ElseIf item.HasKeyword(noStripKeyword)
            Return "OStimNoStrip"
        EndIf
    EndIf
    Int i = 0
    Int count = item.GetNumKeywords()
    While i < count
        Keyword tag = item.GetNthKeyword(i)
        If tag != None
            String label = tag.GetString()
            If StringUtil.Find(label, "zad_") == 0 || label == "SexLabNoStrip" || label == "NoStrip" || label == "OStimNoStrip"
                Return "protected keyword=" + label
            EndIf
        EndIf
        i += 1
    EndWhile
    Return ""
EndFunction
