Scriptname MMEBreastfeedingShoutEffect extends ActiveMagicEffect
Int Property Tier = 1 Auto
Bool Property CoreVoice = False Auto

Event OnEffectStart(Actor akTarget, Actor akCaster)
    MMELog.MasterDiagnostic("[MME Shout BF] target effect received | caster=" + akCaster + " | target=" + akTarget + " | tier=" + Tier)
    If akCaster != Game.GetPlayer()
        Return
    EndIf
    If Tier == 3 && MMEShoutBreastfeedingBridge.IsEnabled()
        ; Give the spoken Ro its beat independently of wind and pair selection.
        RegisterForSingleUpdate(0.4)
    EndIf
    If CoreVoice
        ; Self-delivered tier effects identify charge reliably, even on a miss.
        MMEShoutBreastfeedingBridge.PlayCastMoan(Tier)
        akCaster.SendModEvent("MMEMimicChorusReleased", "", Tier)
        If Tier == 1
            ; Preserve the original aimed projectile and its actor-hit behavior.
            Spell relay = Game.GetFormFromFile(0x9E1, "MMEAlert.esp") as Spell
            If relay
                relay.Cast(akCaster)
            EndIf
        Else
            MMEGroupShoutController group = MMEGroupShoutController.Get()
            If group != None
                group.Cast(Tier)
            Else
                MMEShoutBreastfeedingBridge.Alarm(akCaster, "group controller missing")
            EndIf
        EndIf
    Else
        ; 1.6 hit-delivered target, also compatible with the legacy lesser power.
        MMEShoutBreastfeedingBridge.Begin(akTarget)
    EndIf
EndEvent

Event OnUpdate()
    If Tier == 3 && MMEShoutBreastfeedingBridge.IsEnabled()
        MMEShoutBreastfeedingBridge.PlayTierMoan(3)
    EndIf
EndEvent
