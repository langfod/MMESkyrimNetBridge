Scriptname sslThreadModel extends Quest

Int Property tid Auto
Actor[] Property Positions Auto
sslBaseAnimation Property Animation Auto Hidden

Int Function AddActor(Actor actorRef, Bool isVictim = False, sslBaseVoice voice = None, Bool forceSilent = False)
    Return -1
EndFunction

Function SetAnimations(sslBaseAnimation[] animations)
EndFunction

Function SetHook(String hookName)
EndFunction

sslThreadController Function StartThread()
    Return None
EndFunction

Function Initialize()
EndFunction

Bool Function HasTag(String tag)
    Return False
EndFunction

; Verified against original SexLab 1.66d source.
Function SetNoStripping(Actor ActorRef)
EndFunction

; Verified against standard SexLab 1.66d; pass the argument explicitly.
Function DisableBedUse(Bool disabling = True)
EndFunction
Function DisableLeadIn(Bool disabling = True)
EndFunction
