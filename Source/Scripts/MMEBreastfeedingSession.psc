Scriptname MMEBreastfeedingSession extends MMEDebug

; Each persistent worker inherits the proven backend transaction, not a copy.
Int Property Slot Auto
Actor Property SourceActor Auto Hidden
Actor Property DrinkerActor Auto Hidden
Int Property CastID Auto Hidden
Int Property RequestID Auto Hidden
Int Property Epoch Auto Hidden
Bool Property LeadSource Auto Hidden
Bool Property LeadDrinker Auto Hidden
Bool Property Highlighted Auto Hidden
Bool Property PreparationHeld Auto Hidden
Bool Property PreparationReady Auto Hidden
Bool Property PreparationFailed Auto Hidden
Float Property PreparationDeadline Auto Hidden
Float Property LeadUntil Auto Hidden
Int Property SourcePreparationRequest Auto Hidden
Int Property DrinkerPreparationRequest Auto Hidden

Event OnInit()
    ; No global completion observers: the main service forwards exact threads.
EndEvent

Bool Function IsGroupSession()
    Return True
EndFunction

Function RequestWatchdog()
    MMEGroupShoutController group = MMEGroupShoutController.Get()
    If group != None
        group.Schedule()
    EndIf
EndFunction

Function OnRequestStarted()
    Int startedRequest = RequestID
    If GetBreastfeedingRequestState(startedRequest) == "started" && !Highlighted
        Highlighted = True
        EffectShader shader = Game.GetFormFromFile(0x000FE68C, "Skyrim.esm") as EffectShader
        If shader != None
            shader.Play(SourceActor, 5.0)
            shader.Play(DrinkerActor, 5.0)
        Else
            MMEShoutBreastfeedingBridge.Alarm(SourceActor, "red shader missing")
        EndIf
        If GetBreastfeedingRequestBackend(RequestID) == "OStim" && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableShoutFemaleStripping", 1) == 1
            StripFemale(SourceActor)
            If RequestID == startedRequest && GetBreastfeedingRequestState(startedRequest) == "started"
                StripFemale(DrinkerActor)
            EndIf
        EndIf
        If RequestID != startedRequest || GetBreastfeedingRequestState(startedRequest) != "started"
            Return
        EndIf
        MMELog.MasterDiagnostic("[MME Group Shout] confirmed | cast=" + CastID + " | slot=" + Slot + " | request=" + RequestID + " | thread=" + GetOwnedThread() + " | source=" + SourceActor + " | drinker=" + DrinkerActor)
    EndIf
EndFunction

Function StripFemale(Actor target)
    If target == None || GetBreastfeedingRequestState(RequestID) != "started"
        Return
    EndIf
    ActorBase baseInfo = target.GetLeveledActorBase()
    If baseInfo != None && baseInfo.GetSex() == 1 && MMEOStimIntegration.OwnsManualThreadForActors(GetOwnedThread(), SourceActor, DrinkerActor) && MMELockProtection.EnsureActor(target) && MMEShoutBreastfeedingBridge.CanStrip(target)
        ; OStim owns exclusion checks, removed-item tracking and redressing.
        OActor.Undress(target)
        MMELog.MasterDiagnostic("[MME Group Shout] female strip delegated | cast=" + CastID + " | actor=" + target)
    EndIf
EndFunction

Float LastFailureTime = -100.0
Function AlarmActive(String failure)
    Float now = Utility.GetCurrentRealTime()
    If now < LastFailureTime || now - LastFailureTime >= 60.0
        LastFailureTime = now
        MMELog.Alarm("[MME Group Shout] FAILURE | operation=scene lifecycle | cast=" + CastID + " | slot=" + Slot + " | request=" + RequestID + " | thread=" + GetOwnedThread() + " | source=" + SourceActor + " | drinker=" + DrinkerActor + " | reason=" + failure)
    EndIf
EndFunction
