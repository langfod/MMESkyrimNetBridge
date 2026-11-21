"""Run the production preparation facade against engine/ownership boundaries.
Real furniture/idle interruption is verified in Skyrim, not simulated as success.
"""
from pathlib import Path
from types import SimpleNamespace as NS
import re,unittest
from test_tentacle_tiers import translate
SOURCE=(Path(__file__).resolve().parents[1]/'Source/Scripts/MMEActorPreparation.psc').read_text()
class Store:
 def __init__(self):self.v={};self.actors=[]
 def GetStringValue(self,a,k,d=''):return self.v.get((a,k),d)
 GetIntValue=GetStringValue
 def SetStringValue(self,a,k,v):self.v[a,k]=v
 SetIntValue=SetStringValue
 def UnsetIntValue(self,a,k):self.v.pop((a,k),None)
 UnsetStringValue=UnsetIntValue
 def FormListAdd(self,a,k,v,*args):
  if v not in self.actors:self.actors.append(v)
 def FormListRemove(self,a,k,v,*args):
  if v in self.actors:self.actors.remove(v)
 def FormListCount(self,*args):return len(self.actors)
 def FormListGet(self,a,k,i):return self.actors[i]
class Actor:
 def __init__(self):self.sit=0;self.block='';self.package=False;self.evaluated=0;self.sleep=0;self.scene=None;self.dialogue=False
 def GetSleepState(self):return self.sleep
 def GetCurrentScene(self):return self.scene
 def IsInDialogueWithPlayer(self):return self.dialogue
 def GetSitState(self):return self.sit
 def EvaluatePackage(self):self.evaluated+=1
