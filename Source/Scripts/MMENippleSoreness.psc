Scriptname MMENippleSoreness Hidden

; Tracks tenderness on the milk giver. Only an accepted completion raises the level.
; Recovery uses elapsed game hours. Reads never restart the recovery clock.
; Draw feedback from nearby changed maids after the configured delay. The cap
; limits notification/sound only. All givers retain their own level and visual.
Int Function AfterCompletion(Int level) Global
    If level >= 4
        Return 4
    EndIf
    Return level + 1
EndFunction

Int Function Recovered(Int level, Float hours, Int interval) Global
    If interval < 1 || hours <= 0
        Return level
    EndIf
    Int result = level - Math.Floor(hours / interval)
    If result < 1
        Return 1
    EndIf
    Return result
EndFunction

Int Function Level(Actor giver) Global
    If giver == None
        Return 1
    EndIf
    Int raw = StorageUtil.GetIntValue(giver, "MME.Soreness.Level", 1)
    Float since = StorageUtil.GetFloatValue(giver, "MME.Soreness.Since", Utility.GetCurrentGameTime())
    Return Recovered(raw, (Utility.GetCurrentGameTime() - since) * 24, JsonUtil.GetIntValue("/MMEAlerts/Settings", "sorenessRecoveryHours", 1))
EndFunction

Function JourneyCompletion(Actor giver, Float day) Global
    If !Enabled()
        Return
    EndIf
    Int interval = JsonUtil.GetIntValue("/MMEAlerts/Settings", "sorenessRecoveryHours", 1)
    Float since = StorageUtil.GetFloatValue(giver, "MME.Soreness.Since", day)
    If since > day
        day = since
    EndIf
    Int prior = Recovered(StorageUtil.GetIntValue(giver, "MME.Soreness.Level", 1), (day - since) * 24, interval)
    StorageUtil.AdjustIntValue(giver, "MME.Soreness.Revision", 1)
    StorageUtil.SetIntValue(giver, "MME.Soreness.Level", AfterCompletion(prior))
    StorageUtil.SetFloatValue(giver, "MME.Soreness.Since", day)
    StorageUtil.FormListAdd(None, "MME.Soreness.Tracked", giver, False)
    Int tier = Level(giver)
    StorageUtil.SetIntValue(giver, "MME.Soreness.Seen", tier)
    ApplyLength(giver, tier)
    ApplyVisual(giver, tier)
    MMEActorPromptState.Refresh(giver)
EndFunction

Function Complete(Actor giver, String origin) Global
    If giver == None || giver.IsChild() || !MMEExtensionsAPI.IsMilkMaid(giver) || !MMEMilkingSource.Enabled() || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableNippleSoreness", 1) == 0
        Return
    EndIf
    StorageUtil.AdjustIntValue(giver, "MME.Soreness.Revision", 1)
    Int before = Level(giver)
    Int after = AfterCompletion(before)
    StorageUtil.SetIntValue(giver, "MME.Soreness.Level", after)
    StorageUtil.SetFloatValue(giver, "MME.Soreness.Since", Utility.GetCurrentGameTime())
    StorageUtil.FormListAdd(None, "MME.Soreness.Tracked", giver, False)
    Observe(giver, after)
    giver.SendModEvent("MMEExtensions_SorenessFeedback")
    MMELog.MasterDiagnostic("[MME Soreness] completion | giver=" + giver + " | source=" + origin + " | level=" + before + "->" + after)
EndFunction

Bool Function CanRetireVisual(Bool recovered, Bool cleanupVerified) Global
    Return recovered && cleanupVerified
EndFunction

Float Function LengthForTier(Int tier) Global
    If tier <= 1
        Return 0.0
    ElseIf tier >= 4
        Return 1.0
    EndIf
    Return (tier - 1) / 3.0
EndFunction

