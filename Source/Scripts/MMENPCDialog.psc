Scriptname MMENPCDialog extends TopicInfo Hidden

; ---------------------------------------------------------------------------
; Reusable Give Milk backend
; ---------------------------------------------------------------------------
; The dialogue INFO and Skyrim.Net action both delegate here. This script owns
; inventory selection, one-item transfer/consumption, duplicate suppression,
; Extensions effects, and the optional NPC drink animation in that order.

String SettingsFile = "/MMEAlerts/Settings"
String DialogueTimingKey = "MMEExtensions.DialogueMilk.SelectionTime"

; INFO OnBegin is the earliest Papyrus-visible signal after the player selects
; this response. It is not a raw mouse/button callback, so the trace says so.
Function Fragment_TimingBegin(ObjectReference akSpeakerRef)
    Actor target = akSpeakerRef as Actor
    Actor player = Game.GetPlayer()
    If IsDialogueTimingTraceEnabled()
        Float now = Utility.GetCurrentRealTime()
        StorageUtil.SetFloatValue(player, DialogueTimingKey, now)
        MMELog.Status("[MME Extensions Dialogue Timing] 01 SELECT | INFO OnBegin (earliest Papyrus signal) | t=" + now + " | target=" + GetActorName(target))
    EndIf

    ; Visual-only early path. Inventory validation, transfer, consumption, and
    ; gameplay effects deliberately remain in Fragment_0/OnEnd. The persistent
    ; service owns duplicate suppression and takeover-safe cleanup.
    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If target != None && milkController != None && !MMEForcedMilkDrink.RejectMannequin(target)
        If MMEArmorScript.IsMMEMilkMaid(target, milkController) || MMENPCDrinkDialogue.IsEligible(target, milkController, False)
            MMEDebug.StartDialogueMilkGiveEarly(player, target)
        EndIf
    EndIf
EndFunction

; Stage-one dialogue fragment: validate and report only. No inventory changes.
Function Fragment_0(ObjectReference akSpeakerRef)
    Actor target = akSpeakerRef as Actor
    TraceDialogueTiming("02 INFO OnEnd", target)
    ; Always release an early visual, even if validation or inventory later
    ; rejects the transaction. This prevents a failed request owning the player
    ; animation state beyond the spoken response.
    MMEDebug.FinishDialogueMilkGiveEarly(Game.GetPlayer(), target)
    TestDialogueTarget(target, True)
EndFunction

Function TestDialogueTarget(Actor target, Bool dialogueRequest = False)
    GiveMilkToTarget(target, False, dialogueRequest)
EndFunction

; Shared entry point for dialogue fragments and optional Skyrim.Net actions.
Bool Function GiveMilkToTarget(Actor target, Bool diagnostic = False, Bool dialogueRequest = False, Bool actionRequest = False) Global
    ; Phase 1: validate extension state, actor identity, and live MME membership.
    If !MMEAlertsController.IsExtensionsEnabled()
        Return False
    EndIf
    If target == None
        Report(diagnostic, "target detection failed (speaker is not an Actor)")
        Return False
    EndIf

    If MMEForcedMilkDrink.RejectMannequin(target, True)
        Return False
    EndIf
    String targetName = GetActorName(target)
    Report(diagnostic, "target detected: " + targetName)

    MilkQUEST milkController = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If milkController == None
        Report(diagnostic, "validation failed: MME controller not found")
        Return False
    EndIf

    Bool isMilkmaid = MMEArmorScript.IsMMEMilkMaid(target, milkController)
    If !isMilkmaid
        If !MMENPCDrinkDialogue.IsEligible(target, milkController, diagnostic)
            Report(diagnostic, targetName + " is not an eligible adult non-Milkmaid; request rejected")
            Return False
        EndIf
        Report(diagnostic, targetName + " validated for the adult non-Milkmaid drink route")
        Return TestInventorySelection(Game.GetPlayer(), target, milkController, diagnostic, dialogueRequest, False, actionRequest)
    EndIf

    Report(diagnostic, targetName + " is an MME Milkmaid; validation passed")
    TraceDialogueTiming("03 validation passed", target)
    ; Phase 2: hand the validated pair to the single inventory/consumption path.
    ; Keeping selection and consumption together minimizes inventory races.
    Return TestInventorySelection(Game.GetPlayer(), target, milkController, diagnostic, dialogueRequest, True, actionRequest)
