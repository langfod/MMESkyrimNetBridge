"""Execute the production preparation watchdog branch, with engine boundaries stubbed."""
from pathlib import Path
from types import SimpleNamespace as NS
import unittest,re
from test_tentacle_tiers import translate
SOURCE=(Path(__file__).resolve().parents[1]/'Source/Scripts/MMEPatronEncounterController.psc').read_text()
class Actor:
 sit=0
 def GetSitState(self):return self.sit
 def IsHostileToActor(self, other): return False
class PatronPreparation(unittest.TestCase):
 def setUp(self):
  self.result=[];self.ready=[0,0];self.reason=['',''];self.now=0
  maid,patron=Actor(),Actor()
  def index(a):return 0 if a is maid else 1
  def finish(success,reason):self.result.append(('finish',success,reason));self.ns['Phase']='cancelled'
  def approach():self.result.append(('approach',));self.ns['Phase']='approaching';self.ns['Deadline']=35
  self.ns=dict(Phase='preparing',Maid=maid,Patron=patron,Owner='test',Epoch=1,Deadline=10,MaidPreparation=1,PatronPreparation=2,
   Busy=lambda:self.ns['Phase']!='cancelled',Enabled=lambda:True,Safe=lambda a:True,
   MMEExtensionsNative=NS(GetMovementSlapSession=lambda:1),
   MMEActorPreparation=NS(SocialBlockReason=lambda a,o:self.reason[index(a)],GetReadiness=lambda a,o,n:self.ready[index(a)]),
   Finish=finish,BeginApproach=approach,FeedingService=lambda:None,
   Utility=NS(GetCurrentRealTime=lambda:self.now),Alarm=lambda reason:self.result.append(('alarm',reason)),
   RegisterForSingleUpdate=lambda seconds:self.result.append(('tick',seconds)))
  source=SOURCE.replace('Event OnUpdate()','Function OnUpdate()').replace('EndEvent','EndFunction').replace('MMEDebug feed','Actor feed')
  code=translate('OnUpdate','',source)
  code=code.replace('def OnUpdate():','def OnUpdate():\n    global Phase, Deadline, FeedRequest')
  exec(code,self.ns)
 def test_waits_for_both_without_starting_or_holding_movement(self):
  self.ready=[1,0];self.ns['OnUpdate']();self.assertEqual([('tick',1.0)],self.result)
 def test_both_ready_handoff(self):
  self.ready=[1,1];self.ns['OnUpdate']();self.assertEqual([('approach',),('tick',1.0)],self.result)
 def test_failed_preparation_cleans_without_rescheduling(self):
  self.ready=[1,-2];self.ns['OnUpdate']();self.assertEqual([('finish',False,'preparation interrupted')],self.result)
 def test_new_foreign_scene_blocks(self):
  self.reason[1]='dialogue or scene active';self.ns['OnUpdate']();self.assertEqual('finish',self.result[0][0]);self.assertEqual(1,len(self.result))
 def test_normal_standing_timeout_is_not_an_alarm(self):
  self.now=11;self.ns['OnUpdate']();self.assertEqual([('finish',False,'phase timeout')],self.result)
 def test_disabled_encounter_cleans_before_preparation(self):
  self.ns['Enabled']=lambda:False;self.ns['OnUpdate']();self.assertEqual([('finish',False,'interrupted or disabled')],self.result)
 def test_return_to_furniture_cancels_before_any_offer_pose(self):
  self.ns['Maid'].sit=3
  exec(translate('BeginOffer','',SOURCE),self.ns)
  self.ns['BeginOffer']()
  self.assertEqual([('finish',False,'actor returned to furniture before offer')],self.result)
 def test_holds_are_not_applied_until_preparation_ready(self):
  request=SOURCE.split('Function RequestInternal(',1)[1].split('Function BeginApproach()',1)[0]
  self.assertNotIn('SetDontMove(',request);self.assertNotIn('ApproachScene.Start()',request)
  self.assertIn('ReleasePreparation()\n            Phase = "starting"',SOURCE)
  self.assertIn('ReleasePreparation()\n    If MaidAlias',SOURCE)
if __name__=='__main__':unittest.main()
