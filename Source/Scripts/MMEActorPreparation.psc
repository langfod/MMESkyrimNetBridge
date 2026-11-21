Scriptname MMEActorPreparation Hidden

; Reusable, opt-in actor preparation. Gentle never interrupts; aggressive stops
; basic activities only. This API owns its hold and releases only matching owners.
String Function OwnerKey() Global
    Return "MMEExtensions.ActorPreparation.Owner"
EndFunction
String Function RequestKey() Global
    Return "MMEExtensions.ActorPreparation.Request"
EndFunction
String Function ActorsKey() Global
    Return "MMEExtensions.ActorPreparation.Actors"
EndFunction
Package Function HoldPackage() Global
    Return Game.GetFormFromFile(0xB16, "MMEAlert.esp") as Package
EndFunction
String Function BlockReason(Actor target, Bool aggressive = False, String owner = "") Global
    MilkQUEST milk = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    If owner != "" && StorageUtil.GetStringValue(target, OwnerKey(), "") == owner
        Return MMEAnimationSafety.GetOwnedPreparationBlockReason(target, milk, owner)
    EndIf
    Return MMEAnimationSafety.GetPreparationBlockReason(target, milk, aggressive)
EndFunction
Int Function Begin(Actor target, String owner, Bool aggressive = False, Bool standingOnly = False) Global
    If target == None || owner == ""
        Return 0
    EndIf
    String blocked = BlockReason(target, aggressive)
    If blocked != "" || StorageUtil.GetStringValue(target, OwnerKey(), "") != ""
        MMELog.MasterDiagnostic("[MME Actor Preparation] blocked | actor=" + target + " | owner=" + owner + " | reason=" + blocked)
        Return 0
    EndIf
    Package hold = HoldPackage()
    If hold == None
        Alarm(target, "actor preparation hold package missing")
        Return 0
    EndIf
    StorageUtil.SetStringValue(target, OwnerKey(), owner)
    StorageUtil.FormListAdd(None, ActorsKey(), target, False)
    If StorageUtil.GetStringValue(target, OwnerKey(), "") != owner
        Return 0
    EndIf
    ; Cancel known short drink/give animations through their actual owner. Their
    ; delayed completion now sees lost ownership and cannot reset the new scene.
    String basicOwner = MMEAnimationSafety.GetOwner(target)
    If aggressive && MMEAnimationSafety.IsBasicActivityOwner(basicOwner)
        MMEMinorAnimations.Cancel(target, basicOwner, "Ordinary activity takeover", False)
    EndIf
    blocked = BlockReason(target, aggressive)
    If blocked != ""
        Release(target, owner, blocked)
        Return 0
    EndIf
    If !MMEAnimationSafety.TryAcquire(target, owner)
        Release(target, owner, "cooperative ownership unavailable")
        Return 0
    EndIf
    If target != Game.GetPlayer()
        ActorUtil.AddPackageOverride(target, hold, 50, 1)
        target.EvaluatePackage()
    EndIf
    ; A standing reservation already owns the actor and needs no native idle exit.
    Int request = 2147483647
    If !standingOnly
        request = MMEExtensionsNative.BeginActorPreparation(target, aggressive)
    EndIf
    StorageUtil.SetIntValue(target, RequestKey(), request)
    If request <= 0
        Alarm(target, "native actor preparation request unavailable")
        Release(target, owner, "native request rejected")
        Return 0
    EndIf
    MMELog.MasterDiagnostic("[MME Actor Preparation] requested | actor=" + MMEMinorAnimations.GetActorName(target) + " " + target + " | owner=" + owner + " | aggressive=" + aggressive + " | sit=" + target.GetSitState() + " | request=" + request)
    Return request
