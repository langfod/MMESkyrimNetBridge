"""Execute production story routing and clock compensation with engine boundaries mocked."""
from pathlib import Path
from types import SimpleNamespace as NS
import json,unittest
from test_tentacle_tiers import translate,Memory
ROOT=Path(__file__).resolve().parents[1]
SEQ=(ROOT/'Source/Scripts/MMEDungeonSurprise.psc').read_text()
TEXT=(ROOT/'Source/Scripts/MMEDungeonTrapText.psc').read_text()
EX=(ROOT/'Source/Scripts/MMEExhaustion.psc').read_text()
class Routes(unittest.TestCase):
 def test_actual_resource_boundaries(self):
  ns={'MME_Storage':NS(getMilkCurrent=lambda a:a)};exec(translate('StoryRoute','subject,kind,milkState,complete,removed',TEXT),ns)
  pools=json.loads((ROOT/'SKSE/Plugins/StorageUtilData/MMEAlerts/DungeonTrapStories.json').read_text())['stringList']
  for kind,creature in [(1,'worm'),(2,'mimic')]:
   for args,suffix in [((4,kind,1,False,0),'begin'),((0,kind,2,False,0),'begin_new'),((0,kind,1,False,0),'begin_presentation'),((4,kind,0,False,0),'begin_presentation'),((0,kind,1,True,4),'complete'),((2,kind,1,True,2),'complete_partial'),((0,kind,1,True,0),'complete_presentation'),((0,kind,0,True,0),'complete_presentation')]:
    key=ns['StoryRoute'](*args);self.assertEqual(key,creature+'_'+suffix);self.assertIn(key,pools)
  for pool in pools.values():
   self.assertTrue(pool)
   for text in pool:self.assertIn('{ActorName}',text)
class Clocks(unittest.TestCase):
 def test_reading_time_preserves_capture_and_exhaustion(self):
  calls=[];ns={'StoryPending':True,'StoryStarted':10.,'Phase':2,'Deadline':20.,'LastTick':10.,'HoldStarted':10.,'Subject':'actor','ExhaustionRequest':7,'IsLive':lambda:True,'UnregisterForMenu':lambda _:None,'Utility':NS(GetCurrentRealTime=lambda:70.),'MMEExhaustion':NS(ResumeAfterStory=lambda *a:calls.append(a))}
  code=translate('ResumeStoryClock','',SEQ).splitlines();code.insert(1,'    global StoryPending,Deadline,LastTick,HoldStarted')
  exec('\n'.join(code),ns);ns['ResumeStoryClock']()
  self.assertEqual((ns['Deadline'],ns['LastTick'],ns['HoldStarted']),(80,70,70));self.assertFalse(ns['StoryPending'])
  ns['ResumeStoryClock']();self.assertEqual(ns['Deadline'],80)
  ns.update(StoryPending=True,Phase=4);ns['ResumeStoryClock']();self.assertEqual(calls,[('actor',7)])
 def test_exhaustion_pause_is_request_scoped_and_idempotent(self):
  mem=Memory();mem.HasFloatValue=lambda a,k:(a,k) in mem.values
  mem.AdjustFloatValue=lambda a,k,v:mem.SetFloatValue(a,k,mem.GetFloatValue(a,k)+v)
  now=[10.];ns={'StorageUtil':mem,'Root':lambda:'x.','Utility':NS(GetCurrentRealTime=lambda:now[0])}
  for f,args in [('PauseForStory','target,request'),('ResumeAfterStory','target,request')]:exec(translate(f,args,EX),ns)
  mem.SetIntValue('a','x.Request',7);mem.SetFloatValue('a','x.Due',20)
  self.assertFalse(ns['PauseForStory']('a',6));self.assertTrue(ns['PauseForStory']('a',7))
  now[0]=70;ns['PauseForStory']('a',7);ns['ResumeAfterStory']('a',6);self.assertEqual(mem.GetFloatValue('a','x.Due'),20)
  ns['ResumeAfterStory']('a',7);self.assertEqual(mem.GetFloatValue('a','x.Due'),80)
  ns['ResumeAfterStory']('a',7);self.assertEqual(mem.GetFloatValue('a','x.Due'),80)
class Stages(unittest.TestCase):
 def test_toggle_duplicate_and_npc(self):
  ns={'Subject':'npc','Kind':2,'MilkState':1,'Removed':4,'Phase':2,'ReleaseConfirmed':False,'EndStoryShown':False,'BeginStoryShown':False,'IsLive':lambda:True,'JsonUtil':NS(GetIntValue=lambda *a:1),'UI':NS(IsMenuOpen=lambda _:False),'RegisterForMenu':lambda _:None,'Utility':NS(GetCurrentRealTime=lambda:10),'MMEDungeonTrapText':NS(ShowStory=lambda *a:True),'MMEExhaustion':NS(PauseForStory=lambda *a:True),'ExhaustionRequest':7,'ResumeStoryClock':lambda:None}
  code=translate('ShowEncounterStory','complete',SEQ).splitlines();code.insert(1,'    global EndStoryShown,BeginStoryShown,StoryPending,StoryOpened,StoryStarted')
  exec('\n'.join(code),ns);self.assertTrue(ns['ShowEncounterStory'](False));self.assertFalse(ns['ShowEncounterStory'](False))
  ns.update(Phase=4,ReleaseConfirmed=True);self.assertTrue(ns['ShowEncounterStory'](True));self.assertFalse(ns['ShowEncounterStory'](True))
  ns.update(Phase=2,BeginStoryShown=False);ns['JsonUtil'].GetIntValue=lambda *a:0
  self.assertFalse(ns['ShowEncounterStory'](False));self.assertTrue(ns['BeginStoryShown'])
if __name__=='__main__':unittest.main()
