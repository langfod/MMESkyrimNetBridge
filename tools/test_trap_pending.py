"""Execute production trap aftermath/audio paths with mocked engine boundaries."""
from pathlib import Path
from types import SimpleNamespace as NS
import json,unittest
from test_tentacle_tiers import translate,Memory
ROOT=Path(__file__).resolve().parents[1]
MILK=(ROOT/'Source/Scripts/MMETrapMilking.psc').read_text()
SEQ=(ROOT/'Source/Scripts/MMEDungeonSurprise.psc').read_text()
class Aftermath(unittest.TestCase):
 def setUp(self):
  self.calls=[];self.live=True;self.roll=0;self.pose=True
  actor=NS(SetVehicle=lambda _:self.calls.append('detach'),PlayIdle=lambda _:self.pose)
  self.ns={'ShowEncounterStory':lambda complete:self.calls.append(('story',complete)),'Phase':3,'Outcome':True,'Subject':actor,'ExitAnchor':None,'MilkState':1,'Removed':5.,'Kind':2,'Deadline':0,
   'Owner':'trap','ExhaustionRequest':0,'MMEExhaustion':NS(Start=lambda *a:self.calls.append(('exhaustion',a[1:])) or int(self.pose)), 'IsLive':lambda:self.live,'Finish':lambda x:self.calls.append(('finish',x)),
   'Debug':NS(SendAnimationEvent=lambda a,e:self.calls.append(('event',e))),
   'MMETrapMilking':NS(Finish=lambda *a:self.calls.append(('effects',a[2]))),
   'PublishReleaseText':lambda:self.calls.append(('text',True)),
   'MMEDungeonTrapText':NS(PublishWithEffects=lambda *a:self.calls.append(('text',a[3]))),
   'Game':NS(GetModByName=lambda _:0,GetFormFromFile=lambda i,p:self.calls.append(('pose',i)) or object()),
   'Utility':NS(RandomInt=lambda *a:self.roll,GetCurrentRealTime=lambda:100.),
   'MMEReactionSounds':NS(PlayNewMilkMaidMoan=lambda _:self.calls.append('new-voice')),
   'RegisterForSingleUpdate':lambda t:self.calls.append(('timer',t)),'Fail':lambda reason:self.calls.append(('fail',reason))}
  source=SEQ.replace('Idle pose =','Actor pose =').replace(' as Idle','')
  code=translate('BeginAftermath','',source).splitlines();code.insert(1,'    global Phase,Deadline,ExhaustionRequest')
  exec('\n'.join(code),self.ns)
 def test_existing_uses_borrowed_exhaustion_service(self):
  self.ns['BeginAftermath']()
  self.assertIn(('exhaustion',(10.0,-1,'trap')),self.calls)
  self.assertNotIn('new-voice',self.calls)
  self.assertEqual(self.ns['Deadline'],112);self.assertEqual(self.ns['Phase'],4)
 def test_new_maid_uses_exhaustion_and_creature_story(self):
  self.ns['MilkState']=2;self.ns['BeginAftermath']()
  self.assertIn(('exhaustion',(10.0,-1,'trap')),self.calls)
  self.assertIn(('story',True),self.calls);self.assertNotIn('new-voice',self.calls)
 def test_duplicate_exit_does_not_repeat_effects(self):
  self.ns['BeginAftermath']();self.ns['BeginAftermath']()
  self.assertEqual(self.calls.count(('effects',True)),1);self.assertEqual(self.calls.count(('text',True)),1)
 def test_abort_never_gives_completion(self):
  self.ns['Outcome']=False;self.ns['BeginAftermath']()
  self.assertEqual(self.calls,[('finish',False)])
 def test_missing_exhaustion_is_failure_with_cleanup(self):
  self.pose=False;self.ns['BeginAftermath']()
  self.assertIn(('finish',False),self.calls)
 def test_new_maid_exhaustion_does_not_require_zaz(self):
  self.ns['MilkState']=2;self.ns['Game'].GetModByName=lambda _:255;self.ns['BeginAftermath']()
  self.assertIn(('exhaustion',(10.0,-1,'trap')),self.calls);self.assertNotIn(('finish',False),self.calls)