Bool Function ApplyLength(Actor maid, Int tier) Global
    If maid == None || !maid.Is3DLoaded()
        Return False
    EndIf
    Bool scaling = JsonUtil.GetIntValue("/MMEAlerts/Settings", "sorenessNippleLength", 0) == 1 && Enabled()
    Float target = 0.0
    If scaling
        target = LengthForTier(tier)
    EndIf
    If SKSE.GetPluginVersion("skee") < 0 && SKSE.GetPluginVersion("skee64") < 0
        Return target == 0.0
    EndIf
    String owner = "MMEExtensions.Soreness"
    Float previous = NiOverride.GetBodyMorph(maid, "NippleLength", owner)
    If previous == target
        Return True
    EndIf
    If target == 0.0
        NiOverride.ClearBodyMorph(maid, "NippleLength", owner)
    Else
        NiOverride.SetBodyMorph(maid, "NippleLength", owner, target)
    EndIf
    NiOverride.UpdateModelWeight(maid)
    Float confirmed = NiOverride.GetBodyMorph(maid, "NippleLength", owner)
    If Math.Abs(confirmed - target) > 0.0001
        If !StorageUtil.HasIntValue(maid, "MME.Soreness.LengthMismatch")
            StorageUtil.SetIntValue(maid, "MME.Soreness.LengthMismatch", 1)
            MMELog.Alarm("[MME Soreness] Nipple length update failed for " + maid.GetDisplayName() + ". Requested " + target + ", RaceMenu reported " + confirmed)
        EndIf
        Return False
    EndIf
    StorageUtil.UnsetIntValue(maid, "MME.Soreness.LengthMismatch")
    MMELog.MasterDiagnostic("[MME Soreness] " + maid.GetDisplayName() + ": level " + tier + ", length scaling enabled=" + scaling + ". MME length changed from " + Math.Floor(previous * 100 + 0.5) + "% to " + Math.Floor(target * 100 + 0.5) + "%. RaceMenu confirmed " + Math.Floor(confirmed * 100 + 0.5) + "%.")
    Return True
EndFunction

Function RefreshLength() Global
    Int i = StorageUtil.FormListCount(None, "MME.Soreness.Tracked")
    While i > 0
        i -= 1
        Actor maid = StorageUtil.FormListGet(None, "MME.Soreness.Tracked", i) as Actor
        If maid != None && maid.Is3DLoaded()
            Int tier = 1
            If MMEExtensionsAPI.IsMilkMaid(maid)
                tier = Level(maid)
            EndIf
            ApplyLength(maid, tier)
        EndIf
    EndWhile
EndFunction

Bool Function SetLengthEnabled(Bool enabledValue) Global
    String settings = "/MMEAlerts/Settings"
    Int previous = JsonUtil.GetIntValue(settings, "sorenessNippleLength", 0)
    JsonUtil.SetIntValue(settings, "sorenessNippleLength", enabledValue as Int)
    If !JsonUtil.Save(settings, False)
        JsonUtil.SetIntValue(settings, "sorenessNippleLength", previous)
        WarnOnce("length setting", None, "Could not save nipple length setting.")
        Return False
    EndIf
    MMELog.MasterDiagnostic("[MME Soreness] Nipple length scaling enabled=" + enabledValue)
    RefreshLength()
    Return True
EndFunction

Bool Function SetRadius(Int radius) Global
    String settings = "/MMEAlerts/Settings"
    Int previous = JsonUtil.GetIntValue(settings, "sorenessRadius", 100)
    If radius != 25 && radius != 50 && radius != 75 && radius != 100
        Return False
    EndIf
    If previous == radius
        Return True
    EndIf
    JsonUtil.SetIntValue(settings, "sorenessRadius", radius)
    If !JsonUtil.Save(settings, False)
        JsonUtil.SetIntValue(settings, "sorenessRadius", previous)
        WarnOnce("radius save", None, "Could not save the selected soreness radius.")
        Return False
    EndIf
    MMELog.MasterDiagnostic("[MME Soreness] Radius accepted. " + previous + "% to " + radius + "%.")
    If Enabled()
        Int i = StorageUtil.FormListCount(None, "MME.Soreness.Tracked")
        While i > 0
            i -= 1
            Actor maid = StorageUtil.FormListGet(None, "MME.Soreness.Tracked", i) as Actor
            If maid != None && maid.Is3DLoaded() && MMEExtensionsAPI.IsMilkMaid(maid)
                Int tier = Level(maid)
                If tier > 1
                    ApplyVisual(maid, tier)
                EndIf
            EndIf
        EndWhile
    EndIf
    Return True