EndFunction

; Selects one supported milk, then hands it to the validated NPC for native consumption.
Bool Function TestInventorySelection(Actor giver, Actor target, MilkQUEST milkController, Bool diagnostic, Bool dialogueRequest = False, Bool establishedMilkmaid = True, Bool actionRequest = False) Global
    ; Phase 1: resolve all supported MME/vanilla sources and report inventory
    ; state. MME's live FormLists remain authoritative where available.
    If giver == None
        Report(diagnostic, "inventory test failed: giver not found")
        Return False
    EndIf

    Form lactacid = GetLactacid(milkController)
    Form hearthfireMilk = Game.GetFormFromFile(0x003534, "HearthFires.esm")
    ; Full category counts walk every MME milk FormList and are useful only for
    ; an explicit diagnostic request. The normal dialogue path selects its one
    ; item directly below instead of scanning the same lists twice.
    If diagnostic
        Int lactacidCount = GetOwnedCount(giver, lactacid)
        Int normalCount = CountOwnedNormalMilk(giver, hearthfireMilk, milkController.MME_Milk_Basic)
        Int racialCount = CountOwnedFromList(giver, milkController.MME_Milk_Race)
        Int supernaturalCount = CountOwnedFromList(giver, milkController.MME_Milk_Special)
        Report(True, "inventory: Lactacid " + lactacidCount + " | Normal " + normalCount + " | Racial " + racialCount + " | Supernatural " + supernaturalCount)
        ReportNormalMilkInventory(giver, hearthfireMilk, milkController.MME_Milk_Basic, True)
    EndIf

    ; Confirmed Milk Maids prefer owned Lactacid; other actors receive milk only.
    Form selectedItem = FindFirstMilkForRecipient(giver, target, milkController)
    Bool easyModeSupply = False
    If selectedItem == None && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableGiveMilkEasyMode", 1) == 1
        If hearthfireMilk == None
            MMELog.Alarm("[MME Extensions Dialogue] FAILURE: Easy Mode could not resolve HearthFires Jug of Milk 00003534")
            Return False
        EndIf
        Int easyBefore = giver.GetItemCount(hearthfireMilk)
        giver.AddItem(hearthfireMilk, 1, True)
        If giver.GetItemCount(hearthfireMilk) != easyBefore + 1
            MMELog.Alarm("[MME Extensions Dialogue] FAILURE: Easy Mode could not supply its temporary Jug of Milk")
            Return False
        EndIf
        selectedItem = hearthfireMilk
        easyModeSupply = True
    EndIf
    String selectedType = GetSupportedMilkType(selectedItem, milkController)

    If selectedItem == None
        Report(diagnostic, "no supported milk found; inventory unchanged")
        Return False
    EndIf
    String itemName = selectedItem.GetName()
    If itemName == ""
        itemName = "<unnamed milk>"
    EndIf
    MMELog.MasterDiagnostic("[MME Extensions Available Milk API] selection | actor=" + target + " | category=" + selectedType + " | item=" + selectedItem)
    Report(diagnostic, "selected " + selectedType + ": " + itemName + " [form " + selectedItem.GetFormID() + "]")
    TraceDialogueTiming("04 milk selected", target)
    Return ProcessNativeConsumption(giver, target, selectedItem, selectedType, milkController, diagnostic, dialogueRequest, easyModeSupply, establishedMilkmaid, actionRequest)
EndFunction

