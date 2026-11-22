"""Production charge sounds and owner-safe framework approach handoff."""
import re,unittest
from pathlib import Path
from types import SimpleNamespace as NS
from test_tentacle_tiers import translate
ROOT=Path(__file__).resolve().parents[1]/'Source/Scripts'
class Repairs(unittest.TestCase):
    def test_each_release_tier_resolves_the_correct_sound(self):
        source = (ROOT/'MMEShoutBreastfeedingBridge.psc').read_text().replace('Sound reaction =', 'Actor reaction =').replace(' as Sound','')
        source = re.sub(r'(?m)^([ \t]*)MMELog\.[^\n]+', r'\1Noop()', source)
        played, gains = [], []
        enabled = [1]
        ns = dict(JsonUtil=NS(GetIntValue=lambda *a: enabled[0], GetFloatValue=lambda *a: 80.0),
                  Game=NS(GetPlayer=lambda: 'player',GetFormFromFile=lambda marker,plugin:NS(Play=lambda target: played.append(marker) or 7)), Noop=lambda: None,
                  MMEReactionSounds=NS(GetMarkerFormID=lambda actor, marker: 0x856),
                  Sound=NS(SetInstanceVolume=lambda *a: gains.append(a)))
        exec(translate('PlayTierMoan', 'tier', source), ns)
        for tier in (1, 2, 3):
            ns['PlayTierMoan'](tier)
        self.assertEqual(played, [0xFAF])
        self.assertEqual(gains, [(7, .8)])
        enabled[0] = 0
        ns['PlayTierMoan'](3)
        self.assertEqual(len(played), 1)

    def test_only_matching_owner_releases_approach_hold(self):
        source = (ROOT/'MMEActorPreparation.psc').read_text().replace('Package hold =', 'Actor hold =')
        source = re.sub(r'(?m)^([ \t]*)MMELog\.[^\n]+', r'\1Noop()', source)
        removed, evaluated = [], []
        npc = NS(EvaluatePackage=lambda: evaluated.append(True))
        ns = dict(OwnerKey=lambda: 'owner', HoldPackage=lambda: 'hold', Noop=lambda: None,
                  StorageUtil=NS(GetStringValue=lambda *a: 'ours'),
                  Game=NS(GetPlayer=lambda: 'player',GetFormFromFile=lambda marker,plugin:NS(Play=lambda target: played.append(marker) or 7)),
                  ActorUtil=NS(RemovePackageOverride=lambda *a: removed.append(a)))
        exec(translate('ReleaseFrameworkHold', 'target, owner', source), ns)
        self.assertFalse(ns['ReleaseFrameworkHold'](npc, 'someone-else'))
        self.assertEqual(removed, [])
        self.assertTrue(ns['ReleaseFrameworkHold'](npc, 'ours'))
        self.assertEqual(removed, [(npc, 'hold')])
        self.assertEqual(evaluated, [True])

    def test_dedicated_scene_disables_bed_and_foreplay_before_commit(self):
        source=(ROOT/'MMESexLabBreastfeedingBackend.psc').read_text()
        source=source.replace('ActorBase ', 'Actor ').replace('sslBaseAnimation animation =','Actor animation =').replace('sslBaseAnimation[] animations = new sslBaseAnimation[1]','Actor animations = [None]').replace('sslThreadModel model =','Actor model =').replace('sslThreadController thread =','Actor thread =')
        source=re.sub(r'(?m)^([ \t]*)MMELog\.[^\n]+',r'\1Noop()',source)
        calls=[]
        model=NS(tid=7,AddActor=lambda *a:0,SetAnimations=lambda *a:calls.append('animations'),SetHook=lambda *a:calls.append('hook'),DisableBedUse=lambda flag:calls.append(('bed',flag)),DisableLeadIn=lambda flag:calls.append(('lead',flag)),StartThread=lambda:calls.append('commit') or NS())
        milk=NS(SexLab=NS(AnimSlots=NS(GetbyRegistrar=lambda *a:object()),NewThread=lambda:model))
        actor=NS(GetLeveledActorBase=lambda:None)
        ns=dict(IsAvailable=lambda *a:True,MMELockProtection=NS(EnsurePair=lambda *a:True),MMEShoutBreastfeedingBridge=NS(CanStrip=lambda *a:True),Noop=lambda:None)
        exec(translate('StartBreastfeeding','milkController, milkSource, drinker, hookName',source),ns)
        self.assertEqual(ns['StartBreastfeeding'](milk,actor,actor,'test'),7)
        self.assertLess(calls.index(('bed',True)),calls.index('commit'))
        self.assertLess(calls.index(('lead',True)),calls.index('commit'))
if __name__=='__main__':unittest.main()
