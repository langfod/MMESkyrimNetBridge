Scriptname MMEAutoRelief Hidden

; NPC-only extension of the existing delayed job. No independent polling/scanner.
; Phases: 1 dispatching, 2 patron queued, 3 feeding, 4 deferred decision,
; 5 deferred fallback. Original MME owns all milk writes.
String Function Root() Global
    Return "MME.AutoRelief."
EndFunction
Int Function Phase(Actor target) Global
    Return StorageUtil.GetIntValue(target, Root() + "Phase", 0)
EndFunction
Bool Function Current(Actor target, Int episode) Global
    Return target != None && Phase(target) > 0 && StorageUtil.GetIntValue(target, Root() + "Episode", 0) == episode && StorageUtil.GetIntValue(target, Root() + "Epoch", -1) == MMEExtensionsNative.GetMovementSlapSession()
EndFunction
Function Trace(Actor target, String detail) Global
    MMELog.MasterDiagnostic("[MME Auto Relief] actor=" + target + " | episode=" + StorageUtil.GetIntValue(target, Root() + "Episode", 0) + " | epoch=" + StorageUtil.GetIntValue(target, Root() + "Epoch", -1) + " | phase=" + Phase(target) + " | " + detail)
EndFunction
Function Alarm(Actor target, String reason) Global
    Int epoch = MMEExtensionsNative.GetMovementSlapSession()
    String alarmKey = Root() + "Alarm." + reason
    If StorageUtil.GetIntValue(target, alarmKey, -1) != epoch
        StorageUtil.SetIntValue(target, alarmKey, epoch)
        MMELog.Alarm("[MME Auto Relief] FAILURE | actor=" + target + " | episode=" + StorageUtil.GetIntValue(target, Root() + "Episode", 0) + " | token=" + StorageUtil.GetIntValue(target, Root() + "Token", 0) + " | reason=" + reason)
    EndIf
EndFunction
Int Function Chance() Global
    Int value = JsonUtil.GetIntValue("/MMEAlerts/Settings", "autoSelfMilkingPatronChance", 50)
    If value < 0
        Return 0
    ElseIf value > 100
        Return 100
    EndIf
    Return value
EndFunction
Bool Function ChoosePatron(Int percent, Int draw) Global
    Return percent >= 100 || (percent > 0 && draw <= percent)
EndFunction
Bool Function Available() Global
    Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enablePatronEncounters", 1) == 1 && MMEPatronEncounterAPI.GetAPIVersion() >= 2 && MMEPatronEncounterAPI.Get() != None
EndFunction
String Function BlockReason(Actor target) Global
    If !MMEAlertsController.IsExtensionsEnabled() || !MMESelfMilking.IsAutoEnabled()
        Return "automatic relief disabled"
    EndIf
    String reason = MMESelfMilking.GetInvalidReason(target, False, True, True)
    If reason != ""
        Return reason
    EndIf
    If target.IsChild() || target.IsDeleted()
        Return "actor unavailable"
    EndIf
    If MMEAlertsController.IsMilkmaidCreationPending(target)
        Return "maid conversion active"
    EndIf
    If MMEPatronEncounterCoordinator.Reserved(target)
        Return "another encounter reserved actor"
    EndIf
    Return MMEActorPreparation.SocialBlockReason(target)
EndFunction
Function Clear(Actor target, String reason) Global
    Trace(target, "cleanup | reason=" + reason)
    StorageUtil.FormListRemove(None, Root() + "Actors", target, True)
    StorageUtil.UnsetIntValue(target, Root() + "Phase")
    StorageUtil.UnsetIntValue(target, Root() + "Epoch")
    StorageUtil.UnsetIntValue(target, Root() + "Token")
    StorageUtil.UnsetIntValue(target, Root() + "Choice")
    StorageUtil.UnsetIntValue(target, Root() + "Fallback")
    StorageUtil.UnsetIntValue(target, Root() + "Started")
    StorageUtil.UnsetFloatValue(target, Root() + "Wake")
    StorageUtil.UnsetFloatValue(target, Root() + "Expires")
    ; Episode generation is intentionally retained: an old callback cannot alias a new job.
