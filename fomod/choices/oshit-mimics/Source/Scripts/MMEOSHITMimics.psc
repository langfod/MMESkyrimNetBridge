Scriptname MMEOSHITMimics Hidden

Function Scan(Cell area) Global
    If area != Game.GetPlayer().GetParentCell() || !area || !MMEMimicPlacement.CanReplace()
        Return
    EndIf
    CheckPair(area, 0xBA0, 0xBA2)
    CheckPair(area, 0x9DA, 0x9DB)
    CheckPair(area, 0x81B, 0x835)
    CheckPair(area, 0xAA9, 0xAC3)
    CheckPair(area, 0x892, 0x894)
    CheckPair(area, 0x8B7, 0x8EA)
    CheckPair(area, 0x8BB, 0x923)
    CheckPair(area, 0x936, 0x938)
    CheckPair(area, 0x93F, 0x944)
    CheckPair(area, 0x946, 0x948)
    CheckPair(area, 0x9BB, 0x9D7)
    CheckPair(area, 0x9DD, 0x9DF)
    CheckPair(area, 0x9E1, 0xA2B)
    CheckPair(area, 0xA3E, 0xA38)
    CheckPair(area, 0xA86, 0xA88)
    CheckPair(area, 0xA96, 0xA98)
    CheckPair(area, 0xAB3, 0xAB5)
    CheckPair(area, 0xAD8, 0xB00)
    CheckPair(area, 0xB02, 0xB1D)
    CheckPair(area, 0xB1F, 0xB21)
    CheckPair(area, 0x87F, 0x89D)
    CheckPair(area, 0xB6D, 0xB71)
    CheckPair(area, 0x934, 0x966)
    CheckPair(area, 0x807, 0x87E)
    CheckPair(area, 0xAC4, 0xB27)
    CheckPair(area, 0xB68, 0xB6C)
    CheckPair(area, 0xA1D, 0x9B1)
    CheckPair(area, 0xB23, 0xB25)
    CheckPair(area, 0xB36, 0xB38)
EndFunction

Function CheckPair(Cell area, Int trapID, Int triggerID) Global
    String modName = "O Skyrim Has Insane Traps.esp"
    BakaTrapMimic trap = Game.GetFormFromFile(trapID, modName) as BakaTrapMimic
    If !trap || trap.GetParentCell() != area || trap.IsDisabled() || trap.GetState() != "Ready" || StorageUtil.GetIntValue(trap, "MME.Mimic.ExternalRoll") != 0
        Return
    EndIf
    BakaTrapTriggerBox box = Game.GetFormFromFile(triggerID, modName) as BakaTrapTriggerBox
    If trap.GetBaseObject() != Game.GetFormFromFile(0x8E0, "TNTR.esp") && trap.GetBaseObject() != Game.GetFormFromFile(0x9F7, modName)
        Return
    EndIf
    If !box || box.GetBaseObject() != Game.GetFormFromFile(0x83E, "TNTR.esp") || box.IsDisabled() || box.GetState() != "IdleState" || trap.GetNthLinkedRef(1) != box
        Return
    EndIf
    If MMEMimicPlacement.ChooseExternal(trap, "OSHIT")
        MMEMimicPlacement.PlaceExternal(trap, "OSHIT", box)
    EndIf
EndFunction