EndFunction
; 0 waiting, 1 ready, negative blocked/cancelled. No independent polling timer.
Int Function GetReadiness(Actor target, String owner, Int request) Global
    If target == None || request <= 0 || StorageUtil.GetStringValue(target, OwnerKey(), "") != owner || StorageUtil.GetIntValue(target, RequestKey(), 0) != request
        Return -1
    EndIf
    Int nativeState = 1
    If request != 2147483647
        nativeState = MMEExtensionsNative.GetActorPreparationState(request)
    EndIf
    If nativeState <= 0
        Return nativeState
    EndIf
    String blocked = BlockReason(target, True, owner)
    If blocked != ""
        MMELog.MasterDiagnostic("[MME Actor Preparation] readiness blocked | actor=" + target + " | owner=" + owner + " | reason=" + blocked)
        Return -2
    EndIf
    If target.GetSitState() != 0
        Return 0
    EndIf
    Return 1
EndFunction
; Release the animation lock only at this caller's individual backend handoff.
; The AI hold stays until the framework transaction ends or fails.
Function Handoff(Actor target, String owner) Global
    If target != None && StorageUtil.GetStringValue(target, OwnerKey(), "") == owner
        MMEAnimationSafety.Release(target, owner)
    EndIf
EndFunction
Function Release(Actor target, String owner, String reason = "finished") Global
    If target == None || owner == "" || StorageUtil.GetStringValue(target, OwnerKey(), "") != owner
        Return
    EndIf
    Int request = StorageUtil.GetIntValue(target, RequestKey(), 0)
    If request > 0 && request != 2147483647
        MMEExtensionsNative.ForgetActorPreparation(request)
    EndIf
    MMEAnimationSafety.Release(target, owner)
    StorageUtil.UnsetIntValue(target, RequestKey())
    StorageUtil.UnsetStringValue(target, OwnerKey())
    StorageUtil.FormListRemove(None, ActorsKey(), target, True)
    Package hold = HoldPackage()
    If hold != None && target != Game.GetPlayer()
        ActorUtil.RemovePackageOverride(target, hold)
        ClearPatronTravel(target)
        target.EvaluatePackage()
    EndIf
    MMELog.MasterDiagnostic("[MME Actor Preparation] released | actor=" + target + " | owner=" + owner + " | request=" + request + " | reason=" + reason)
EndFunction
Function Recover() Global
    Int index = StorageUtil.FormListCount(None, ActorsKey()) - 1
    While index >= 0
        Actor target = StorageUtil.FormListGet(None, ActorsKey(), index) as Actor
        If target != None
            Release(target, StorageUtil.GetStringValue(target, OwnerKey(), ""), "load recovery")
        Else
            StorageUtil.FormListRemoveAt(None, ActorsKey(), index)
        EndIf
        index -= 1
    EndWhile
EndFunction

Function RecoverPatronHolds() Global
    Actor playerActor = Game.GetPlayer()
    Int index = StorageUtil.FormListCount(None, ActorsKey()) - 1
    While index >= 0
        Actor target = StorageUtil.FormListGet(None, ActorsKey(), index) as Actor
        If target != None
            String owner = StorageUtil.GetStringValue(target, OwnerKey(), "")
            If StringUtil.Find(owner, "PatronEncounter.") == 0
                If target != playerActor
                    MMEMinorAnimations.ReleaseMovement(target, owner)
                EndIf
                MMEFullnessState.Block(target, owner, False)
                Release(target, owner, "stale patron offer on load")
            EndIf
        EndIf
        index -= 1
    EndWhile
EndFunction

Function Alarm(Actor target, String reason) Global
    String alarmKey = "MMEExtensions.ActorPreparation.Alarm." + reason
    Float now = Utility.GetCurrentRealTime()
    Float last = StorageUtil.GetFloatValue(None, alarmKey, -100.0)
    If now < last || now - last >= 60.0
        StorageUtil.SetFloatValue(None, alarmKey, now)
        MMELog.Alarm("[MME Actor Preparation] FAILURE | actor=" + target + " | reason=" + reason)
    EndIf
EndFunction