class Audio(unittest.TestCase):
 def setUp(self):
  self.store=Memory();self.store.UnsetIntValue=self.store.UnsetFloatValue
  self.calls=[];self.now=1.;self.enabled=True;self.session=1;self.actor='actor';self.nextHandle=10
  def play(a):self.nextHandle+=1;self.calls.append(('play',self.nextHandle));return self.nextHandle
  self.ns={'StorageUtil':self.store,'Utility':NS(GetCurrentRealTime=lambda:self.now,RandomFloat=lambda *a:3.5),
   'JsonUtil':NS(GetIntValue=lambda *a:int(self.enabled),GetFloatValue=lambda *a:70.),
   'Sound':NS(StopInstance=lambda h:self.calls.append(('stop',h)),SetInstanceVolume=lambda h,v:self.calls.append(('volume',v))),
   'MMEReactionSounds':NS(Resolve=lambda *a:NS(Play=play)),
   'MMEExtensionsNative':NS(GetMovementSlapSession=lambda:self.session),
   'MMELog':NS(MasterDiagnostic=lambda _:None)}
  source=MILK.replace('Sound voice =','Actor voice =')
  code=translate('UpdateVoice','target',source).replace('+ target','+ str(target)').replace('+ instance','+ str(instance)')
  exec(code,self.ns);exec(translate('Silence','target',source),self.ns);exec(translate('Stop','target',source),self.ns)
 def test_repeats_random_pool_with_stop_before_replacement(self):
  self.ns['UpdateVoice'](self.actor);self.now=2;self.ns['UpdateVoice'](self.actor)
  self.assertEqual(sum(c[0]=='play' for c in self.calls),1)
  self.now=5;self.ns['UpdateVoice'](self.actor)
  self.assertLess(self.calls.index(('stop',11)),self.calls.index(('play',12)))
  self.assertIn(('volume',.7),self.calls)
 def test_toggle_stops_voice_and_does_not_restart(self):
  self.ns['UpdateVoice'](self.actor);self.enabled=False;self.ns['UpdateVoice'](self.actor)
  self.assertIn(('stop',11),self.calls);self.assertEqual(sum(c[0]=='play' for c in self.calls),1)
 def test_old_session_handle_is_never_stopped(self):
  self.store.SetIntValue(self.actor,'MME.TrapMilk.Epoch',1)
  self.store.SetIntValue(self.actor,'MME.TrapMilk.Sound',44)
  self.session=2;self.ns['Stop'](self.actor);self.assertEqual(self.calls,[])
  self.assertEqual(self.store.GetIntValue(self.actor,'MME.TrapMilk.Sound',-1),-1)
 def test_current_session_stops_both_channels_and_clears(self):
  for key,v in [('Epoch',1),('Sound',44),('Voice',45),('Active',1)]:self.store.SetIntValue(self.actor,'MME.TrapMilk.'+key,v)
  self.ns['Stop'](self.actor);self.assertIn(('stop',44),self.calls);self.assertIn(('stop',45),self.calls)
  self.assertEqual(self.store.GetIntValue(self.actor,'MME.TrapMilk.Active',0),0)
class FinishOnce(unittest.TestCase):
 def test_completion_is_once_per_current_session(self):
  store=Memory();calls=[]
  store.SetIntValue('a','MME.TrapMilk.Active',1);store.SetIntValue('a','MME.TrapMilk.Epoch',7);store.SetIntValue('a','MME.TrapMilk.MilkEffects',1)
  ns={'StorageUtil':store,'MMEExtensionsNative':NS(GetMovementSlapSession=lambda:7),
   'Stop':lambda a:store.SetIntValue(a,'MME.TrapMilk.Active',0),'Complete':lambda *a:calls.append(a)}
  exec(translate('Finish','target,removed,completed=False,kind=2',MILK),ns)
  ns['Finish']('a',5,True);ns['Finish']('a',5,True);self.assertEqual(len(calls),1)
  store.SetIntValue('a','MME.TrapMilk.Active',1);store.SetIntValue('a','MME.TrapMilk.MilkEffects',0)
  ns['Finish']('a',5,True);self.assertEqual(len(calls),1)
  store.SetIntValue('a','MME.TrapMilk.MilkEffects',1)
  store.SetIntValue('a','MME.TrapMilk.Active',1);store.SetIntValue('a','MME.TrapMilk.Epoch',6)
  ns['Finish']('a',5,True);self.assertEqual(len(calls),1)
class Text(unittest.TestCase):
 def test_complete_authored_pools_fit_notifications(self):
  d=json.loads((ROOT/'SKSE/Plugins/StorageUtilData/MMEAlerts/DungeonTraps.json').read_text(encoding='utf-8'))
  self.assertEqual(len(d['notifications']),6)
  for route,pool in d['notifications'].items():
   self.assertEqual(len(pool),5);self.assertEqual(len(set(pool)),5)
   self.assertTrue(all(len(t)<=90 and '{actor}' in t for t in pool))
   self.assertIn(route,d['narration'])

class WormGuard(unittest.TestCase):
 def setUp(self):
  self.calls=[];self.safe=True;self.key=None;self.quick=False;self.dev=False
  source=(ROOT/'Source/Scripts/MMEChestEventPool.psc').read_text().replace('ObjectReference chest','Actor chest').replace('Trace(', 'Observe(')
  self.chest=NS(GetKey=lambda:self.key)
  self.ns={'Observe':lambda detail:None,'MMEDevQuickStart':NS(Enabled=lambda:self.dev),
   'JsonUtil':NS(GetIntValue=lambda p,k,d:int(self.quick) if p.endswith('QuickStart') else 0),
   'MMEExtensionsNative':NS(GetWormChestBlockReason=lambda c,q,t:self.calls.append(q) or ('' if self.safe else 'owned reference'))}
  exec(translate('WormChestAllowed','chest',source).replace('+ chest', '+ str(chest)'),self.ns)
 def test_keyed_chest_never_reaches_native(self):
  self.key=object();self.assertFalse(self.ns['WormChestAllowed'](self.chest));self.assertEqual(self.calls,[])
 def test_safety_denial_is_authoritative(self):
  self.safe=False;self.assertFalse(self.ns['WormChestAllowed'](self.chest))
 def test_quickstart_or_developer_requests_only_exact_native_exception(self):
  for quick,dev,expected in [(False,False,False),(True,False,True),(False,True,True)]:
   self.quick=quick;self.dev=dev;self.ns['WormChestAllowed'](self.chest);self.assertEqual(self.calls[-1],expected)

if __name__=='__main__':unittest.main()