EndFunction

String Function RadiusTexture(Int radius) Global
    If radius == 25 || radius == 50 || radius == 75
        Return "MMEExtensions\\soreness" + radius + ".dds"
    EndIf
    Return "MMEExtensions\\soreness.dds"
EndFunction

Bool Function SorenessPath(String path, String texture) Global
    Return path == texture || path == RadiusTexture(100) || path == RadiusTexture(75) || path == RadiusTexture(50) || path == RadiusTexture(25)
EndFunction

Bool Function OwnsVisual(String stored, String live, String texture) Global
    If SorenessPath(stored, texture)
        Return True
    EndIf
    If StringUtil.Find(live, "textures\\") == 0
        live = StringUtil.Substring(live, 9)
    EndIf
    Return (stored == "" || stored == "actors\\character\\overlays\\default.dds") && SorenessPath(live, texture)
EndFunction

Bool Function CleanupStillCurrent(Int startingRevision, Int currentRevision, Bool loaded) Global
    Return loaded && startingRevision == currentRevision
EndFunction

Bool Function ClearVisual(Actor maid, Bool female, String texture) Global
    String slotKey = "MME.Soreness.Slot"
    String revisionKey = "MME.Soreness.Revision"
    Int revision = StorageUtil.GetIntValue(maid, revisionKey, 0)
    Int count = NiOverride.GetNumBodyOverlays()
    If count <= 0
        Return !StorageUtil.HasStringValue(maid, slotKey)
    EndIf
    ; Keep the neutral material installed until RaceMenu has had a frame to apply it.
    ; Only release properties we replaced in this pass.
    Int[] touched = Utility.CreateIntArray(count)
    Bool changed = False
    Int i = count
    While i > 0
        i -= 1
        String node = "Body [ovl" + i + "]"
        String stored = NiOverride.GetNodeOverrideString(maid, female, node, 9, 0)
        String live = NiOverride.GetNodePropertyString(maid, False, node, 9, 0)
        If OwnsVisual(stored, live, texture)
            If StorageUtil.GetIntValue(maid, revisionKey, 0) != revision
                Return False
            EndIf
            touched[i] = 1
            changed = True
            NiOverride.AddNodeOverrideFloat(maid, female, node, 8, -1, 0.0, True)
            NiOverride.AddNodeOverrideString(maid, female, node, 9, 0, "actors\\character\\overlays\\default.dds", True)
        EndIf
    EndWhile
    If changed
        NiOverride.ApplyNodeOverrides(maid)
        Bool immediate = ReadCleanup(maid, female, texture, count, "immediate")
        If !immediate
            Utility.Wait(0.25)
            If !CleanupStillCurrent(revision, StorageUtil.GetIntValue(maid, revisionKey, 0), maid.Is3DLoaded())
                Return False
            EndIf
            Bool delayed = ReadCleanup(maid, female, texture, count, "delayed")
            MMELog.MasterDiagnostic("[MME Soreness] delayed readback | actor=" + maid + " | cleared=" + delayed)
        EndIf
        i = count
        While i > 0
            i -= 1
            If touched[i] == 1
                If StorageUtil.GetIntValue(maid, revisionKey, 0) != revision
                    Return False
                EndIf
                String releaseNode = "Body [ovl" + i + "]"
                If NiOverride.GetNodeOverrideString(maid, female, releaseNode, 9, 0) == "actors\\character\\overlays\\default.dds"
                    NiOverride.RemoveNodeOverride(maid, female, releaseNode, 9, 0)
                    NiOverride.RemoveNodeOverride(maid, female, releaseNode, 8, -1)
                EndIf
            EndIf
        EndWhile
        NiOverride.ApplyNodeOverrides(maid)
    EndIf
    Bool clear = ReadCleanup(maid, female, texture, count, "final")
    If StorageUtil.GetIntValue(maid, revisionKey, 0) != revision
        Return False
    EndIf
    If clear
        StorageUtil.UnsetStringValue(maid, slotKey)
    EndIf
    MMELog.MasterDiagnostic("[MME Soreness] cleanup | actor=" + maid + " | cleared=" + clear)
    Return clear
