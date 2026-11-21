Scriptname MMEPatronTest Hidden
; LOCAL TEST ONLY. Never attached, started automatically, or shipped.
; References must identify existing adult actors. Does not convert/refill actors.
Actor Function Resolve(Int localID, String pluginName) Global
    Return Game.GetFormFromFile(localID, pluginName) as Actor
EndFunction
Bool Function Probe(Int localID, String pluginName, String expectedReason) Global
    Actor target = Resolve(localID, pluginName)
    String actual = MMEActorPreparation.SocialBlockReason(target)
    Bool passed = actual == expectedReason
    Debug.Trace("[MME Patron Test] preparation eligibility | PASS=" + passed + " | actor=" + target + " | expected=" + expectedReason + " | actual=" + actual)
    Return passed
EndFunction
Int Function Start(Int maidID, String maidPlugin, Int patronID, String patronPlugin) Global
    Actor maid = Resolve(maidID, maidPlugin)
    Actor patron = Resolve(patronID, patronPlugin)
    If maid == None || patron == None || maid == Game.GetPlayer() || patron == Game.GetPlayer()
        Debug.Trace("[MME Patron Test] start rejected | invalid actors")
        Return 0
    EndIf
    Int token = MMEPatronEncounterAPI.RequestPatronFeed(maid, patron)
    If token > 0
        StorageUtil.SetFormValue(None, "MMEPatronTest.Maid", maid)
        StorageUtil.SetFormValue(None, "MMEPatronTest.Patron", patron)
        StorageUtil.SetIntValue(None, "MMEPatronTest.Token", token)
        StorageUtil.UnsetStringValue(None, "MMEPatronTest.Phase")
    EndIf
    Debug.Trace("[MME Patron Test] request | token=" + token + " | maidSit=" + maid.GetSitState() + " | patronSit=" + patron.GetSitState())
    Return token
EndFunction
Bool Function CheckCleanup(Int token) Global
    If token <= 0 || token != StorageUtil.GetIntValue(None, "MMEPatronTest.Token", 0)
        Return False
    EndIf
    Actor maid = StorageUtil.GetFormValue(None, "MMEPatronTest.Maid") as Actor
    Actor patron = StorageUtil.GetFormValue(None, "MMEPatronTest.Patron") as Actor
    String owner = "PatronEncounter." + token
    MMEPatronEncounterController service = MMEPatronEncounterAPI.Get()
    Bool passed = service != None
    If passed
        passed = service.MaidAlias.GetReference() == None && service.PatronAlias.GetReference() == None
    EndIf
    passed = passed && MMEAnimationSafety.GetOwner(maid) != owner && MMEAnimationSafety.GetOwner(patron) != owner
    passed = passed && StorageUtil.GetStringValue(maid, MMEActorPreparation.OwnerKey(), "") != owner && StorageUtil.GetStringValue(patron, MMEActorPreparation.OwnerKey(), "") != owner
    passed = passed && StorageUtil.GetStringValue(maid, "MMEExtensions.MinorAnimation.MovementOwner", "") != owner && StorageUtil.GetStringValue(patron, "MMEExtensions.MinorAnimation.MovementOwner", "") != owner
    Debug.Trace("[MME Patron Test] cleanup | PASS=" + passed + " | token=" + token)
    Return passed
EndFunction
String Function Poll(Int token) Global
    If token <= 0 || token != StorageUtil.GetIntValue(None, "MMEPatronTest.Token", 0)
        Return "unknown"
    EndIf
    String phase = MMEPatronEncounterAPI.GetEncounterState(token)
    String previous = StorageUtil.GetStringValue(None, "MMEPatronTest.Phase", "")
    If phase != previous
        Debug.Trace("[MME Patron Test] transition | token=" + token + " | phase=" + phase)
        StorageUtil.SetStringValue(None, "MMEPatronTest.Phase", phase)
        If phase == "completed" || phase == "cancelled" || phase == "unknown"
            Bool cleaned = CheckCleanup(token)
            Debug.Trace("[MME Patron Test] completion | PASS=" + (phase == "completed" && cleaned) + " | failure=" + MMEPatronEncounterAPI.GetEncounterFailure(token))
        EndIf
    EndIf
    Return phase
EndFunction
Bool Function Cancel(Int token) Global
    Return MMEPatronEncounterAPI.CancelEncounter(token)
EndFunction