class Preparation(unittest.TestCase):
 def setUp(self):
  self.actor=Actor();self.store=Store();self.owners={};self.pending={};self.calls=[];self.cancelled=[];self.alarms=[]
  def acquire(a,o):
   if a in self.owners:return False
   self.owners[a]=o;return True
  def release(a,o):
   if self.owners.get(a)==o:self.owners.pop(a)
  def block(a,aggressive,expected=''):
   owner=self.owners.get(a,'')
   if a.block:return a.block
   if owner and owner!=expected and not (aggressive and owner.startswith('DrinkAnimation.')):return 'owned'
   if a.sit and not aggressive:return 'sitting'
   return ''
  def begin(a,aggressive):
   n=len(self.calls)+1;self.calls.append((a,aggressive));self.pending[n]=0;return n
  def cancel(a,o,*args):self.cancelled.append(o);release(a,o)
  self.ns=dict(Alarm=lambda *a:self.alarms.append(a),StorageUtil=self.store,Quest=NS(GetQuest=lambda *a:None),Game=NS(GetPlayer=lambda:None,GetFormFromFile=lambda *a:'hold'),
   MMELog=NS(MasterDiagnostic=lambda *a:None),MMEShoutBreastfeedingBridge=NS(Alarm=lambda *a:self.alarms.append(a)),
   MMEAnimationSafety=NS(GetPreparationBlockReason=lambda a,m,g:block(a,g),GetOwnedPreparationBlockReason=lambda a,m,o:block(a,True,o),GetOwner=lambda a:self.owners.get(a,''),IsBasicActivityOwner=lambda o:o.startswith('DrinkAnimation.'),TryAcquire=acquire,Release=release),
   ActorUtil=NS(AddPackageOverride=lambda a,*x:setattr(a,'package',True),RemovePackageOverride=lambda a,*x:setattr(a,'package',False)),
   MMEExtensionsNative=NS(BeginActorPreparation=begin,GetActorPreparationState=lambda n:self.pending.get(n,-1),ForgetActorPreparation=lambda n:self.pending.pop(n,None)),
   MMEMinorAnimations=NS(Cancel=cancel))
  source=re.sub(r'(?m)^([ \t]*)MMELog\.[^\n]+',lambda m:m[1]+'Noop()',SOURCE)
  self.ns['ClearPatronTravel']=lambda target: None
  source=re.sub(r'\bPackage (\w+)',r'Actor \1',source).replace(' as Package','')
  self.ns['Noop']=lambda:None
  self.ns['Alarm']=lambda *a:self.alarms.append(a)
  for name,args in [('OwnerKey',''),('RequestKey',''),('ActorsKey',''),('HoldPackage',''),('BlockReason',"target, aggressive=False, owner=''"),('Begin','target, owner, aggressive=False, standingOnly=False'),('GetReadiness','target, owner, request'),('Handoff','target, owner'),('Release',"target, owner, reason='finished'"),('Recover',''),('ReleaseFrameworkHold','target, owner'),('SocialBlockReason',"target, owner=''"),('BeginSocial','target, owner, preferStanding=False')]:exec(translate(name,args,source),self.ns)
 def test_aggressive_request_is_not_reported_ready_until_native_and_chair_clear(self):
  a=self.actor;a.sit=3;n=self.ns['Begin'](a,'test',True)
  self.assertEqual(self.calls,[(a,True)]);self.assertTrue(a.package)
  self.assertEqual(0,self.ns['GetReadiness'](a,'test',n))
  self.pending[n]=1;self.assertEqual(0,self.ns['GetReadiness'](a,'test',n))
  a.sit=0;self.assertEqual(1,self.ns['GetReadiness'](a,'test',n))
 def test_gentle_default_does_not_interrupt_seated_actor(self):
  self.actor.sit=3;self.assertEqual(0,self.ns['Begin'](self.actor,'test'));self.assertFalse(self.calls)
 def test_basic_drink_owner_cancelled_before_new_owner_acquired(self):
  self.owners[self.actor]='DrinkAnimation.Source';n=self.ns['Begin'](self.actor,'test',True)
  self.assertGreater(n,0);self.assertEqual(['DrinkAnimation.Source'],self.cancelled);self.assertEqual('test',self.owners[self.actor])
 def test_unknown_owner_and_framework_blocks_are_preserved(self):
  self.owners[self.actor]='other feature';self.assertEqual(0,self.ns['Begin'](self.actor,'test',True));self.assertFalse(self.cancelled)
  self.owners.clear()
  for block in ['combat','MME milking','SexLab active','OStim active','DD restrained']:
   self.actor.block=block;self.assertEqual(0,self.ns['Begin'](self.actor,'test',True))
  self.assertFalse(self.calls)
 def test_handoff_releases_cooperative_lock_but_keeps_ai_hold(self):
  self.ns['Begin'](self.actor,'test',True);self.ns['Handoff'](self.actor,'test')
  self.assertNotIn(self.actor,self.owners);self.assertTrue(self.actor.package)
 def test_cleanup_never_releases_someone_elses_hold(self):
  n=self.ns['Begin'](self.actor,'test',True);self.ns['Release'](self.actor,'wrong')
  self.assertTrue(self.actor.package);self.assertIn(n,self.pending)
  self.ns['Release'](self.actor,'test');self.assertFalse(self.actor.package);self.assertNotIn(n,self.pending)
 def test_stale_request_identity_is_rejected(self):
  n=self.ns['Begin'](self.actor,'test',True);self.pending[n]=1
  self.assertEqual(-1,self.ns['GetReadiness'](self.actor,'test',n+1))
 def test_native_request_failure_releases_our_state_and_alarms(self):
  self.ns['MMEExtensionsNative'].BeginActorPreparation=lambda *a:0
  self.assertEqual(0,self.ns['Begin'](self.actor,'test',True))
  self.assertFalse(self.actor.package);self.assertNotIn(self.actor,self.owners);self.assertTrue(self.alarms)
 def test_recovery_cleans_interrupted_preparations(self):
  a=Actor();self.ns['Begin'](self.actor,'first',True);self.ns['Begin'](a,'second',True);self.ns['Recover']()
  self.assertFalse(self.pending);self.assertFalse(self.store.actors);self.assertFalse(a.package or self.actor.package)
 def test_nearby_standing_reservation_needs_no_native_idle_exit(self):
  a=self.actor;n=self.ns['BeginSocial'](a,'social',True)
  self.assertGreater(n,0);self.assertEqual([],self.calls)
  self.assertEqual(1,self.ns['GetReadiness'](a,'social',n))
  a.sit=2;self.assertEqual(0,self.ns['GetReadiness'](a,'social',n))
  self.ns['Release'](a,'social');self.assertFalse(a.package);self.assertNotIn(a,self.owners)
 def test_social_seated_actor_allowed_then_waits_for_standing(self):
  a=self.actor;a.sit=3
  self.assertEqual('',self.ns['SocialBlockReason'](a))
  n=self.ns['BeginSocial'](a,'social');self.assertGreater(n,0)
  self.pending[n]=1;self.assertEqual(0,self.ns['GetReadiness'](a,'social',n))
  a.sit=0;self.assertEqual(1,self.ns['GetReadiness'](a,'social',n))
 def test_social_preserves_sleep_dialogue_scene_and_unknown_owner_blocks(self):
  a=self.actor
  for attr,value in [('sleep',3),('scene',object()),('dialogue',True)]:
   old=getattr(a,attr);setattr(a,attr,value)
   self.assertEqual(0,self.ns['BeginSocial'](a,'social'));setattr(a,attr,old)
  self.owners[a]='foreign';self.assertEqual(0,self.ns['BeginSocial'](a,'social'))
  self.assertFalse(self.calls)
 def test_approach_handoff_removes_package_but_retains_reservation_and_cleanup(self):
  a=self.actor;n=self.ns['BeginSocial'](a,'social')
  self.assertTrue(self.ns['ReleaseFrameworkHold'](a,'social'))
  self.assertFalse(a.package);self.assertEqual('social',self.owners[a]);self.assertIn(n,self.pending)
  self.ns['Release'](a,'social');self.assertNotIn(a,self.owners);self.assertNotIn(n,self.pending)
if __name__=='__main__':unittest.main()
