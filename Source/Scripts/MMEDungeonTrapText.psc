Scriptname MMEDungeonTrapText Hidden

String Function Route(Int kind, Bool newlyRegistered, Bool completed) Global
    String route = "worm"
    If kind == 2
        route = "mimic"
    EndIf
    If completed
        Return route + "_complete"
    ElseIf newlyRegistered
        Return route + "_begin_new"
    EndIf
    Return route + "_begin"
EndFunction

Bool Function ValidFile() Global
    String path = "/MMEAlerts/DungeonTraps"
    If !JsonUtil.JsonExists(path)
        Return False
    EndIf
    If !JsonUtil.IsGood(path) || JsonUtil.GetPathIntValue(path, ".schemaVersion", 0) != 1
        MMETextPool.ReportFailure(path, "configuration", None, "malformed or unsupported trap text; using defaults")
        Return False
    EndIf
    Return True
EndFunction

Function Publish(Actor subject, Int kind, Bool newlyRegistered, Bool completed) Global
    Notify(subject, kind, newlyRegistered, completed)
    Narrate(subject, kind, newlyRegistered, completed)
EndFunction

Function Notify(Actor subject, Int kind, Bool newlyRegistered, Bool completed) Global
    If subject == None || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapNotifications", 1) != 1
        Return
    EndIf
    String route = Route(kind, newlyRegistered, completed)
    String text = "A peculiar dungeon creature catches {actor}!"
    If completed
        text = "{actor} emerges from a peculiar dungeon adventure."
    ElseIf newlyRegistered
        text = "Dungeon magic has awakened a new milk-producing talent in {actor}!"
    EndIf
    String[] values = MMENarrationOverrides.PersonalPool("/MMEAlerts/DungeonTraps", "notifications." + route, subject)
    If values.Length == 0 && ValidFile()
        values = JsonUtil.PathStringElements("/MMEAlerts/DungeonTraps", ".notifications." + route)
    EndIf
    If values.Length > 0
        text = values[Utility.RandomInt(0, values.Length - 1)]
    EndIf
    If !MMEFlavorText.ValidTemplate(text, "actor")
        text = "A peculiar dungeon encounter involves {actor}."
    EndIf
    text = MMENarrationText.Render(text, "actor", subject.GetDisplayName())
    If StringUtil.GetLength(text) > 90
        text = StringUtil.Substring(text, 0, 87) + "..."
    EndIf
    Debug.Notification(text)
EndFunction

Function Narrate(Actor subject, Int kind, Bool newlyRegistered, Bool completed) Global
    If subject == None || JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapNarration", 1) != 1
        Return
    EndIf
    String route = Route(kind, newlyRegistered, completed)
    String prompt = "Narrator: A peculiar dungeon creature has caught {actor}. Describe the confirmed surprise briefly. Do not invent effects."
    If completed
        prompt = "{actor} has been released from a peculiar dungeon creature. Give one short in-character reaction. Do not invent effects."
    ElseIf newlyRegistered
        prompt = "Narrator: Dungeon magic has established {actor} as a new Milk Maid. Describe the confirmed surprise briefly."
    EndIf
    String[] personal = MMENarrationOverrides.PersonalPool("/MMEAlerts/DungeonTraps", "narration." + route, subject)
    If personal.Length > 0
        prompt = personal[Utility.RandomInt(0, personal.Length - 1)]
    ElseIf ValidFile()
        prompt = JsonUtil.GetPathStringValue("/MMEAlerts/DungeonTraps", ".narration." + route + ".template", prompt)
    EndIf
    If !MMEFlavorText.ValidTemplate(prompt, "actor")
        Return
    EndIf
    prompt = MMENarrationText.Render(prompt, "actor", subject.GetDisplayName())
    MMEAlertsSkyrimNet.NarrateDungeonTrap(subject, prompt)
EndFunction

; Preserve the four-argument text API. Animation-only encounters must not
; claim extraction or conversion when settings prevented the milk effects.
Function PublishWithEffects(Actor subject, Int kind, Bool newlyRegistered, Bool completed, Bool milkEffects) Global
    If milkEffects
        Publish(subject, kind, newlyRegistered, completed)
        Return
    EndIf
    If subject == None
        Return
    EndIf
    String creature = "dungeon worm"
    If kind == 2
        creature = "mimic"
    EndIf
    String text = subject.GetDisplayName() + " is caught by a " + creature + "!"
    If completed
        text = subject.GetDisplayName() + " is released by the " + creature + "."
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapNotifications", 1) == 1
        If StringUtil.GetLength(text) > 90
            text = StringUtil.Substring(text, 0, 87) + "..."
        EndIf
        Debug.Notification(text)
    EndIf
    If JsonUtil.GetIntValue("/MMEAlerts/Settings", "enableDungeonTrapNarration", 1) == 1
        MMEAlertsSkyrimNet.NarrateDungeonTrap(subject, "Narrator: " + text + " Describe only this confirmed dungeon mishap briefly. Do not add milk or venom effects.")
    EndIf
EndFunction

; Story pools are separate from short notifications and SkyrimNet instructions.
String Function StoryRoute(Actor subject, Int kind, Int milkState, Bool complete, Float removed) Global
    String route = "worm"
    If kind == 2
        route = "mimic"
    EndIf
    If complete
        If milkState <= 0 || removed <= 0.0
            Return route + "_complete_presentation"
        ElseIf MME_Storage.getMilkCurrent(subject) > 0.0
            Return route + "_complete_partial"
        EndIf
        Return route + "_complete"
    ElseIf milkState == 2
        Return route + "_begin_new"
    ElseIf milkState <= 0 || MME_Storage.getMilkCurrent(subject) <= 0.0
        Return route + "_begin_presentation"
    EndIf
    Return route + "_begin"
EndFunction

Bool Function ShowStory(Actor subject, Int kind, Int milkState, Bool complete, Float removed) Global
    If subject == None
        Return False
    EndIf
    String route = StoryRoute(subject, kind, milkState, complete, removed)
    String fallback = "A scandalous dungeon surprise catches {ActorName} in a most peculiar embrace!"
    If complete
        fallback = "Released at last, {ActorName} catches her breath on the dungeon floor. What a peculiar adventure!"
    EndIf
    MMELog.MasterDiagnostic("[MME Dungeon Story] actor=" + subject + " | route=" + route + " | milkState=" + milkState + " | removed=" + removed)
    Return MMEStoryPopup.ShowRandomStoryPopup(subject, "/MMEAlerts/DungeonTrapStories", route, fallback, "Dungeon " + route)
EndFunction
