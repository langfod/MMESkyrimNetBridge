Scriptname MMETrapTargetTests Hidden

; Exercise real settings readers on an isolated in-memory file, then discard it.
Int[] Function Run() Global
    String file = "/MMEAlerts/Regression/TrapTargetsFixture"
    JsonUtil.ClearAll(file)
    JsonUtil.SetIntValue(file, "enableArmorTrapNearbyAllies", 0)
    JsonUtil.SetIntValue(file, "enableMilkDrinkTrapNearbyAllies", 0)
    MMEChestTrapTargets.EnsureSettings(file)
    Int[] results = new Int[2]
    Check(results, "player defaults on", MMEChestTrapTargets.PlayerEnabled(file))
    Check(results, "attachment inherits armor off", !MMEChestTrapTargets.ReadNearbyAllies(14, file))
    Check(results, "worm inherits drink off", !MMEChestTrapTargets.ReadNearbyAllies(5, file))
    JsonUtil.SetIntValue(file, "enableWormTrapNearbyAllies", 1)
    JsonUtil.SetIntValue(file, "enableAttachmentTrapNearbyAllies", 1)
    MMEChestTrapTargets.EnsureSettings(file)
    Check(results, "old family changes do not overwrite shared choice", !MMEChestTrapTargets.ReadNearbyAllies(5, file))
    Check(results, "player only", MMEChestTrapTargets.PlayerEnabled(file) && !MMEChestTrapTargets.ReadNearbyAllies(1, file))
    JsonUtil.SetIntValue(file, "enableTrapAllies", 1)
    Check(results, "attachment and curse share ally choice", MMEChestTrapTargets.ReadNearbyAllies(16, file) && MMEChestTrapTargets.ReadNearbyAllies(2, file))
    Check(results, "both scopes", MMEChestTrapTargets.PlayerEnabled(file) && MMEChestTrapTargets.ReadNearbyAllies(3, file))
    JsonUtil.SetIntValue(file, "enableTrapPlayerTarget", 0)
    Check(results, "allies only", !MMEChestTrapTargets.PlayerEnabled(file) && MMEChestTrapTargets.ReadNearbyAllies(4, file))
    JsonUtil.SetIntValue(file, "enableTrapAllies", 0)
    Check(results, "neither scope", !MMEChestTrapTargets.PlayerEnabled(file) && !MMEChestTrapTargets.ReadNearbyAllies(5, file))
    JsonUtil.SetIntValue(file, "enableChestEventPool", 0)
    Check(results, "old master off disables both chest types", !MMEChestEventPool.ChestEnabled(True, file) && !MMEChestEventPool.ChestEnabled(False, file))
    JsonUtil.SetIntValue(file, "enableBossChestTraps", 1)
    Check(results, "boss independently enabled", MMEChestEventPool.ChestEnabled(True, file) && !MMEChestEventPool.ChestEnabled(False, file))
    Check(results, "neutral Milk Maid qualifies", MMEChestTrapTargets.SocialTargetAllowed(False, False, True))
    Check(results, "hostile Milk Maid excluded", !MMEChestTrapTargets.SocialTargetAllowed(True, True, True))
    Check(results, "neutral non-maid excluded", !MMEChestTrapTargets.SocialTargetAllowed(False, False, False))
    JsonUtil.SetIntValue(file, "enableDungeonTrapStories", 0)
    Check(results, "worm inherits old stories preference", !MMEDungeonTrapReactions.EffectEnabled(1, "Stories", 1, file))
    Check(results, "attachments retain default stories", MMEDungeonTrapReactions.EffectEnabled(3, "Stories", 1, file))
    JsonUtil.SetIntValue(file, "mimicTrapStories", 1)
    Check(results, "mimic stories independent", MMEDungeonTrapReactions.EffectEnabled(2, "Stories", 1, file) && !MMEDungeonTrapReactions.EffectEnabled(1, "Stories", 1, file))
    Check(results, "default ally range", MMEChestTrapTargets.AllyRange(file) == 2000)
    Check(results, "ally on boundary", MMEChestTrapTargets.WithinRange(False, 2000.0, 2000.0))
    Check(results, "ally beyond boundary", !MMEChestTrapTargets.WithinRange(False, 2001.0, 2000.0))
    Check(results, "zero only permits opener", MMEChestTrapTargets.WithinRange(True, 0.0, 0.0) && !MMEChestTrapTargets.WithinRange(False, 0.0, 0.0))
    JsonUtil.Unload(file, False)
    Return results
EndFunction

Function Check(Int[] results, String label, Bool passed) Global
    results[0] = results[0] + 1
    If !passed
        results[1] = results[1] + 1
        MMELog.Alarm("[MME Regression] FAIL | trap targets | " + label)
    EndIf
EndFunction