; Recipient-aware selection; no synthetic Lactacid and no implicit conversion.
Form Function GetLactacid(MilkQUEST milkController) Global
    If milkController != None && milkController.MME_Util_Potions != None && milkController.MME_Util_Potions.GetSize() > 0
        Return milkController.MME_Util_Potions.GetAt(0)
    EndIf
    Return None
EndFunction

Form Function FindFirstMilkForRecipient(Actor owner, Actor recipient, MilkQUEST milkController) Global
    Form lactacid = GetLactacid(milkController)
    If owner != None && recipient != None && lactacid != None && MMEArmorScript.IsMMEMilkMaid(recipient, milkController)
        If owner.GetItemCount(lactacid) > 0
            Return lactacid
        EndIf
    EndIf
    Return FindFirstSupportedMilk(owner, milkController)
EndFunction

; Selects one owned item from the exact milk sources supported by Give Milk.
; This function only resolves inventory; callers remain responsible for their
; own final revalidation and for consuming/transferring exactly one item.
Form Function FindFirstSupportedMilk(Actor owner, MilkQUEST milkController) Global
    If owner == None || milkController == None
        Return None
    EndIf
    Form hearthfireMilk = Game.GetFormFromFile(0x003534, "HearthFires.esm")
    Form selectedItem = FindFirstOwnedNormalMilk(owner, hearthfireMilk, milkController.MME_Milk_Basic)
    If selectedItem != None
        Return selectedItem
    EndIf
    selectedItem = FindFirstOwnedFromList(owner, milkController.MME_Milk_Race)
    If selectedItem != None
        Return selectedItem
    EndIf
    Return FindFirstOwnedFromList(owner, milkController.MME_Milk_Special)
EndFunction

; Provides the existing Give Milk diagnostic label for a shared selected form.
String Function GetSupportedMilkType(Form milkItem, MilkQUEST milkController) Global
    If milkItem == None || milkController == None
        Return ""
    EndIf
    If milkItem == GetLactacid(milkController)
        Return "Lactacid"
    EndIf
    Form hearthfireMilk = Game.GetFormFromFile(0x003534, "HearthFires.esm")
    If IsNormalMilk(milkItem, hearthfireMilk, milkController.MME_Milk_Basic)
        Return "Normal"
    EndIf
    If milkController.MME_Milk_Race != None && milkController.MME_Milk_Race.HasForm(milkItem)
        Return "Racial"
    EndIf
    If milkController.MME_Milk_Special != None && milkController.MME_Milk_Special.HasForm(milkItem)
        Return "Supernatural"
    EndIf
    Return "Supported"
EndFunction

Bool Function IsNormalMilk(Form milkItem, Form hearthfireMilk, FormList basicMilkList) Global
    If milkItem == None
        Return False
    EndIf
    If milkItem == hearthfireMilk || (basicMilkList != None && basicMilkList.HasForm(milkItem))
        Return True
    EndIf
    Return milkItem == Game.GetFormFromFile(0x016364, "MilkModNEW.esp") \
        || milkItem == Game.GetFormFromFile(0x016368, "MilkModNEW.esp") \
        || milkItem == Game.GetFormFromFile(0x016369, "MilkModNEW.esp") \
        || milkItem == Game.GetFormFromFile(0x0168CE, "MilkModNEW.esp")
EndFunction

; Counts HearthFires milk and MME's four verified basic milk forms once each.
; The explicit records are a fallback for saves where MilkQUEST's FormList
; property is unavailable or incomplete; they are the actual list members in
; the supported local MilkModNEW.esp.
Int Function CountOwnedNormalMilk(Actor owner, Form hearthfireMilk, FormList basicMilkList) Global
    Int total = GetOwnedCount(owner, hearthfireMilk)
    total += CountOwnedFromList(owner, basicMilkList)
    total += CountOwnedVerifiedBasicFallback(owner, basicMilkList, 0x016364)
    total += CountOwnedVerifiedBasicFallback(owner, basicMilkList, 0x016368)
    total += CountOwnedVerifiedBasicFallback(owner, basicMilkList, 0x016369)
    total += CountOwnedVerifiedBasicFallback(owner, basicMilkList, 0x0168CE)
    Return total
