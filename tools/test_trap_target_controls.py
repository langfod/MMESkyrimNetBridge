from pathlib import Path
import unittest
from test_tentacle_tiers import translate

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "Source/Scripts"

class TargetControls(unittest.TestCase):
    def test_outcome_settings(self):
        scope = {}
        exec(translate("AllyKey", "mode", (SRC / "MMEChestTrapTargets.psc").read_text()), scope)
        keys = [scope["AllyKey"](mode) for mode in (5, 14, 1, 2, 3)]
        self.assertEqual(len(set(keys)), 5)
        self.assertEqual(scope["AllyKey"](4), keys[3])
        self.assertEqual(scope["AllyKey"](16), keys[1])

    def test_selects_only_an_allowed_scope(self):
        from types import SimpleNamespace as NS
        class Actor:
            def IsPlayerTeammate(self): return True
            def GetParentCell(self):
                return NS(GetNumRefs=lambda _: 1, GetNthRef=lambda *_: ally)
        player, ally = Actor(), Actor()
        code = (SRC / "MMEChestTrapTargets.psc").read_text().replace("new Actor[128]", "[None] * 128").replace("Cell currentCell =", "currentCell =")
        for pc, allies, male, expected in [
            (True, False, False, player), (False, True, False, ally),
            (True, True, False, ally), (False, False, False, None),
            (True, True, True, ally), (True, False, True, None)
        ]:
            scope = dict(Game=NS(GetPlayer=lambda: player), EnsureSettings=lambda: None,
                         IsEligible=lambda who, *_: who is ally or (pc and not male),
                         AreNearbyAlliesEnabled=lambda _: allies,
                         Utility=NS(RandomInt=lambda low, high: high))
            exec(translate("SelectTarget", "center,mode,radius", code), scope)
            self.assertIs(scope["SelectTarget"](player, 3, 1500), expected)

    def test_mimic_player_opt_out_keeps_volunteers(self):
        mimic = (SRC / "MMEDungeonSurprise.psc").read_text().split("Event OnActivate(")[1].split("EndEvent")[0]
        self.assertLess(mimic.index("opener == Game.GetPlayer() && !MMEChestTrapTargets.PlayerEnabled()"),
                        mimic.index("Begin(opener, 2)"))
        self.assertIn("loot.Activate(opener, True)", mimic)
        invite = (SRC / "MMEMimicAlerts.psc").read_text().split("Function Invite(")[1].split("EndFunction")[0]
        self.assertIn("Available(maid, chest)", invite)
        self.assertNotIn("PlayerEnabled", invite)
        can_start = (SRC / "MMEMimicPlacement.psc").read_text().split("Function CanStart(")[1].split("EndFunction")[0]
        self.assertNotIn("PlayerEnabled", can_start)

    def test_maid_fallback_and_hostility(self):
        scope = {}
        exec(translate("SocialTargetAllowed", "hostile,trusted,milkMaid", (SRC / "MMEChestTrapTargets.psc").read_text()), scope)
        for hostile in (False, True):
            for trusted in (False, True):
                for maid in (False, True):
                    self.assertEqual(scope["SocialTargetAllowed"](hostile, trusted, maid),
                                     not hostile and (trusted or maid))

    def test_papyrus_suite_with_isolated_settings(self):
        from types import SimpleNamespace as NS
        fixture = "/MMEAlerts/Regression/TrapTargetsFixture"
        values = {}
        def settings(file):
            self.assertEqual(file, fixture)
            return values
        api = NS(GetIntValue=lambda f,k,d: settings(f).get(k,d),
                 SetIntValue=lambda f,k,v: settings(f).__setitem__(k,v),
                 HasIntValue=lambda f,k: k in settings(f),
                 ClearAll=lambda f: settings(f).clear(),
                 Unload=lambda f,save: self.assertFalse(save))
        scope = {"JsonUtil": api}
        source = (SRC / "MMEChestTrapTargets.psc").read_text()
        for name, args in [("AllyRange","settings"),("WithinRange","opener,distance,radius"),("EnsureSettings","settings"),("ReadNearbyAllies","mode,settings"),
                           ("AllyKey","mode"),("PlayerEnabled","settings"),
                           ("SocialTargetAllowed","hostile,trusted,milkMaid")]:
            exec(translate(name,args,source),scope)
        effect_source = (SRC / "MMEDungeonTrapReactions.psc").read_text()
        exec(translate("EffectKey","kind,effect",effect_source),scope)
        exec(translate("EffectEnabled","kind,effect,initial=1,settings=None",effect_source),scope)
        scope["MMEDungeonTrapReactions"] = NS(EffectEnabled=scope["EffectEnabled"])
        suite = (SRC / "MMETrapTargetTests.psc").read_text()
        scope["MMEChestTrapTargets"] = NS(**scope)
        exec(translate("BossChance","category,settings",(SRC / "MMEChestEventPool.psc").read_text()),scope)
        exec(translate("ChestEnabled","boss,settings",(SRC / "MMEChestEventPool.psc").read_text()),scope)
        scope["MMEChestEventPool"] = NS(BossChance=scope["BossChance"],ChestEnabled=scope["ChestEnabled"])
        scope["MMELog"] = NS(Alarm=self.fail)
        for name,args in [("Check","results,label,passed"),("Run","")]:
            exec(translate(name,args,suite),scope)
        self.assertEqual(scope["Run"](), [21, 0])

    def test_pool_and_menu_wiring(self):
        pool = (SRC / "MMEChestEventPool.psc").read_text()
        self.assertIn("targets[3] = MMEChestTrapTargets.SelectTarget(opener, 5", pool)
        page = (SRC / "MMEAlertsMCM.psc").read_text().split("Function DrawTrapsPage()")[1].split("SetCursorPosition(1)")[0]
        controls = page.split('Text("Trap Targets & Effects")')[1]
        labels = ["Target Player", "Target Nearby Allies", "Nearby Ally Range", "Traps Can Create Milk Maids", "Narrate Milk Maid Creation & Curses", "Trap Cooldown", "Chest Trap Mix"]
        self.assertEqual(sorted(controls.index('Text("' + l + '")') for l in labels), [controls.index('Text("' + l + '")') for l in labels])
        self.assertIn("MMETrapTargetTests.Run()", (SRC / "MMERegressionTests.psc").read_text())

if __name__ == "__main__":
    unittest.main()
