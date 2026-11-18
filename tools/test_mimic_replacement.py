from pathlib import Path
from types import SimpleNamespace as NS
import unittest,json
from test_tentacle_tiers import translate
ROOT=Path(__file__).resolve().parents[1]
POOL=(ROOT/'Source/Scripts/MMEChestEventPool.psc').read_text()
SEQ=(ROOT/'Source/Scripts/MMEDungeonSurprise.psc').read_text()
class Replacement(unittest.TestCase):
 def test_compatible_model_only(self):
  ns={};exec(translate('IsCompatibleMimicChest','chest',POOL),ns)
  for model,want in [('Clutter\\Ruins\\Ruins_LargeChest.nif',True),('Clutter\\Common\\ChestSmall.nif',False)]:
   chest=NS(GetBaseObject=lambda:NS(GetWorldModelPath=lambda:model));self.assertEqual(ns['IsCompatibleMimicChest'](chest),want)
 def test_test_gate_requires_developer_and_resources(self):
  for dev,resources in [(False,True),(True,False),(True,True)]:
   ns={'MMEDevQuickStart':NS(Enabled=lambda:dev),'ResourcesAvailable':lambda:resources,'Game':NS(GetFormFromFile=lambda *a:NS(HasForm=lambda _:True))}
   exec(translate('IsTestChest','chest',POOL.replace('FormList','Actor').replace(' as Actor','')),ns);self.assertEqual(ns['IsTestChest']('chest'),dev and resources)
 def test_stale_audio_ids_never_stopped_after_load(self):
  calls=[];ns={'Epoch':1,'MilkSoundInstance':4,'MoanSoundInstance':5,'MMEExtensionsNative':NS(GetMovementSlapSession=lambda:2),'Sound':NS(StopInstance=lambda n:calls.append(n))}
  code=translate('StopMilkingAudio','',SEQ).splitlines();code.insert(1,'    global MilkSoundInstance,MoanSoundInstance');exec('\n'.join(code),ns);ns['StopMilkingAudio']();self.assertEqual(calls,[]);self.assertEqual(ns['MilkSoundInstance'],-1)
if __name__=='__main__':unittest.main()