EndFunction

Int Function CountOwnedVerifiedBasicFallback(Actor owner, FormList basicMilkList, Int localFormID) Global
    Form basicMilk = Game.GetFormFromFile(localFormID, "MilkModNEW.esp")
    If basicMilk == None || (basicMilkList != None && basicMilkList.HasForm(basicMilk))
        Return 0
    EndIf
    Return GetOwnedCount(owner, basicMilk)
EndFunction

Form Function FindFirstOwnedNormalMilk(Actor owner, Form hearthfireMilk, FormList basicMilkList) Global
    If GetOwnedCount(owner, hearthfireMilk) > 0
        Return hearthfireMilk
    EndIf
    Form selectedItem = FindFirstOwnedFromList(owner, basicMilkList)
    If selectedItem != None
        Return selectedItem
    EndIf
    selectedItem = FindOwnedVerifiedBasic(owner, 0x016364)
    If selectedItem == None
        selectedItem = FindOwnedVerifiedBasic(owner, 0x016368)
    EndIf
    If selectedItem == None
        selectedItem = FindOwnedVerifiedBasic(owner, 0x016369)
    EndIf
    If selectedItem == None
        selectedItem = FindOwnedVerifiedBasic(owner, 0x0168CE)
    EndIf
    Return selectedItem
EndFunction

Form Function FindOwnedVerifiedBasic(Actor owner, Int localFormID) Global
    Form basicMilk = Game.GetFormFromFile(localFormID, "MilkModNEW.esp")
    If GetOwnedCount(owner, basicMilk) > 0
        Return basicMilk
    EndIf
    Return None
EndFunction

Function ReportNormalMilkInventory(Actor owner, Form hearthfireMilk, FormList basicMilkList, Bool diagnostic) Global
    If !diagnostic
        Return
    EndIf
    Int listSize = 0
    If basicMilkList != None
        listSize = basicMilkList.GetSize()
    EndIf
    Report(True, "normal milk sources | HearthFires resolved=" + (hearthfireMilk != None) + " count=" + GetOwnedCount(owner, hearthfireMilk) + " | MME basic list size=" + listSize)
    Int index = 0
    While basicMilkList != None && index < basicMilkList.GetSize()
        Form basicMilk = basicMilkList.GetAt(index)
        If basicMilk != None
            Report(True, "MME basic[" + index + "] " + basicMilk.GetName() + " [form " + basicMilk.GetFormID() + "] count=" + GetOwnedCount(owner, basicMilk))
        Else
            Report(True, "MME basic[" + index + "] failed to resolve")
        EndIf
        index += 1
    EndWhile
EndFunction

