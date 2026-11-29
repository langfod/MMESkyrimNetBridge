"""Contract checks for release data and player-facing integration."""
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "Source/Scripts"

class Alerts(unittest.TestCase):
    def test_repeat_is_shout_only_and_default_on(self):
        script = (SRC / "MMEMimicAlerts.psc").read_text()
        self.assertIn('"mimicShoutRepeat", 1', script)
        self.assertIn('ShoutMayReuse(StorageUtil.GetIntValue(chest, "MME.Mimic.Claimed", 0) != 0, allowRepeat)', script)
        self.assertNotIn('UnsetIntValue(chest, "MME.Mimic.Claimed")', script)
        self.assertIn('Allow Repeat Mimic Transformations', (SRC / "MMEAlertsMCM.psc").read_text())

    def test_volunteer_fullness_and_activation_scope(self):
        from test_tentacle_tiers import translate
        alerts = (SRC / "MMEMimicAlerts.psc").read_text()
        scope = {}
        exec(translate("MeetsVolunteerFullness", "current,maximum", alerts), scope)
        qualifies = scope["MeetsVolunteerFullness"]
        self.assertEqual([qualifies(n, 10) for n in (4.99, 5, 10)], [False, True, True])
        self.assertFalse(qualifies(0, 0))
        self.assertIn("If qualifies\n                eligible += 1\n                If Utility.RandomInt(1, eligible) == 1", alerts)
        for src in (SRC, ROOT / "fomod/choices/ostim-only/Source/Scripts"):
            chest = (src / "MMEDungeonSurprise.psc").read_text()
            self.assertIn("VolunteerOpener == akActionRef && VolunteerEpoch ==", chest)
            self.assertIn("StartBlockReason(Self, opener, VolunteerFeeding)", chest)
            self.assertEqual(chest.count("StartBlockReason(Self, maid, True)"), 2)
            placement = (src / "MMEMimicPlacement.psc").read_text()
            self.assertIn("Bool shoutVolunteer = False", placement)
            self.assertIn("If !shoutVolunteer && now < nextAllowed", placement)

    def test_mimic_audio_is_optional_without_disabling_the_reveal(self):
        alerts = (SRC / "MMEMimicAlerts.psc").read_text()
        cue = alerts.index('MMEReactionSounds.PlayEffect(flops, found, "enableMimicSounds")')
        self.assertIn("EndIf", alerts[cue:alerts.index("glow.Play(found", cue)])
        volunteer = (SRC / "MMEDungeonSurprise.psc").read_text()
        self.assertIn('If MMEReactionSounds.Enabled("enableMimicSounds")', volunteer)
        self.assertIn('MMEReactionSounds.PlayEffect(milk.MilkSound, target)',
                      (SRC / "MMETrapMilking.psc").read_text())

    def test_pools(self):
        pools = json.loads((ROOT / "SKSE/Plugins/StorageUtilData/MMEAlerts/MimicAlerts.json").read_text(encoding="utf-8"))
        for key in ("room", "hit", "miss"):
            self.assertEqual(len(set(pools[key])), 5)
            self.assertTrue(all(0 < len(line) < 90 for line in pools[key]))

    def test_volunteer(self):
        script = (SRC / "MMEMimicAlerts.psc").read_text()
        self.assertIn("Function ApproachStep", script)
        self.assertIn('"mimicVolunteer", 1', script)
        pools = json.loads((ROOT / "SKSE/Plugins/StorageUtilData/MMEAlerts/MimicAlerts.json").read_text())
        self.assertEqual(len(pools["notifications"]["mimic_shout_begin"]), 5)
        self.assertTrue(all(len(line) < 90 for line in pools["notifications"]["mimic_shout_begin"]))

    def test_one_reveal_per_core_release(self):
        effect = (SRC / "MMEBreastfeedingShoutEffect.psc").read_text()
        self.assertEqual(effect.count('SendModEvent("MMEMimicChorusReleased", "", Tier)'), 1)
        self.assertNotIn("MMEMimicAlerts.OnVoice", (SRC / "MMEDrinkTracker.psc").read_text())

    def test_volunteer_run_uses_walkable_destination(self):
        script = (SRC / "MMEDungeonSurprise.psc").read_text()
        self.assertIn("ActorUtil.AddPackageOverride(maid, travel", script)
        self.assertIn("goal.ForceRefTo(VolunteerDestination)", script)
        self.assertIn("before fallback | distance=", script)

    def test_volunteer_wardrobe_handoff(self):
        script = (SRC / "MMEDungeonSurprise.psc").read_text()
        approach = script.split("Function Approach(Actor")[1].split("EndFunction")[0]
        self.assertLess(approach.index("MMEDungeonTrapEquipment.Strip(maid"), approach.index("ActorUtil.AddPackageOverride"))
        self.assertIn("CancelVolunteerWardrobe(maid", approach)
        self.assertIn("If !preStripped", script)

    def test_sprint_checked_and_released(self):
        script = (SRC / "MMEDungeonSurprise.psc").read_text()
        for value in ('"SprintStart"', '"SprintStop"', 'maid.IsSprinting()', 'sprint observed'):
            self.assertIn(value, script)

    def test_selection_narration(self):
        script = (SRC / "MMEDungeonSurprise.psc").read_text()
        self.assertLess(script.index("MMEMimicAlerts.NarrateSelection(maid)"), script.index("MMEDungeonTrapEquipment.Strip(maid"))
        self.assertEqual(script.count("MMEMimicAlerts.NarrateSelection("), 1)
    def test_ordinary_chance(self):
        from test_tentacle_tiers import translate
        namespace = {}
        exec(translate("WinsRoll", "roll,chance", (SRC / "MMEMimicPlacement.psc").read_text()), namespace)
        wins = namespace["WinsRoll"]
        for chance in range(0, 101, 5):
            self.assertEqual(sum(wins(roll,chance) for roll in range(1,101)), chance)

    def test_transform_cooldown_boundaries(self):
        from test_tentacle_tiers import translate
        namespace = {}
        exec(translate("CooldownReady", "elapsed", (SRC / "MMEMimicAlerts.psc").read_text()), namespace)
        self.assertFalse(namespace["CooldownReady"](59.99))
        self.assertTrue(namespace["CooldownReady"](60.0))

    def test_transform_spends_only_an_eligible_roll(self):
        from types import SimpleNamespace as NS
        from unittest.mock import Mock
        from test_tentacle_tiers import Memory, translate

        storage = Memory()
        storage.UnsetIntValue = storage.UnsetFloatValue
        chest = NS(IsDisabled=lambda: False, GetKey=lambda: None)
        chest = Mock(wraps=chest)
        area = NS(GetNumRefs=lambda _: 1, GetNthRef=lambda *_: chest)
        player = Mock()
        player.GetParentCell.return_value = area
        player.GetDistance.return_value = 300
        switches = {"mimicShoutChance": 30}
        seconds = [100]
        placement = Mock()
        placement.ExternalEnabled.return_value = False
        placement.CanReplace.return_value = True
        placement.WinsRoll.side_effect = lambda roll, chance: roll <= chance
        safety = Mock()
        safety.IsSafeMimicChest.return_value = False
        safety.IsOrdinaryMimicChest.return_value = False
        rolls = Mock(side_effect=[31, 30])
        scope = dict(MMEChestEventPool=NS(ScopeAllows=lambda chest: True), StorageUtil=storage, MMEMimicPlacement=placement,
                     MMEExtensionsNative=safety, MMEDevQuickStart=NS(Enabled=lambda: False),
                     Utility=NS(GetCurrentRealTime=lambda: seconds[0], RandomInt=rolls),
                     MMELog=NS(IsDiagnosticEnabled=lambda: False),
                     JsonUtil=NS(GetIntValue=lambda _, k, d: switches.get(k, d)),
                     InReach=lambda *_: True)
        script = (SRC / "MMEMimicAlerts.psc").read_text()
        script = script.replace("ObjectReference chosen", "Actor chosen = None")
        script = script.replace("ObjectReference result", "Actor result = None")
        script = script.replace("ObjectReference chest =", "Actor chest =")
        script = "\n".join("                    Bool diagnosticOnly = True" if "MMELog.Diagnostic(" in line
                           else line for line in script.splitlines()
                           if "MMELog.MasterDiagnostic(" not in line)
        for name, args in (("ShoutMayReuse", "claimed,allowRepeat"), ("CooldownReady", "elapsed"), ("TryTransform", "player,area,epoch")):
            exec(translate(name, args, script), scope)
        transform = lambda: scope["TryTransform"](player, area, 1)
        self.assertIsNone(transform())  # Protected chest spends nothing.
        safety.IsOrdinaryMimicChest.return_value = True
        switches["mimicShoutTransform"] = 0
        self.assertIsNone(transform())
        switches["mimicShoutTransform"] = 1
        self.assertIsNone(transform())  # Roll 31 misses.
        seconds[0] += 59
        self.assertIsNone(transform())
        self.assertEqual(rolls.call_count, 1)
        seconds[0] += 1
        self.assertIs(transform(), placement.CreateProxy.return_value)
        placement.CreateProxy.assert_called_once_with(chest, "Ordinary", None, False)

    def test_hooks(self):
        self.assertIn("MMEMimicAlerts.Placed(proxy)", (SRC / "MMEMimicPlacement.psc").read_text())
        self.assertIn("MMEMimicAlertTests.Run()", (SRC / "MMERegressionTests.psc").read_text())
        self.assertIn("MMEMimicAlerts.Contact", (SRC / "MMEDungeonSurprise.psc").read_text())
        self.assertIn("MimicAlerts.json", (ROOT / "build-package.ps1").read_text())

if __name__ == "__main__":
    unittest.main()