EndFunction

Bool Function ReadCleanup(Actor maid, Bool female, String texture, Int count, String phase) Global
    Bool clear = True
    Int i = count
    While i > 0
        i -= 1
        String node = "Body [ovl" + i + "]"
        String stored = NiOverride.GetNodeOverrideString(maid, female, node, 9, 0)
        String live = NiOverride.GetNodePropertyString(maid, False, node, 9, 0)
        If OwnsVisual(stored, live, texture)
            clear = False
            MMELog.MasterDiagnostic("[MME Soreness] residue | actor=" + maid + " | phase=" + phase + " | slot=" + node + " | stored=" + stored + " | visible=" + live)
        EndIf
    EndWhile
    Return clear
EndFunction

Bool Function ApplyVisual(Actor maid, Int tier) Global
    If !maid.Is3DLoaded()
        Return False
    EndIf
    If SKSE.GetPluginVersion("skee") < 0 && SKSE.GetPluginVersion("skee64") < 0
        Return !StorageUtil.HasStringValue(maid, "MME.Soreness.Slot")
    EndIf
    String texture = "MMEExtensions\\soreness.dds"
    Bool female = maid.GetLeveledActorBase().GetSex() == 1
    Int opacity = 0
    If tier > 1
        opacity = JsonUtil.GetIntValue("/MMEAlerts/Settings", "sorenessOpacity" + tier, (tier - 1) * 25)
    EndIf
    If opacity <= 0
        StorageUtil.UnsetFloatValue(maid, "MME.Soreness.NodeRefresh")
        Return ClearVisual(maid, female, texture)
    EndIf
    Int radius = JsonUtil.GetIntValue("/MMEAlerts/Settings", "sorenessRadius", 100)
    texture = RadiusTexture(radius)
    String slot = ""
    String spare = ""
    Int i = NiOverride.GetNumBodyOverlays()
    While i > 0 && slot == ""
        i -= 1
        String node = "Body [ovl" + i + "]"
        String path = NiOverride.GetNodeOverrideString(maid, female, node, 9, 0)
        String live = NiOverride.GetNodePropertyString(maid, False, node, 9, 0)
        If OwnsVisual(path, live, texture)
            slot = node
        ElseIf spare == "" && (live == "" || live == "actors\\character\\overlays\\default.dds" || live == "textures\\actors\\character\\overlays\\default.dds") && (path == "" || path == "actors\\character\\overlays\\default.dds")
            spare = node
        EndIf
    EndWhile
    If slot == ""
        If spare == ""
            MMELog.Diagnostic("[MME Soreness] overlay skipped | no free body slot | actor=" + maid)
            Return False
        EndIf
        slot = spare
        If !NiOverride.HasOverlays(maid)
            NiOverride.AddOverlays(maid)
        EndIf
    EndIf
    String prior = NiOverride.GetNodeOverrideString(maid, female, slot, 9, 0)
    If prior != texture
        StorageUtil.AdjustIntValue(maid, "MME.Soreness.Revision", 1)
        NiOverride.AddNodeOverrideString(maid, female, slot, 9, 0, texture, True)
    EndIf
    StorageUtil.SetStringValue(maid, "MME.Soreness.Slot", slot)
    NiOverride.AddNodeOverrideFloat(maid, female, slot, 8, -1, opacity / 100.0, True)
    NiOverride.ApplyNodeOverrides(maid)
    Float expectedAlpha = opacity / 100.0
    String refreshKey = "MME.Soreness.NodeRefresh"
    If !VisualMatches(maid, slot, texture, expectedAlpha)
        ; The player's HasOverlays flag is always true, even with no body nodes.
        ; Throttle rebuilds, including after reloading into a new real-time session.
        Float now = Utility.GetCurrentRealTime()
        Float previous = StorageUtil.GetFloatValue(maid, refreshKey, -1.0)
        If !NetImmerse.HasNode(maid, slot, False) && !maid.IsOnMount() && RefreshDue(now, previous)
            StorageUtil.SetFloatValue(maid, refreshKey, now)
            MMELog.MasterDiagnostic("[MME Soreness] requesting body node refresh | actor=" + maid + " | slot=" + slot)
            maid.QueueNiNodeUpdate()
        EndIf
        Utility.WaitMenuMode(0.25)
        If !maid.Is3DLoaded() || !VisualMatches(maid, slot, texture, expectedAlpha)
            MMELog.MasterDiagnostic("[MME Soreness] Overlay pending | actor=" + maid + " | slot=" + slot + " | requested=" + texture)
            Return False
        EndIf
    EndIf
    StorageUtil.UnsetFloatValue(maid, refreshKey)
    If prior != texture
        MMELog.MasterDiagnostic("[MME Soreness] Radius applied to " + maid.GetDisplayName() + ". Radius " + radius + "%, redness " + opacity + "%, slot " + slot)
    EndIf
    Return True