; SexLab assigns the thread before walking actors to its center. Drop only
; this owner's temporary AI package at commit; retain reservation/request data.
Bool Function ReleaseFrameworkHold(Actor target, String owner) Global
    If target == None || owner == "" || StorageUtil.GetStringValue(target, OwnerKey(), "") != owner
        Return False
    EndIf
    Package hold = HoldPackage()
    If hold == None
        Alarm(target, "framework handoff hold package missing")
        Return False
    EndIf
    If target != Game.GetPlayer()
        ActorUtil.RemovePackageOverride(target, hold)
        target.EvaluatePackage()
    EndIf
    MMELog.MasterDiagnostic("[MME Actor Preparation] framework owns approach | actor=" + target + " | owner=" + owner)
    Return True
EndFunction

Bool Function HoldForSocialPresentation(Actor target, String owner) Global
    If target == None || owner == "" || StorageUtil.GetStringValue(target, OwnerKey(), "") != owner || !MMEAnimationSafety.Owns(target, owner)
        Return False
    EndIf
    If target == Game.GetPlayer()
        Return True
    EndIf
    Package hold = HoldPackage()
    If hold == None
        Return False
    EndIf
    ActorUtil.RemovePackageOverride(target, hold)
    ActorUtil.AddPackageOverride(target, hold, 50, 1)
    ClearPatronTravel(target)
    target.EvaluatePackage()
    MMELog.MasterDiagnostic("[MME Actor Preparation] presentation package requested | actor=" + target + " | owner=" + owner)
    Return True
EndFunction

; Social interactions may end furniture/ordinary idles, never external scenes.
; Existing gentle/aggressive callers retain their original contracts.
String Function SocialBlockReason(Actor target, String owner = "") Global
    If target == None
        Return "actor missing"
    EndIf
    If target.GetSleepState() != 0
        Return "sleeping"
    EndIf
    If target.GetCurrentScene() != None || target.IsInDialogueWithPlayer()
        Return "dialogue or scene active"
    EndIf
    Return BlockReason(target, True, owner)
EndFunction
Function ClearPatronTravel(Actor target) Global
    Package travel = StorageUtil.GetFormValue(target, "MMEExtensions.ActorPreparation.PatronTravel") as Package
    If travel != None
        ActorUtil.RemovePackageOverride(target, travel)
        StorageUtil.UnsetFormValue(target, "MMEExtensions.ActorPreparation.PatronTravel")
    EndIf
EndFunction

Bool Function BeginPatronTravel(Actor target, String owner, Package travel) Global
    If target == None || travel == None || StorageUtil.GetStringValue(target, OwnerKey(), "") != owner || !MMEAnimationSafety.Owns(target, owner)
        Return False
    EndIf
    Package hold = HoldPackage()
    If hold == None
        Return False
    EndIf
    StorageUtil.SetFormValue(target, "MMEExtensions.ActorPreparation.PatronTravel", travel)
    ActorUtil.AddPackageOverride(target, travel, 51, 1)
    ActorUtil.RemovePackageOverride(target, hold)
    target.EvaluatePackage()
    Return True
EndFunction

Int Function BeginSocial(Actor target, String owner, Bool preferStanding = False) Global
    If SocialBlockReason(target) != ""
        Return 0
    EndIf
    Bool seated = target.GetSitState() != 0
    String standingBlock = ""
    If !seated
        standingBlock = BlockReason(target, False)
    EndIf
    Bool needsInterruption = seated || standingBlock != ""
    If preferStanding && needsInterruption
        MMELog.MasterDiagnostic("[MME Actor Preparation] standing path fallback | actor=" + target + " | owner=" + owner + " | seated=" + seated + " | reason=" + standingBlock)
    EndIf
    If preferStanding && !needsInterruption
        Int reservation = Begin(target, owner, False, True)
        If reservation > 0
            Return reservation
        EndIf
        If SocialBlockReason(target) != ""
            Return 0
        EndIf
        needsInterruption = True
    EndIf
    Return Begin(target, owner, needsInterruption)
EndFunction