; Stage three transfers exactly one item and verifies that EquipItem consumed it.
Bool Function ProcessNativeConsumption(Actor giver, Actor target, Form selectedItem, String selectedType, MilkQUEST milkController, Bool diagnostic, Bool dialogueRequest = False, Bool easyModeSupply = False, Bool establishedMilkmaid = True, Bool actionRequest = False) Global
    ; Phase 1: revalidate references, membership, and inventory immediately before
    ; committing. Eligibility may have changed since the dialogue/action check.
    If giver == None || target == None || selectedItem == None
        Report(diagnostic, "transfer failed: missing giver, target, or item")
        Return False
    EndIf
    If MMEForcedMilkDrink.RejectMannequin(target, True)
        If easyModeSupply
            giver.RemoveItem(selectedItem, 1, True)
        EndIf
        Return False
    EndIf
    If establishedMilkmaid && !MMEArmorScript.IsMMEMilkMaid(target, milkController)
        If easyModeSupply
            giver.RemoveItem(selectedItem, 1, True)
        EndIf
        Report(diagnostic, "transfer rejected: target is no longer an MME Milkmaid")
        Return False
    EndIf

    Int giverBefore = giver.GetItemCount(selectedItem)
    Int targetBefore = target.GetItemCount(selectedItem)
    If giverBefore < 1
        If easyModeSupply
            MMELog.Alarm("[MME Extensions Dialogue] FAILURE: Easy Mode temporary Jug disappeared before transfer")
        EndIf
        Report(diagnostic, "transfer failed: selected item is no longer in player inventory")
        Return False
    ElseIf !establishedMilkmaid && !MMENPCDrinkDialogue.IsEligible(target, milkController, diagnostic)
        If easyModeSupply
            giver.RemoveItem(selectedItem, 1, True)
        EndIf
        Report(diagnostic, "transfer rejected: target is no longer an eligible adult non-Milkmaid")
        Return False
    EndIf

    ; Dialogue receiver Drink runs after the spoken response but before the
    ; potion is equipped. Completing it first prevents the native MME
    ; fullness/reaction animation from competing for the same actor graph.
    Bool receiverDrinkStarted = False
    If dialogueRequest
        TraceDialogueTiming("04A receiver Drink dispatch", target)
        If establishedMilkmaid
            receiverDrinkStarted = StartDrinkAnimation(target, selectedItem, diagnostic)
        Else
            receiverDrinkStarted = MMENPCDrinkDialogue.PlayDrink(target, diagnostic)
        EndIf
        If receiverDrinkStarted
            TraceDialogueTiming("04B receiver Drink accepted", target)
            If establishedMilkmaid
                FinishDrinkAnimation(target, receiverDrinkStarted, diagnostic)
            EndIf
            TraceDialogueTiming("04C receiver Drink complete", target)
        Else
            TraceDialogueTiming("04B receiver Drink skipped or rejected", target)
        EndIf
    EndIf

    Float lactacidBefore = 0.0
    If establishedMilkmaid
        lactacidBefore = MME_Storage.getLactacidCurrent(target)
    EndIf
    ; Phase 2: transfer one item and verify both inventories. Any partial transfer
    ; is rolled back before consumption or extension effects are attempted.
    giver.RemoveItem(selectedItem, 1, True, target)
    Int giverAfterTransfer = giver.GetItemCount(selectedItem)
    Int targetAfterTransfer = target.GetItemCount(selectedItem)

    If giverAfterTransfer != giverBefore - 1 || targetAfterTransfer != targetBefore + 1
        If giverAfterTransfer == giverBefore - 1 && targetAfterTransfer == targetBefore
            giver.AddItem(selectedItem, 1, True)
        ElseIf targetAfterTransfer > targetBefore
            target.RemoveItem(selectedItem, 1, True, giver)
        EndIf
        If easyModeSupply && giver.GetItemCount(selectedItem) > 0
            giver.RemoveItem(selectedItem, 1, True)
        EndIf
        If easyModeSupply
            MMELog.Alarm("[MME Extensions Dialogue] FAILURE: Easy Mode temporary Jug transfer failed and cleanup was attempted")
        EndIf
        Report(diagnostic, "transfer failed; rollback attempted | player " + giverBefore + " -> " + giver.GetItemCount(selectedItem) + " | target " + targetBefore + " -> " + target.GetItemCount(selectedItem))
        Return False
    EndIf

    Report(diagnostic, "transferred one " + selectedType + " milk to " + GetActorName(target) + "; native consume attempted")
    ; Phase 3: mark the corresponding DLL potion event for suppression, then use
    ; EquipItem so Skyrim/MME execute the real native potion effects.
    ; The native equip observer will see this consumption. Mark it so the already
    ; tested dialogue pipeline remains the sole owner of these extension effects.
    StorageUtil.SetFloatValue(target, "MMEExtensions.NPCDrink.SuppressTime", Utility.GetCurrentRealTime())
    StorageUtil.SetIntValue(target, "MMEExtensions.NPCDrink.SuppressForm", selectedItem.GetFormID())
    If selectedType == "Lactacid" && !MMEArmorScript.IsMMEMilkMaid(target, milkController)
        target.RemoveItem(selectedItem, 1, True, giver)
        MMELog.MasterDiagnostic("[MME Extensions Available Milk API] skip Lactacid: membership changed | actor=" + target)
        Return False
    EndIf
    target.EquipItem(selectedItem, False, True)
    TraceDialogueTiming("05 EquipItem requested", target)
    Utility.Wait(0.5)

    ; Phase 4: verify consumption by inventory delta. If Skyrim retained the item,
    ; return the transferred copy rather than silently duplicating or deleting it.
    Int targetAfterConsume = target.GetItemCount(selectedItem)
    If targetAfterConsume >= targetAfterTransfer
        ; The item is still present, so return the transferred copy to the giver.
        target.RemoveItem(selectedItem, 1, True, giver)
        If easyModeSupply && giver.GetItemCount(selectedItem) > 0
            giver.RemoveItem(selectedItem, 1, True)
            MMELog.Alarm("[MME Extensions Dialogue] FAILURE: Easy Mode temporary Jug was not consumed and was removed during recovery")
        EndIf
        Report(diagnostic, "consume failed; item returned | player " + giverBefore + " -> " + giver.GetItemCount(selectedItem))
        Return False
    EndIf

    Float lactacidAfter = lactacidBefore
    If establishedMilkmaid
        lactacidAfter = MME_Storage.getLactacidCurrent(target)
    EndIf
    If selectedType == "Lactacid"
        Report(diagnostic, GetActorName(target) + " consumed Lactacid | player " + giverBefore + " -> " + giver.GetItemCount(selectedItem) + " | MME Lactacid " + lactacidBefore + " -> " + lactacidAfter)
    Else
        Report(diagnostic, GetActorName(target) + " consumed " + selectedItem.GetName() + " | player " + giverBefore + " -> " + giver.GetItemCount(selectedItem) + " | native potion processed")
    EndIf
    TraceDialogueTiming("06 consumption verified", target)

    ; Phase 5: narration, animations, and modular Extensions effects run only
    ; after native consumption succeeded. Dialogue queues the player Give before
    ; slower milk/arousal reactions so it can begin as soon as the menu releases
    ; the player graph. The Skyrim.Net action has no menu boundary, so both
    ; protected gestures start together immediately after consumption is proven.
    String renderedReaction = ""
    If dialogueRequest
        ; The persistent coordinator emits failure-only alarms for broken queue
        ; state while treating normal gameplay safety rejections as diagnostics.
        MMEDebug.QueueDialogueMilkAnimations(giver, target)
        TraceDialogueTiming("11 Give sequence returned", target)
        If establishedMilkmaid
            renderedReaction = ApplyExtensionEffects(target, selectedItem, selectedType, diagnostic)
        Else
            renderedReaction = MMENPCDrinkDialogue.ApplyPostDrink(target, selectedItem, diagnostic)
        EndIf
        TraceDialogueTiming("12 extension effects complete", target)
    ElseIf actionRequest
        String actionGiveOwner = "SkyrimNetGiveMilk.Giver"
        String actionDrinkOwner = "SkyrimNetGiveMilk.Drinker"
        Bool actionGiveStarted = MMEMinorAnimations.StartGive(giver, actionGiveOwner, False, diagnostic)
        Bool actionDrinkStarted = False
        If establishedMilkmaid
            actionDrinkStarted = StartDrinkAnimation(target, selectedItem, diagnostic)
            renderedReaction = ApplyExtensionEffects(target, selectedItem, selectedType, diagnostic)
        Else
            actionDrinkStarted = MMEMinorAnimations.StartDrink(target, actionDrinkOwner, True, diagnostic)
            renderedReaction = MMENPCDrinkDialogue.ApplyPostDrink(target, selectedItem, diagnostic)
        EndIf

        Float actionDuration = JsonUtil.GetFloatValue("/MMEAlerts/Settings", "npcDrinkAnimationDuration", 3.0)
        If actionDuration < 0.0
            actionDuration = 0.0
        EndIf
        If actionGiveStarted || actionDrinkStarted
            Utility.Wait(actionDuration)
        EndIf
        If actionGiveStarted
            MMEMinorAnimations.Complete(giver, actionGiveOwner, "Skyrim.Net Give Milk giver", diagnostic)
        EndIf
        If actionDrinkStarted
            If establishedMilkmaid
                MMEDrinkAnimation.ResetAnimation(target, "NPC", diagnostic)
            Else
                MMEMinorAnimations.Complete(target, actionDrinkOwner, "Skyrim.Net Give Milk drinker", diagnostic)
            EndIf
        EndIf
    Else
        Bool animationStarted = StartDrinkAnimation(target, selectedItem, diagnostic)
        If establishedMilkmaid
            renderedReaction = ApplyExtensionEffects(target, selectedItem, selectedType, diagnostic)
        Else
            renderedReaction = MMENPCDrinkDialogue.ApplyPostDrink(target, selectedItem, diagnostic)
        EndIf
        FinishDrinkAnimation(target, animationStarted, diagnostic)
    EndIf
    MMEAlertsSkyrimNet.NarrateNPCMilkDrink(target, dialogueRequest, renderedReaction, False, establishedMilkmaid)
    Return True