EndFunction

Bool Function RefreshDue(Float now, Float previous) Global
    Return previous < 0.0 || now < previous || now - previous >= 30.0
EndFunction

Bool Function VisualMatches(Actor maid, String slot, String texture, Float expectedAlpha) Global
    If !NetImmerse.HasNode(maid, slot, False)
        Return False
    EndIf
    String visible = NiOverride.GetNodePropertyString(maid, False, slot, 9, 0)
    Float alpha = NiOverride.GetNodePropertyFloat(maid, False, slot, 8, -1)
    Return (visible == texture || visible == "textures\\" + texture) && Math.Abs(alpha - expectedAlpha) <= 0.005
EndFunction

Bool Function Enabled() Global
    Return MMEMilkingSource.Enabled() && JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableNippleSoreness", 1) == 1
EndFunction

Bool Function Nearby(Actor maid) Global
    Return MMEShoutBreastfeedingBridge.Safe(maid) && maid.GetDistance(Game.GetPlayer()) <= 2000.0 && MMEExtensionsAPI.IsMilkMaid(maid)
EndFunction

Function RememberScene(Actor giver, Int threadID) Global
    If giver != None && threadID >= 0 && StorageUtil.GetIntValue(giver, "MME.Soreness.Scene", -1) != threadID
        StorageUtil.SetIntValue(giver, "MME.Soreness.Scene", threadID)
        StorageUtil.SetIntValue(giver, "MME.Soreness.Baseline", StorageUtil.GetIntValue(giver, "MME.Source.LastSession", 0))
    EndIf
EndFunction

Function SceneDone(Actor giver, Int threadID) Global
    Int baseline = StorageUtil.GetIntValue(giver, "MME.Soreness.Baseline", -1)
    Bool tracked = StorageUtil.GetIntValue(giver, "MME.Soreness.Scene", -1) == threadID
    StorageUtil.UnsetIntValue(giver, "MME.Soreness.Scene")
    StorageUtil.UnsetIntValue(giver, "MME.Soreness.Baseline")
    If AlreadyCounted(tracked, baseline, StorageUtil.GetIntValue(giver, "MME.Source.LastSession", 0))
        MMELog.Diagnostic("[MME Soreness] scene already counted by MME | giver=" + giver + " | thread=" + threadID)
        Return
    EndIf
    Int active = StorageUtil.GetIntValue(giver, "MME.Source.Active", 0)
    If active > 0
        StorageUtil.SetIntValue(giver, "MME.Soreness.CountedSession", active)
    EndIf
    Complete(giver, "breastfeeding")
EndFunction

Function RecordMilk(Actor giver, Int session) Global
    If StorageUtil.GetIntValue(giver, "MME.Soreness.CountedSession", -1) == session
        StorageUtil.UnsetIntValue(giver, "MME.Soreness.CountedSession")
        Return
    EndIf
    Complete(giver, "milking")
EndFunction

