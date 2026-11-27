Scriptname GR_DebugDestroyMimicEffect extends ActiveMagicEffect

VisualEffect Property effx Auto
Quest Property lib Auto

Event OnEffectStart(Actor target, Actor caster)
    Actor player = Game.GetPlayer()
    ObjectReference marker = Game.FindClosestReferenceOfTypeFromRef(Game.GetFormFromFile(0x816, "GR_MimicPlacer.esp"), player, 400)
    Float distance = 400
    If marker
        distance = player.GetDistance(marker)
    EndIf
    ObjectReference proxy = MMEMimicPlacement.NearestOmnoms(distance)
    If proxy
        If StorageUtil.GetFormValue(None, "MMEExtensions.DungeonSurprise.Active") != proxy
            ObjectReference original = MMEMimicPlacement.Restore(proxy)
            If original
                effx.Play(original, 3.0)
            EndIf
        EndIf
        Return
    EndIf
	GR_BakaMimicAddon addon = (lib as GR_MimicPlacer).RemoveBakaMimicClosest()
	if addon && addon.PairedContainer
		effx.Play(addon.PairedContainer, 3.0)
	Else
		Debug.Notification("Nothing happened")
	EndIf
EndEvent