EndFunction

Bool Function IsDialogueTimingTraceEnabled() Global
    Return MMELog.IsDiagnosticEnabled()
EndFunction

Function TraceDialogueTiming(String stage, Actor target = None) Global
    If !IsDialogueTimingTraceEnabled()
        Return
    EndIf
    Actor player = Game.GetPlayer()
    Float now = Utility.GetCurrentRealTime()
    Float selectedAt = StorageUtil.GetFloatValue(player, "MMEExtensions.DialogueMilk.SelectionTime", 0.0)
    String elapsed = "unavailable"
    If selectedAt > 0.0 && now >= selectedAt
        elapsed = "+" + (now - selectedAt) + "s"
    ElseIf stage == "02 INFO OnEnd"
        MMELog.Alarm("[MME Extensions Dialogue Timing] FAILURE: timing enabled but INFO OnBegin selection timestamp is missing")
    EndIf
    MMELog.Status("[MME Extensions Dialogue Timing] " + stage + " | " + elapsed + " | t=" + now + " | target=" + GetActorName(target))
EndFunction

; Stage four applies our modular extension effects and returns one factual,
; rendered reaction. The caller sends that same result to Skyrim.Net afterward.
String Function ApplyExtensionEffects(Actor target, Form selectedItem, String selectedType, Bool diagnostic) Global
    ; Each integration is intentionally independent. Milk, arousal, sound, and
    ; notification failures do not undo successful native potion consumption.
    If target == None || selectedItem == None
        Report(diagnostic, "effects failed: missing target or consumed item")
        Return ""
    EndIf

    Int drinkKind = 1
    If selectedType == "Lactacid"
        drinkKind = 2
    EndIf

    Float milkBefore = MME_Storage.getMilkCurrent(target)
    Float milkAdded = MMEMilkBoost.ApplyMilkDrinkBonusForActor(target, drinkKind, False)
    Float milkAfter = MME_Storage.getMilkCurrent(target)

    Int arousalBefore = MMEArousalBridge.GetCurrentArousal(target)
    Bool arousalSent = MMEArousalBridge.ApplyMilkDrinkArousalForActor(target, selectedItem, False)
    If arousalSent
        Utility.Wait(0.25)
    EndIf
    Int arousalAfter = MMEArousalBridge.GetCurrentArousal(target)

    Int moanResult = MMEMilkDrinkEffects.PlayDrinkReaction(target, False)
    String renderedReaction = MMENPCDrinkDialogue.BuildDrinkReaction(target, selectedItem, True, milkAdded, arousalSent)
    MMEDrinkTracker.ShowNPCDrinkNotification(target, selectedItem, milkAdded, arousalSent, renderedReaction)
    String arousalResult = "off/unavailable"
    If arousalSent
        arousalResult = arousalBefore + " -> " + arousalAfter
    ElseIf MMEArousalBridge.IsAvailable() && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMilkDrinkArousal", 1) == 1
        arousalResult = "not applied"
    EndIf
    String moanResultText = "off"
    If moanResult > 0
        moanResultText = "played"
    ElseIf moanResult < 0
        moanResultText = "failed"
    EndIf

    Report(diagnostic, "effects " + GetActorName(target) + " | milk " + milkBefore + " -> " + milkAfter + " (+" + milkAdded + ") | arousal " + arousalResult + " | moan " + moanResultText)
    Return renderedReaction