Bool Function Observe(Actor maid, Int tier) Global
    Int previous = StorageUtil.GetIntValue(maid, "MME.Soreness.Seen", 1)
    StorageUtil.SetIntValue(maid, "MME.Soreness.Seen", tier)
    Bool lengthVerified = ApplyLength(maid, tier)
    Bool verified = ApplyVisual(maid, tier) && lengthVerified
    If previous != tier
        MMEActorPromptState.Refresh(maid)
    EndIf
    If tier == StorageUtil.GetIntValue(maid, "MME.Soreness.Seen", 1) && previous != tier && Enabled() && Nearby(maid)
        StorageUtil.SetFloatValue(maid, "MME.Soreness.PendingUntil", Utility.GetCurrentGameTime() + 1.0 / 24.0)
        StorageUtil.SetIntValue(maid, "MME.Soreness.Pending", tier)
    EndIf
    Return verified
EndFunction

Function Hour() Global
    String roster = "MME.Soreness.Tracked"
    Actor player = Game.GetPlayer()
    If !StorageUtil.HasIntValue(player, "MME.Soreness.CleanupMigration") && player.Is3DLoaded()
        If StorageUtil.HasFloatValue(player, "MME.Soreness.Since")
            StorageUtil.FormListAdd(None, roster, player, False)
        EndIf
        StorageUtil.SetIntValue(player, "MME.Soreness.CleanupMigration", 1)
    EndIf
    Int i = StorageUtil.FormListCount(None, roster)
    While i > 0
        i -= 1
        Actor maid = StorageUtil.FormListGet(None, roster, i) as Actor
        If maid == None
            StorageUtil.FormListRemoveAt(None, roster, i)
        ElseIf maid.Is3DLoaded()
            Int tier = 1
            If Enabled() && MMEExtensionsAPI.IsMilkMaid(maid)
                tier = Level(maid)
            EndIf
            Int previous = StorageUtil.GetIntValue(maid, "MME.Soreness.Seen", 1)
            If previous != tier
                Float elapsed = (Utility.GetCurrentGameTime() - StorageUtil.GetFloatValue(maid, "MME.Soreness.Since", Utility.GetCurrentGameTime())) * 24.0
                MMELog.MasterDiagnostic("[MME Soreness] recovery | actor=" + maid + " | tier=" + previous + "->" + tier + " | hours=" + elapsed + " | interval=" + JsonUtil.GetIntValue("/MMEAlerts/Settings", "sorenessRecoveryHours", 1))
            EndIf
            Bool verified = Observe(maid, tier)
            If CanRetireVisual(tier == 1 && (Level(maid) == 1 || !MMEExtensionsAPI.IsMilkMaid(maid)), verified)
                StorageUtil.FormListRemoveAt(None, roster, i)
            EndIf
        EndIf
    EndWhile
EndFunction

Bool Function Present(Actor maid, Int tier) Global
    If !Enabled() || !Nearby(maid) || Level(maid) != tier || MMEAnimationSafety.GetOwner(maid) != "" || MMEMilkingSource.IsMilking(maid)
        MMELog.Diagnostic("[MME Soreness] delayed feedback skipped | actor=" + maid)
        Return False
    EndIf
    MilkQUEST controller = Quest.GetQuest("MME_MilkQUEST") as MilkQUEST
    String reason = MMEAnimationSafety.GetPreparationSafetyReason(maid, controller, False, True, False, "")
    If reason != ""
        MMELog.Diagnostic("[MME Soreness] feedback skipped | actor=" + maid + " | reason=" + reason)
        Return False
    EndIf
    Bool notified = False
    Bool sounded = False
    String settings = "/MMEAlerts/Settings"
    If JsonUtil.GetIntValue(settings, "sorenessNotifications", 1) == 1
        String[] lines = MMENarrationOverrides.Pool("/MMEAlerts/SorenessNotifications", ".level_" + tier, maid)
        If lines.Length > 0
            String msg = MMEThoughts.RenderActorToken(lines[Utility.RandomInt(0, lines.Length - 1)], MMEBreastBounceEffects.GetActorName(maid))
            If StringUtil.GetLength(msg) > 90
                msg = StringUtil.Substring(msg, 0, 89) + "…"
            EndIf
            Debug.Notification(msg)
            notified = True
        Else
            WarnOnce("notifications", maid, "missing level " + tier + " notification pool")
        EndIf
    EndIf
    If JsonUtil.GetIntValue(settings, "sorenessMoans", 1) == 1 && JsonUtil.GetIntValue(settings, "enableReactionSounds", 1) == 1
        Int marker = 0x854
        If tier == 3
            marker = 0x855
        ElseIf tier == 4
            marker = 0x856
        EndIf
        Sound cue = MMEReactionSounds.Resolve(maid, marker)
        If cue
            Int instance = cue.Play(maid)
            If instance > 0
                sounded = True
                Sound.SetInstanceVolume(instance, JsonUtil.GetFloatValue(settings, "reactionSoundVolume", 100) / 100)
            EndIf
        Else
            WarnOnce("sound", maid, "missing sound marker " + marker)
        EndIf
    EndIf
    MMELog.MasterDiagnostic("[MME Soreness] feedback | actor=" + maid + " | level=" + tier + " | notified=" + notified + " | soundStarted=" + sounded)
    Return notified || sounded
