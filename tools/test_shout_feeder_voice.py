"""Execute the request-owned feeder dispatch, readiness and cancellation paths."""
from pathlib import Path
from types import SimpleNamespace as NS
import re,unittest
from test_tentacle_tiers import translate
from test_direct_prompt_state import Store
from test_breastfeeding_prompt_backend import load
R=Path(__file__).resolve().parents[1]
D=(R/'Source/Scripts/MMEDebug.psc').read_text(encoding='utf-8')
V=(R/'Source/Scripts/MMEAlertsSkyrimNet.psc').read_text(encoding='utf-8')
class Tests(unittest.TestCase):
 def setUp(self):
  self.npc=object();self.player=object();self.now=100.;self.epoch=7;self.enabled=True;self.calls=[];self.alarms=[];self.result=0;self.store=Store()
  for k,v in [('MME.Prompt.Ready',1),('MME.Prompt.Epoch',11)]:self.store.SetIntValue(self.npc,k,v)
  self.store.SetIntValue(None,'MME.Prompt.Epoch',11)
  self.store.SetStringValue(self.npc,'MME.Prompt.Role','source');self.store.SetStringValue(self.npc,'MME.Prompt.Guidance','approved cue')
  self.ns=dict(BFRequest=1,BFEpoch=7,BFCaller='Shout',BFState='started',BFCancelled=False,BFStopRequested=False,BFSource=self.npc,BFDrinker=self.player,BFFeederReactionState=0,BFFeederReactionDeadline=105.,
   Game=NS(GetPlayer=lambda:self.player),Utility=NS(GetCurrentRealTime=lambda:self.now),StorageUtil=self.store,
   MMEExtensionsNative=NS(GetMovementSlapSession=lambda:self.epoch),MMEActorPromptState=NS(Refresh=lambda a:None),
   MMEShoutBreastfeedingBridge=NS(Alarm=lambda *a:self.alarms.append(a)),
   MMEAlertsSkyrimNet=NS(IsShoutPlayerVoiceEnabled=lambda:self.enabled,BreastfeedingPromptRole=lambda a:'source',RequestShoutFeederReaction=lambda *a:self.calls.append(a) or self.result))
  source=re.sub(r'(?m)^\s*MMELog\.[^\n]+','',D)
  globals_=', '.join(k for k in self.ns if k.startswith('BF'))
  for name,args in [('IsShoutFeederRequestCurrent','requestID, requestEpoch'),('TryShoutFeederReaction','')]:
   lines=translate(name,args,source).splitlines();lines.insert(1,'    global '+globals_);exec('\n'.join(lines),self.ns)
 def run_request(self):self.ns['TryShoutFeederReaction']()
 def test_one_request_for_feeder_not_drinker(self):
  self.run_request();self.run_request();self.assertEqual([(self.npc,self.player,1)],self.calls);self.assertEqual(2,self.ns['BFFeederReactionState'])
 def test_readiness_wait_is_bounded_and_retry_stops_after_acceptance(self):
  self.store.SetIntValue(self.npc,'MME.Prompt.Ready',0);self.run_request();self.assertEqual([],self.calls);self.assertEqual(0,self.ns['BFFeederReactionState'])
  self.store.SetIntValue(self.npc,'MME.Prompt.Ready',1);self.run_request();self.assertEqual(1,len(self.calls))
 def test_context_timeout_alarms_once_without_dispatch(self):
  self.store.SetIntValue(self.npc,'MME.Prompt.Ready',0);self.now=106.;self.run_request();self.run_request();self.assertEqual(1,len(self.alarms));self.assertEqual([],self.calls)
 def test_cancel_load_end_and_player_feeder_do_not_dispatch(self):
  for key,value in [('BFCancelled',True),('BFStopRequested',True),('BFState','completed'),('BFSource',self.player)]:
   self.setUp()
   if key=='BFSource':value=self.player
   self.ns[key]=value;self.run_request();self.assertEqual([],self.calls)
  self.setUp();self.epoch=8;self.run_request();self.assertEqual([],self.calls)
 def test_reentry_cannot_duplicate_and_replaced_request_is_discarded(self):
  self.ns['MMEActorPromptState'].Refresh=lambda a:self.run_request()
  self.run_request();self.assertEqual(1,len(self.calls))
  self.setUp();self.ns['MMEActorPromptState'].Refresh=lambda a:self.ns.update(BFRequest=2)
  self.run_request();self.assertEqual([],self.calls)
 def test_disabled_and_failed_api_are_not_retried(self):
  self.enabled=False;self.run_request();self.assertEqual([],self.calls)
  self.setUp();self.result=1;self.run_request();self.run_request();self.assertEqual(1,len(self.calls));self.assertEqual(3,self.ns['BFFeederReactionState'])
 def test_installed_api_argument_order_and_current_scene_gate(self):
  calls=[];current=['started']
  ns=dict(IsShoutPlayerVoiceEnabled=lambda:True,Game=NS(GetPlayer=lambda:self.player,GetFormFromFile=lambda *a:NS(GetBreastfeedingRequestState=lambda i:current[0],IsShoutBreastfeedingSource=lambda a:True)),
   MMEShoutBreastfeedingBridge=NS(Safe=lambda a:True,Alarm=lambda *a:None),ResolveActorName=lambda *a:'Hulda',MMENarrationText=NS(Text=lambda *a:'approved cue'),
   MMEDialogueKnowledge=NS(Append=lambda p,a:p),SkyrimNetApi=NS(DirectNarration=lambda *a:calls.append(a) or 0))
  load('RequestShoutFeederReaction','feeder, drinker, requestID',V,ns)
  self.assertEqual(0,ns['RequestShoutFeederReaction'](self.npc,self.player,1));self.assertEqual([('approved cue',self.npc,self.player)],calls)
  current[0]='aborted';self.assertEqual(-1,ns['RequestShoutFeederReaction'](self.npc,self.player,1));self.assertEqual(1,len(calls))
if __name__=='__main__':unittest.main()