EndFunction

; Starts MME's visible Lactacid reaction as soon as consumption is confirmed.
Bool Function StartDrinkAnimation(Actor target, Form drinkItem, Bool diagnostic) Global
    Bool animDiagnostic = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMilkDrinkAnimationDiagnostic", 0) == 1
    String drinkLabel = ""
    If drinkItem != None
        drinkLabel = drinkItem.GetName()
    EndIf
    If drinkLabel == ""
        drinkLabel = "<unnamed>"
    EndIf
    Return MMEDrinkAnimation.StartDrinkAnimation(target, "enableNPCDrinkAnimation", "npcDrinkAnimationDuration", "NPC", drinkLabel, animDiagnostic)
EndFunction

; Holds MME's original Lactacid/New Milkmaid reaction for its configured duration.
Function FinishDrinkAnimation(Actor target, Bool animationStarted, Bool diagnostic) Global
    Bool animDiagnostic = JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMilkDrinkAnimationDiagnostic", 0) == 1
    MMEDrinkAnimation.FinishDrinkAnimation(target, animationStarted, "npcDrinkAnimationDuration", "NPC", animDiagnostic)
EndFunction

Int Function GetOwnedCount(Actor owner, Form item) Global
    If owner == None || item == None
        Return 0
    EndIf
    Return owner.GetItemCount(item)
