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
    If ValidFile()
        String path = ".notifications." + route
        Int count = JsonUtil.PathCount("/MMEAlerts/DungeonTraps", path)
        If count > 0
            text = JsonUtil.GetPathStringValue("/MMEAlerts/DungeonTraps", path + "[" + Utility.RandomInt(0, count - 1) + "]", text)
        EndIf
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
    If ValidFile()
        prompt = JsonUtil.GetPathStringValue("/MMEAlerts/DungeonTraps", ".narration." + route + ".template", prompt)
    EndIf
    If !MMEFlavorText.ValidTemplate(prompt, "actor")
        Return
    EndIf
    prompt = MMENarrationText.Render(prompt, "actor", subject.GetDisplayName())
    MMEAlertsSkyrimNet.NarrateDungeonTrap(subject, prompt)
EndFunction
