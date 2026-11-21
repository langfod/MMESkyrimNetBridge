Scriptname MMEPatronFeedingSession extends MMEDebug

Event OnInit()
    ConfigureSessionSlot(16)
EndEvent

Function RequestWatchdog()
    RegisterForSingleUpdate(0.5)
EndFunction

Event OnUpdate()
    HandleWatchdogUpdate()
EndEvent
