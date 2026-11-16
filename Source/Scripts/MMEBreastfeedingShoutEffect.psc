Scriptname MMEBreastfeedingShoutEffect extends ActiveMagicEffect

Event OnEffectStart(Actor akTarget, Actor akCaster)
    MMELog.MasterDiagnostic("[MME Shout BF] target effect received | caster=" + akCaster + " | target=" + akTarget)
    If akCaster == Game.GetPlayer()
        MMEShoutBreastfeedingBridge.Begin(akTarget)
    EndIf
EndEvent