EndFunction
Function Begin(Actor target) Global
    If target == None || target == Game.GetPlayer()
        Return
    EndIf
    If Phase(target) > 0
        If Current(target, StorageUtil.GetIntValue(target, Root() + "Episode", 0))
            Trace(target, "skip | duplicate delayed episode")
            Return
        EndIf
        Clear(target, "expired runtime record")
    EndIf
    String reason = BlockReason(target)
    If reason != ""
        Trace(target, "skip | " + reason)
        Return
    EndIf
    Int episode = StorageUtil.AdjustIntValue(target, Root() + "Episode", 1)
    StorageUtil.SetIntValue(target, Root() + "Epoch", MMEExtensionsNative.GetMovementSlapSession())
    StorageUtil.SetIntValue(target, Root() + "Phase", 1)
    StorageUtil.SetFloatValue(target, Root() + "Wake", Utility.GetCurrentRealTime() + 900.0)
    StorageUtil.FormListAdd(None, Root() + "Actors", target, False)
    Int percent = Chance()
    Int draw = -1
    Bool patron = False
    If Available() && percent > 0
        If percent < 100
            draw = Utility.RandomInt(1, 100)
        EndIf
        patron = ChoosePatron(percent, draw)
    EndIf
    StorageUtil.SetIntValue(target, Root() + "Choice", patron as Int)
    Trace(target, "decision | chance=" + percent + " | roll=" + draw + " | patron=" + patron + " | milk=" + StorageUtil.GetFloatValue(target, "MME.MilkMaid.MilkCount", -1.0) + "/" + StorageUtil.GetFloatValue(target, "MME.MilkMaid.MilkMaximum", -1.0))
    RunChoice(target, episode)
EndFunction
Function Defer(Actor target, Int phaseValue) Global
    If StorageUtil.GetFloatValue(target, Root() + "Expires", 0.0) <= 0.0
        StorageUtil.SetFloatValue(target, Root() + "Expires", Utility.GetCurrentRealTime() + 30.0)
        Trace(target, "deferred | menu owns focus")
    EndIf
    StorageUtil.SetIntValue(target, Root() + "Phase", phaseValue)
    StorageUtil.SetFloatValue(target, Root() + "Wake", Utility.GetCurrentRealTime() + 1.0)
EndFunction
Function RunChoice(Actor target, Int episode) Global
    If !Current(target, episode)
        Return
    EndIf
    If Utility.IsInMenuMode()
        Defer(target, 4)
        Return
    EndIf
    String reason = BlockReason(target)
    If reason != ""
        Clear(target, "choice canceled: " + reason)
        Return
    EndIf
    If StorageUtil.GetIntValue(target, Root() + "Choice", 0) == 0 || !Available()
        Fallback(target, episode, "ordinary route selected or patron unavailable")
        Return
    EndIf
    StorageUtil.SetIntValue(target, Root() + "Phase", 2)
    StorageUtil.SetFloatValue(target, Root() + "Wake", Utility.GetCurrentRealTime() + 900.0)
    StorageUtil.UnsetFloatValue(target, Root() + "Expires")
    Int token = MMEPatronEncounterAPI.RequestAutoPatronFeed(target, episode, MMEExtensionsNative.GetMovementSlapSession())
    If !Current(target, episode)
        Return
    EndIf
    Trace(target, "patron admission returned | token=" + token)
    If token > 0
        StorageUtil.SetIntValue(target, Root() + "Token", token)
    ElseIf Phase(target) == 2
        Fallback(target, episode, "patron request not queued")
    EndIf
EndFunction
Function Fallback(Actor target, Int episode, String reason) Global
    If !Current(target, episode) || StorageUtil.GetIntValue(target, Root() + "Started", 0) == 1
        Return
    EndIf
    If Utility.IsInMenuMode()
        Defer(target, 5)
        Return
    EndIf
    String blocked = BlockReason(target)
    If blocked != ""
        Clear(target, "fallback skipped: " + blocked)
        Return
    EndIf
    If StorageUtil.GetIntValue(target, Root() + "Fallback", 0) == 1
        Return
    EndIf
    StorageUtil.SetIntValue(target, Root() + "Fallback", 1)
    StorageUtil.SetIntValue(target, "MMEExtensions.AutoSelfMilking.Dispatched", 1)
    Bool accepted = MMESelfMilking.StartCompatible(target, False, True, True)
    Trace(target, "compatible self-milking dispatch | reason=" + reason + " | accepted=" + accepted + " | confirmation=MME start event")
    If !accepted
        StorageUtil.UnsetIntValue(target, "MMEExtensions.AutoSelfMilking.Dispatched")
        Alarm(target, "validated compatible self-milking rejected")
    EndIf
    Clear(target, "ordinary route handled")
