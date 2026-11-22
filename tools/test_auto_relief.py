"""Execute automatic relief's production routing and correlated completion logic.
Engine boundaries are stubs; live acceptance is tested separately in Skyrim.
"""
from pathlib import Path
from types import SimpleNamespace as NS
import unittest
from test_tentacle_tiers import Memory
from test_trap_chance import load
SOURCE=(Path(__file__).resolve().parents[1]/'Source/Scripts/MMEAutoRelief.psc').read_text()
class Relief(unittest.TestCase):
 def setUp(self):
  self.store=Memory();self.store.UnsetIntValue=self.store.UnsetFloatValue
  self.epoch=12;self.now=10.;self.menu=False;self.block='';self.calls=[];self.settings={}
  self.ns=dict(StorageUtil=self.store,Trace=lambda *a:None,Alarm=lambda *a:self.calls.append(('alarm',a)),
   JsonUtil=NS(GetIntValue=lambda f,k,d:self.settings.get(k,d)),
   MMEExtensionsNative=NS(GetMovementSlapSession=lambda:self.epoch),
   Utility=NS(GetCurrentRealTime=lambda:self.now,IsInMenuMode=lambda:self.menu),
   MMESelfMilking=NS(StartCompatible=lambda *a:self.calls.append(('self',a)) or True,IsAutoEnabled=lambda:True),
   MMEAlertsController=NS(IsExtensionsEnabled=lambda:True),
   MMEPatronEncounterAPI=NS(RequestAutoPatronFeed=lambda *a:self.calls.append(('patron',a)) or 24,CancelEncounter=lambda t:self.calls.append(('cancel',t))),
   BlockReason=lambda a:self.block,Available=lambda:True)
  for n,a in [('Root',''),('Phase','target'),('Current','target,episode'),('Chance',''),('ChoosePatron','percent,draw'),('Clear','target,reason'),('Defer','target,phaseValue'),('RunChoice','target,episode'),('Fallback','target,episode,reason'),('Outcome','target,episode,epoch,token,stateValue,feedingObserved,reason'),('NextDeadline',''),('Tick',''),('Cancel','target,reason')]:load(self.ns,n,a,SOURCE)
  for k,v in [('Episode',7),('Epoch',12),('Phase',1),('Choice',1)]:self.store.SetIntValue('maid','MME.AutoRelief.'+k,v)
  self.store.FormListAdd(None,'MME.AutoRelief.Actors','maid',False)
 def outcome(self,state='cancelled',observed=False,episode=7,epoch=12,token=24):self.ns['Outcome']('maid',episode,epoch,token,state,observed,'test')
 def test_existing_save_restores_outcome_listeners(self):
  source=(Path(__file__).resolve().parents[1]/'Source/Scripts/MMEAlertsController.psc').read_text(encoding='utf-8')
  load_branch=source.split('Event OnNativeLifecycle(',1)[1].split('If reason == "load"',1)[1].split('RegisterDeveloperChestEvent()',1)[0]
  for required in ['MMEAutoRelief.Recover()', '"MMEExtensions_AutoPatronOutcome", "OnAutoPatronOutcome"', '"MMEExtensions_BreastfeedingStarted", "OnAutomaticBreastfeedingStarted"']:self.assertIn(required,load_branch)
 def test_probability_endpoints_and_steps(self):
  for chance in range(0,101,5):self.assertEqual(chance,sum(self.ns['ChoosePatron'](chance,d) for d in range(1,101)))
 def test_chance_clamps(self):
  for value,want in [(-1,0),(50,50),(500,100)]:self.settings['autoSelfMilkingPatronChance']=value;self.assertEqual(want,self.ns['Chance']())
 def test_request_is_not_feeding(self):
  self.ns['RunChoice']('maid',7);self.assertEqual(2,self.ns['Phase']('maid'));self.assertEqual(0,self.store.GetIntValue('maid','MME.AutoRelief.Started'));self.assertEqual('patron',self.calls[0][0])
 def test_failure_defers_fallback_until_cleanup_callback_and_tick(self):
  self.ns['RunChoice']('maid',7);self.outcome();self.assertEqual(1,len(self.calls));self.now=12;self.ns['Tick']();self.assertEqual(['patron','self'],[c[0] for c in self.calls]);self.ns['Tick']();self.assertEqual(2,len(self.calls))
 def test_started_then_failed_never_starts_second_scene(self):
  self.ns['RunChoice']('maid',7);self.outcome('started',True);self.outcome();self.now=20;self.ns['Tick']();self.assertEqual(['patron'],[c[0] for c in self.calls]);self.assertEqual(0,self.ns['Phase']('maid'))
 def test_terminal_observation_alone_prevents_fallback(self):
  self.outcome(observed=True);self.assertEqual(0,self.ns['Phase']('maid'));self.assertEqual([],self.calls)
 def test_stale_episode_epoch_and_wrong_token_ignored(self):
  self.store.SetIntValue('maid','MME.AutoRelief.Token',24)
  for kw in [dict(episode=6),dict(epoch=11),dict(token=25)]:self.outcome(**kw);self.assertEqual(1,self.ns['Phase']('maid'))
 def test_early_callback_before_request_returns_is_retained(self):
  def request(*a):self.outcome('started',True);return 24
  self.ns['MMEPatronEncounterAPI'].RequestAutoPatronFeed=request;self.ns['RunChoice']('maid',7);self.assertEqual(3,self.ns['Phase']('maid'))
 def test_menu_defers_and_expires_without_dispatch(self):
  self.menu=True;self.ns['RunChoice']('maid',7);self.assertEqual(4,self.ns['Phase']('maid'));self.now=42;self.ns['Tick']();self.assertEqual(0,self.ns['Phase']('maid'));self.assertEqual([],self.calls)
 def test_no_longer_full_cancels_before_dispatch(self):
  self.block='not full';self.ns['RunChoice']('maid',7);self.assertEqual([],self.calls);self.assertEqual(0,self.ns['Phase']('maid'))
 def test_watchdog_cancels_exact_token_without_unsafe_fallback(self):
  self.ns['RunChoice']('maid',7);self.now=1000;self.ns['Tick']();self.assertIn(('cancel',24),self.calls);self.assertFalse(any(c[0]=='self' for c in self.calls))
 def test_zero_choice_uses_compatible_original_route(self):
  self.store.SetIntValue('maid','MME.AutoRelief.Choice',0);self.ns['RunChoice']('maid',7);self.assertEqual(['self'],[c[0] for c in self.calls])
if __name__=='__main__':unittest.main()
