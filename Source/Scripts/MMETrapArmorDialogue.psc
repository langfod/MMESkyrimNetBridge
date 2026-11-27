Scriptname MMETrapArmorDialogue Hidden

Int Function GetLiveServiceState(Actor speaker) Global
    Actor playerActor = Game.GetPlayer()
    String reason = GetEligibilityFailure(speaker, playerActor)
    If reason != ""
        Trace("option unavailable | " + reason)
        Return 0
    EndIf
    Armor lockedArmor = MMETimedArmorLock.GetLockedArmor(playerActor)
    Int armorClass = MMETimedArmorLock.GetRegisteredArmorClass(lockedArmor)
    Trace("option available | speaker=" + GetActorName(speaker) + " | armor=" + lockedArmor.GetName() + " | class=" + armorClass)
    Return 1
EndFunction

Bool Function TryVendorRelease(Actor speaker) Global
    Trace("route=self | vendor=" + speaker + " | selected")
    Actor playerActor = Game.GetPlayer()
    String reason = GetEligibilityFailure(speaker, playerActor)
    If reason != ""
        Debug.Notification(MMELocalization.Text("The armor situation changed; no removal was attempted."))
        Trace("release rejected | " + reason)
        Return False
    EndIf
    Armor lockedArmor = MMETimedArmorLock.GetLockedArmor(playerActor)
    Int armorClass = MMETimedArmorLock.GetRegisteredArmorClass(lockedArmor)
    Trace("release starting | speaker=" + GetActorName(speaker) + " | armor=" + lockedArmor.GetName() + " | class=" + armorClass)
    If !MMETimedArmorLock.Release(playerActor, "Vendor Assistance")
        Alarm("vendor release failed | speaker=" + GetActorName(speaker) + " | armor=" + lockedArmor.GetName() + " | class=" + armorClass)
        Return False
    EndIf
    If MMETimedArmorLock.IsLocked(playerActor) || playerActor.IsEquipped(lockedArmor)
        Alarm("vendor release returned success but armor state remains active | armor=" + lockedArmor.GetName())
        Return False
    EndIf
    Trace("release complete | speaker=" + GetActorName(speaker) + " | armor=" + lockedArmor.GetName() + " | class=" + armorClass)
    Return True
EndFunction

String Function GetEligibilityFailure(Actor speaker, Actor playerActor) Global
    If !MMEAlertsController.IsExtensionsEnabled()
        Return "MME Extensions disabled"
    ElseIf speaker == None || playerActor == None
        Return "speaker or player missing"
    ElseIf !MMETimedArmorLock.IsLocked(playerActor)
        Return "player has no active timed armor bond"
    EndIf
    Armor lockedArmor = MMETimedArmorLock.GetLockedArmor(playerActor)
    If lockedArmor == None
        Alarm("active timed armor bond has no armor form")
        Return "locked armor missing"
    ElseIf !playerActor.IsEquipped(lockedArmor)
        Return "locked armor is no longer equipped"
    EndIf
    Int armorClass = MMETimedArmorLock.GetRegisteredArmorClass(lockedArmor)
    If !SupportedClass(armorClass)
        Alarm("active trap armor has unsupported class | armor=" + lockedArmor.GetName() + " | class=" + armorClass)
        Return "unsupported trap armor class"
    EndIf
    Return GetVendorFailure(speaker)
EndFunction

Function SyncVendorSwitch() Global
    GlobalVariable enabled = Game.GetFormFromFile(0xFDE, "MMEAlert.esp") as GlobalVariable
    If enabled != None
        enabled.SetValueInt(JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMMEExtensions", 1))
    EndIf
EndFunction

Bool Function SupportedClass(Int armorClass) Global
    Return armorClass >= 2 && armorClass <= 4
EndFunction

Bool Function ProfessionQualifies(Bool merchant, Bool smith, Bool alchemist, Bool wizard) Global
    Return merchant && (smith || alchemist || wizard)
EndFunction

String Function GetVendorFailure(Actor speaker) Global
    If !MMEAlertsController.IsExtensionsEnabled() || speaker == None
        Return "service unavailable"
    ElseIf speaker.IsDead() || speaker.IsDisabled()
        Return "vendor unavailable"
    EndIf
    Faction merchantFaction = Game.GetFormFromFile(0x051596, "Skyrim.esm") as Faction
    Faction blacksmithFaction = Game.GetFormFromFile(0x05091D, "Skyrim.esm") as Faction
    Faction apothecaryFaction = Game.GetFormFromFile(0x05091C, "Skyrim.esm") as Faction
    Faction courtWizardFaction = Game.GetFormFromFile(0x05091E, "Skyrim.esm") as Faction
    If merchantFaction == None || blacksmithFaction == None || apothecaryFaction == None || courtWizardFaction == None
        Alarm("one or more Skyrim service factions could not resolve")
        Return "service faction missing"
    ElseIf !ProfessionQualifies(speaker.IsInFaction(merchantFaction), speaker.IsInFaction(blacksmithFaction), speaker.IsInFaction(apothecaryFaction), speaker.IsInFaction(courtWizardFaction))
        Return "merchant blacksmith, alchemist or court wizard required"
    EndIf
    Return ""
EndFunction

String Function GetActorName(Actor target) Global
    Return MMEForcedMilkDrink.GetActorName(target)
EndFunction

Function Trace(String detail) Global
    MMELog.MasterDiagnostic("[MME Extensions Trap Armor Dialogue] " + detail)
EndFunction

Function Alarm(String detail) Global
    MMELog.Alarm("[MME Extensions Trap Armor Dialogue] FAILURE: " + detail)
EndFunction