EndFunction
Function Outcome(Actor target, Int episode, Int epoch, Int token, String stateValue, Bool feedingObserved, String reason) Global
    If !Current(target, episode) || epoch != MMEExtensionsNative.GetMovementSlapSession() || token <= 0
        Trace(target, "skip | stale outcome | token=" + token)
        Return
    EndIf
    Int expected = StorageUtil.GetIntValue(target, Root() + "Token", 0)
    If expected != 0 && expected != token
        Trace(target, "skip | wrong outcome token=" + token)
        Return
    EndIf
    StorageUtil.SetIntValue(target, Root() + "Token", token)
    Trace(target, "patron outcome | token=" + token + " | state=" + stateValue + " | feeding observed=" + feedingObserved + " | reason=" + reason)
    If stateValue == "started"
        StorageUtil.SetIntValue(target, Root() + "Started", 1)
        StorageUtil.SetIntValue(target, Root() + "Phase", 3)
        StorageUtil.SetFloatValue(target, Root() + "Wake", Utility.GetCurrentRealTime() + 900.0)
    ElseIf feedingObserved || StorageUtil.GetIntValue(target, Root() + "Started", 0) == 1 || stateValue == "completed"
        Clear(target, "feeding occurred, no second scene")
    ElseIf stateValue == "cancelled"
        StorageUtil.SetIntValue(target, Root() + "Phase", 5)
        StorageUtil.SetFloatValue(target, Root() + "Wake", Utility.GetCurrentRealTime() + 1.0)
        StorageUtil.SetFloatValue(target, Root() + "Expires", Utility.GetCurrentRealTime() + 30.0)
    Else
        Alarm(target, "unknown current patron outcome")
        Clear(target, "invalid outcome")
    EndIf
EndFunction
Float Function NextDeadline() Global
    Float nextAt = 0.0
    Int i = StorageUtil.FormListCount(None, Root() + "Actors") - 1
    While i >= 0
        Actor target = StorageUtil.FormListGet(None, Root() + "Actors", i) as Actor
        Float wake = StorageUtil.GetFloatValue(target, Root() + "Wake", 0.0)
        If wake > 0.0 && (nextAt <= 0.0 || wake < nextAt)
            nextAt = wake
        EndIf
        i -= 1
    EndWhile
    Return nextAt
EndFunction
Function Tick() Global
    Int i = StorageUtil.FormListCount(None, Root() + "Actors") - 1
    While i >= 0
        If i < StorageUtil.FormListCount(None, Root() + "Actors")
            Actor target = StorageUtil.FormListGet(None, Root() + "Actors", i) as Actor
            Int episode = StorageUtil.GetIntValue(target, Root() + "Episode", 0)
            Float now = Utility.GetCurrentRealTime()
            If !Current(target, episode)
                Clear(target, "expired runtime")
            ElseIf !MMESelfMilking.IsAutoEnabled() || !MMEAlertsController.IsExtensionsEnabled()
                Cancel(target, "automatic feature disabled")
            ElseIf now >= StorageUtil.GetFloatValue(target, Root() + "Wake", 0.0)
                Int activePhase = Phase(target)
                Float expires = StorageUtil.GetFloatValue(target, Root() + "Expires", 0.0)
                If expires > 0.0 && now > expires
                    Clear(target, "bounded defer expired")
                ElseIf activePhase == 4
                    RunChoice(target, episode)
                ElseIf activePhase == 5
                    Fallback(target, episode, "patron ended before feeding")
                Else
                    Alarm(target, "patron outcome lease expired")
                    Cancel(target, "lease expired, no unsafe fallback")
                EndIf
            EndIf
        EndIf
        i -= 1
    EndWhile
EndFunction
Function Cancel(Actor target, String reason) Global
    Int token = StorageUtil.GetIntValue(target, Root() + "Token", 0)
    If token > 0 && StorageUtil.GetIntValue(target, Root() + "Started", 0) == 0
        MMEPatronEncounterAPI.CancelEncounter(token)
    EndIf
    Clear(target, reason)
EndFunction
Function Reset(String reason) Global
    Int i = StorageUtil.FormListCount(None, Root() + "Actors") - 1
    While i >= 0
        Actor target = StorageUtil.FormListGet(None, Root() + "Actors", i) as Actor
        Cancel(target, reason)
        i -= 1
    EndWhile
EndFunction
Function Recover() Global
    Int i = StorageUtil.FormListCount(None, Root() + "Actors") - 1
    While i >= 0
        Actor target = StorageUtil.FormListGet(None, Root() + "Actors", i) as Actor
        If !Current(target, StorageUtil.GetIntValue(target, Root() + "Episode", 0))
            Clear(target, "load invalidated patron correlation")
        EndIf
        i -= 1
    EndWhile
EndFunction
String Function FullNotification(Actor target) Global
    String rendered = MMEFlavorText.Text("capacity_full_relief", MMESelfMilking.GetActorName(target) + "'s melons are full! She may seek relief soon.", target, "actor", MMESelfMilking.GetActorName(target))
    If StringUtil.GetLength(rendered) > 90
        Trace(target, "notification compacted | rendered text exceeded 90 characters")
        rendered = MMELocalization.Text("Her melons are full! She may seek relief soon.")
    EndIf
    Return rendered
EndFunction