EndFunction

Function Draw() Global
    Actor[] actors = MMEExtensionsNative.GetNearbyActors(2000.0)
    Actor player = Game.GetPlayer()
    Int i = -1
    Actor winner = None
    Int candidates = 0
    Bool cap = JsonUtil.GetIntValue("/MMEAlerts/Settings", "sorenessHourlyCap", 1) == 1
    Int[] levels = Utility.CreateIntArray(actors.Length + 1)
    While i < actors.Length
        Actor maid = player
        If i >= 0
            maid = actors[i]
        EndIf
        If maid != None
            Int tier = StorageUtil.GetIntValue(maid, "MME.Soreness.Pending", 0)
            Float expiry = StorageUtil.GetFloatValue(maid, "MME.Soreness.PendingUntil", 0.0)
            StorageUtil.UnsetIntValue(maid, "MME.Soreness.Pending")
            StorageUtil.UnsetFloatValue(maid, "MME.Soreness.PendingUntil")
            If expiry < Utility.GetCurrentGameTime()
                tier = 0
            EndIf
            If tier > 0 && Nearby(maid) && FeedbackCurrent(tier, Level(maid))
                candidates += 1
                levels[i + 1] = tier
                If Utility.RandomInt(1, candidates) == 1
                    winner = maid
                EndIf
            EndIf
        EndIf
        i += 1
    EndWhile
    If candidates == 0
        Return
    EndIf
    Float now = Utility.GetCurrentGameTime()
    If !CanDraw(cap, now, StorageUtil.GetFloatValue(None, "MME.Soreness.CapUntil", 0.0))
        Return
    EndIf
    MMELog.MasterDiagnostic("[MME Soreness] draw | eligible=" + candidates + " | cap=" + cap + " | selected=" + winner)

    i = -1
    While i < actors.Length
        Actor subject = player
        If i >= 0
            subject = actors[i]
        EndIf
        If levels[i + 1] > 0 && (!cap || subject == winner)
            Bool delivered = Present(subject, levels[i + 1])
            If delivered && cap
                StorageUtil.SetFloatValue(None, "MME.Soreness.CapUntil", now + 1.0 / 24.0)
            EndIf
        EndIf
        i += 1
    EndWhile
EndFunction

Function WarnOnce(String operation, Actor maid, String reason) Global
    String alarmKey = "MME.Soreness.Alarm." + operation
    If !StorageUtil.HasIntValue(None, alarmKey)
        StorageUtil.SetIntValue(None, alarmKey, 1)
        MMELog.Alarm("[MME Soreness] operation=" + operation + " | actor=" + maid + " | reason=" + reason)
    EndIf
EndFunction

Bool Function AlreadyCounted(Bool tracked, Int baseline, Int latest) Global
    Return tracked && baseline >= 0 && latest > baseline
EndFunction

Bool Function CanDraw(Bool cap, Float now, Float nextHour) Global
    Return !cap || now >= nextHour
EndFunction

Bool Function FeedbackCurrent(Int pending, Int current) Global
    Return pending > 0 && pending == current
EndFunction
