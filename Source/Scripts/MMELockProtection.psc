Scriptname MMELockProtection Hidden

Bool Function IsEnabled() Global
    Return JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableMMEExtensions", 1) == 1
EndFunction

; StorageUtil string values can be lost when another saved string breaks decoding.
; The attachment co-save independently owns the serial and removal flag.
String Function ResolveItemTag(Actor target, Armor item) Global
    String serial = StorageUtil.GetStringValue(target, "MMEExtensions.TimedArmor.ItemTag", "")
    If serial != "" || target == None || item == None || StorageUtil.GetIntValue(target, "MMEExtensions.TimedArmor.Locked", 0) != 1
        Return serial
    EndIf
    Int request = MMEExtensionsNative.QueueItemAttachment(target, item, 9, "", False, 0, 4)
    If request <= 0
        Return ""
    EndIf
    String result = MMEExtensionsNative.GetDwemerAttachmentResult(request)
    Int remaining = 100
    While result == "" && remaining > 0
        Utility.WaitMenuMode(0.05)
        result = MMEExtensionsNative.GetDwemerAttachmentResult(request)
        remaining -= 1
    EndWhile
    If result == ""
        result = MMEExtensionsNative.GetDwemerAttachmentResult(request, True)
    EndIf
    If StringUtil.Find(result, "ok|") == 0
        serial = StringUtil.Substring(result, 3)
        StorageUtil.SetStringValue(target, "MMEExtensions.TimedArmor.ItemTag", serial)
        StorageUtil.SetIntValue(target, "MMEExtensions.TimedArmor.ItemLock", 1)
        MMELog.MasterDiagnostic("[MME Lock Protection] exact lock identity recovered | actor=" + target + " | serial=" + serial)
    ElseIf StringUtil.Find(result, "error|") == 0
        If StorageUtil.GetIntValue(target, "MMEExtensions.LockProtection.RecoveryFailed", 0) == 0
            StorageUtil.SetIntValue(target, "MMEExtensions.LockProtection.RecoveryFailed", 1)
            MMELog.Alarm("[MME Lock Protection] exact lock identity recovery failed | actor=" + target + " | " + result)
        EndIf
    EndIf
    Return serial
EndFunction

; No framework script types: OStim and SexLab are independently optional.
; Native work is bounded and confirmed, never confused with queue acceptance.
Int Function Apply(Actor target, Armor targetArmor) Global
    If target == None
        Return -1
    EndIf
    If targetArmor != None && !IsEnabled()
        Return -2
    EndIf
    String serial = ResolveItemTag(target, targetArmor)
    If serial != ""
        If targetArmor == None
            Return 1
        EndIf
        ; Keep this isolated adapter independent of MilkQUEST/framework script graphs.
        Int request = MMEExtensionsNative.QueueItemAttachment(target, targetArmor, 7, serial, JsonUtil.GetIntValue("/MMEAlerts/Settings", "enablePapyrusTrace", 0) == 1, 0, 4)
        If request <= 0
            Return -1
        EndIf
        String exactResult = MMEExtensionsNative.GetDwemerAttachmentResult(request)
        Int remaining = 100
        While exactResult == "" && remaining > 0
            Utility.WaitMenuMode(0.05)
            exactResult = MMEExtensionsNative.GetDwemerAttachmentResult(request)
            remaining -= 1
        EndWhile
        If exactResult == ""
            exactResult = MMEExtensionsNative.GetDwemerAttachmentResult(request, True)
        EndIf
        MMELog.MasterDiagnostic("[MME Lock Protection] item result | actor=" + target + " | serial=" + serial + " | " + exactResult)
        If StringUtil.Find(exactResult, "ok|") == 0
            Return 1
        EndIf
        Return -1
    EndIf
    ; A damaged exact-item lock must never fall back to shared armor keywords.
    If targetArmor != None && StorageUtil.GetIntValue(target, "MMEExtensions.TimedArmor.ItemLock", 0) == 1
        Return -1
    EndIf
    Int token = MMEExtensionsNative.QueueLockProtection(target, targetArmor)
    Int result = -1
    If token > 0
        result = MMEExtensionsNative.GetLockProtectionResult(target, token)
        Int attempts = 0
        While result == 0 && attempts < 40
            Utility.WaitMenuMode(0.05)
            result = MMEExtensionsNative.GetLockProtectionResult(target, token)
            attempts += 1
        EndWhile
    EndIf
    If result == 1
        StorageUtil.UnsetIntValue(target, "MMEExtensions.LockProtection.Failed")
        MMELog.MasterDiagnostic("[MME Lock Protection] operation complete | actor=" + target + " | armor=" + targetArmor + " | none armor=release")
    ElseIf result == -2
        MMELog.MasterDiagnostic("[MME Lock Protection] operation cancelled | actor=" + target + " | armor=" + targetArmor + " | superseded or save/session changed")
    ElseIf StorageUtil.GetIntValue(target, "MMEExtensions.LockProtection.Failed", 0) == 0
        StorageUtil.SetIntValue(target, "MMEExtensions.LockProtection.Failed", 1)
        MMELog.Alarm("[MME Lock Protection] SMOKE ALARM | operation=apply/release | actor=" + target + " | armor=" + targetArmor + " | native request failed or completion timed out | result=" + result)
    EndIf
    Return result
EndFunction

Bool Function EnsureActor(Actor target) Global
    If target == None || !IsEnabled()
        Return False
    EndIf
    ; Read only this subsystem's established saved ownership fields. Calling the
    ; full timed-lock/controller scripts here would import framework-specific
    ; gameplay graphs into the isolated P+ and optional compatibility compiles.
    If StorageUtil.GetIntValue(target, "MMEExtensions.TimedArmor.Locked", 0) != 1
        Return True
    EndIf
    Armor targetArmor = StorageUtil.GetFormValue(target, "MMEExtensions.TimedArmor.Armor", None) as Armor
    If StorageUtil.GetFloatValue(target, "MMEExtensions.TimedArmor.Deadline", 0.0) <= Utility.GetCurrentGameTime()
        ; Release runtime tags now; the existing scheduler still owns class-aware
        ; expiry, notifications and the parasite's retained equipped state.
        Return Apply(target, None) == 1 && IsEnabled()
    EndIf
    If targetArmor == None || Apply(target, targetArmor) != 1
        Return False
    EndIf
    Return IsEnabled() && StorageUtil.GetIntValue(target, "MMEExtensions.TimedArmor.Locked", 0) == 1 && StorageUtil.GetFormValue(target, "MMEExtensions.TimedArmor.Armor", None) == targetArmor
EndFunction

Bool Function EnsurePair(Actor firstActor, Actor secondActor) Global
    Return EnsureActor(firstActor) && EnsureActor(secondActor)
EndFunction