EndFunction

Int Function CountOwnedFromList(Actor owner, FormList items) Global
    If owner == None || items == None
        Return 0
    EndIf
    Int total = 0
    Int index = 0
    While index < items.GetSize()
        Form item = items.GetAt(index)
        If item != None
            total += owner.GetItemCount(item)
        EndIf
        index += 1
    EndWhile
    Return total
EndFunction

Form Function FindFirstOwnedFromList(Actor owner, FormList items) Global
    If owner == None || items == None
        Return None
    EndIf
    Int index = 0
    While index < items.GetSize()
        Form item = items.GetAt(index)
        If item != None && owner.GetItemCount(item) > 0
            Return item
        EndIf
        index += 1
    EndWhile
    Return None
EndFunction

String Function GetActorName(Actor target) Global
    If target == None
        Return "<no actor>"
    EndIf
    String result = target.GetDisplayName()
    If result == ""
        ActorBase baseInfo = target.GetLeveledActorBase()
        If baseInfo != None
            result = baseInfo.GetName()
        EndIf
    EndIf
    If result == ""
        result = "Unknown actor"
    EndIf
    Return result
EndFunction

Function Report(Bool showNotification, String reportText) Global
    MMELog.Diagnostic("[MME Extensions Dialogue] " + reportText)
    If showNotification
        Debug.Notification(MMELocalization.Text("Dialogue Debug: ") + reportText)
    EndIf
EndFunction
