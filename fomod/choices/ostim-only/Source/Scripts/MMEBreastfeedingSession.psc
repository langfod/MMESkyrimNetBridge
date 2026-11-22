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

Function ShowSelectedPair()
    EffectShader shader = Game.GetFormFromFile(0x000FA4, "MMEAlert.esp") as EffectShader
    If shader != None
        shader.Play(SourceActor, 5.0)
        shader.Play(DrinkerActor, 5.0)
    Else
        MMEShoutBreastfeedingBridge.Alarm(SourceActor, "selection shader missing")
    EndIf
    MMELog.MasterDiagnostic("[MME Group Shout] pair indicator | cast=" + CastID + " | slot=" + Slot)
EndFunction

Function OnRequestStarted()
    Int startedRequest = RequestID
    If GetBreastfeedingRequestState(startedRequest) == "started" && !Highlighted
        Highlighted = True
        If GetBreastfeedingRequestBackend(RequestID) == "OStim" && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableShoutFemaleStripping", 1) == 1
            StripFemale(SourceActor)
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
        Armor torso = target.GetWornForm(4) as Armor
        If torso != None && RemovedTorso == None && OUndress.CanUndress(torso)
            RemovedTorso = torso
            CheckTorso = True
            target.UnequipItem(torso, False, True)
            MMELog.MasterDiagnostic("[MME Group Shout] feeder torso removal | actor=" + target + " | before=" + torso + " | after=" + target.GetWornForm(4))
        Else
            MMELog.MasterDiagnostic("[MME Group Shout] feeder torso skipped | actor=" + target + " | worn=" + torso)
        EndIf
    EndIf
EndFunction

Armor RemovedTorso
Bool CheckTorso

Function ObserveFeederTorso()
    If CheckTorso && SourceActor != None
        CheckTorso = False
        MMELog.MasterDiagnostic("[MME Group Shout] feeder torso during scene | actor=" + SourceActor + " | worn=" + SourceActor.GetWornForm(4))
    EndIf
EndFunction

Function RestoreFeederTorso()
    Armor original = RemovedTorso
    Actor feeder = SourceActor
    If original == None || feeder == None
        Return
    EndIf
    RemovedTorso = None
    CheckTorso = False
    If feeder.GetItemCount(original) > 0 && feeder.GetWornForm(4) == None
        Int mask = original.GetSlotMask()
        Int equipmentSlot = 30
        While equipmentSlot <= 61
            Int bit = Armor.GetMaskForSlot(equipmentSlot)
            If Math.LogicalAnd(mask, bit) != 0 && feeder.GetWornForm(bit) != None
                MMELog.MasterDiagnostic("[MME Group Shout] feeder redress skipped | occupied slot=" + equipmentSlot + " | actor=" + feeder)
                Return
            EndIf
            equipmentSlot += 1
        EndWhile
        feeder.EquipItem(original, False, True)
    EndIf
    MMELog.MasterDiagnostic("[MME Group Shout] feeder torso cleanup | actor=" + feeder + " | original=" + original + " | worn=" + feeder.GetWornForm(4))
EndFunction

Float LastFailureTime = -100.0
Function AlarmActive(String failure)
    Float now = Utility.GetCurrentRealTime()
    If now < LastFailureTime || now - LastFailureTime >= 60.0
        LastFailureTime = now
        MMELog.Alarm("[MME Group Shout] FAILURE | operation=scene lifecycle | cast=" + CastID + " | slot=" + Slot + " | request=" + RequestID + " | thread=" + GetOwnedThread() + " | source=" + SourceActor + " | drinker=" + DrinkerActor + " | reason=" + failure)
    EndIf
EndFunction
