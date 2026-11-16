Scriptname MMEBreastfeedingShoutEffect extends ActiveMagicEffect

Event OnEffectStart(Actor akTarget, Actor akCaster)
    If akCaster == Game.GetPlayer()
        MMEShoutBreastfeedingBridge.Begin(akTarget)
    EndIf
EndEvent
