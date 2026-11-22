"""Execute the production coordinator's pairing and timing paths with backend doubles.
Engine visuals, framework concurrency and animation graphs still require game tests.
"""
from pathlib import Path
from types import SimpleNamespace as NS
import re,random,unittest
from test_tentacle_tiers import translate
R=Path(__file__).resolve().parents[1]
S=(R/'Source/Scripts/MMEGroupShoutController.psc').read_text()
W=(R/'Source/Scripts/MMEBreastfeedingSession.psc').read_text()
class Actor:
 def __init__(self,sex=1):self.sex=sex;self.available=True;self.sit=0;self.held=False;self.resume_sit=False;self.blocked='';self.owner=''
 def GetSitState(self):return self.sit
 def EvaluatePackage(self):
  if not self.held and self.resume_sit:self.sit=3
 def GetLeveledActorBase(self):return NS(GetSex=lambda:self.sex)
 def IsSneaking(self):return False
class Worker:
 def __init__(self,slot):
  self.Slot=slot;self.SourceActor=None;self.DrinkerActor=None;self.RequestID=0;self.Highlighted=False;self.LeadSource=False;self.LeadDrinker=False;self.state='unknown';self.reject=False;self.calls=[];self.PreparationHeld=False;self.PreparationReady=False;self.PreparationFailed=False;self.PreparationDeadline=0.;self.LeadUntil=0.
 def ObserveFeederTorso(self):pass
 def RestoreFeederTorso(self):pass
 def ShowSelectedPair(self):pass
 def ConfigureSessionSlot(self,slot):pass
 def HasOwnedSession(self):return self.state in ('accepted','started')
 def RequestBreastfeeding(self,source,drinker,caller):
  self.calls.append((source,drinker));self.state='started' if not self.reject else 'unknown';self.Highlighted=not self.reject
  return self.Slot*1000000+1 if not self.reject else 0
 def GetBreastfeedingRequestState(self,id):return self.state
 def GetBreastfeedingRequestFailure(self,id):return "cancelled"
 def HandleWatchdogUpdate(self):pass
 def CancelBreastfeedingRequest(self,id):self.state='aborted'
 def RecoverGroupAfterLoad(self):self.state='aborted'
class Tests(unittest.TestCase):
 def setup(self,lead=True,n=20):
  self.now=10.;self.epoch=4;self.enabled=True;self.narrations=[];self.starts=[];self.resets=[];self.alarms=[]
  self.player=Actor();self.candidates=[self.player]+[Actor(i%2) for i in range(n)];self.workers=[Worker(i+1) for i in range(5)]
  def start(actor,*args):
   self.starts.append((actor,*args));actor.owner=args[0];return True
  def reset(actor,*args):
   self.resets.append((actor,*args));actor.owner=''
  self.ns=dict(Sequence=0,CastID=0,Epoch=-1,Phase=0,Count=0,NextLaunch=0,ReadyAt=0.,LaunchAt=0.,Building=False,Updating=False,LeadIn=True,SummaryWritten=False,Started=0,Failed=0,
   Game=NS(GetPlayer=lambda:self.player,GetFormFromFile=lambda *a:NS(AvailableBFBackend=lambda:'OStim')),
   Utility=NS(CreateIntArray=lambda n:[0]*n,GetCurrentRealTime=lambda:self.now,RandomInt=lambda a,b:random.Random(b).randint(a,b)),
   MMEExtensionsNative=NS(GetMovementSlapSession=lambda:self.epoch,GetShoutActors=lambda radius,angle:list(self.candidates)),
   MMEThoughts=NS(ResolveActorName=lambda a:str(id(a))),
   MMEShoutBreastfeedingBridge=NS(NarrateConfirmedPairs=lambda cast,pairs:self.narrations.append((cast,pairs)),Safe=lambda a:a is not None and a.available,IsEnabled=lambda:self.enabled,IsSourceEligible=lambda actor,*a:actor.sex==1,Alarm=lambda *a:self.alarms.append(a)),
   Debug=NS(SendAnimationEvent=lambda *a:None),
   JsonUtil=NS(GetIntValue=lambda *a:1 if lead else 0),
   MMEArousalAnimations=NS(GetAnimationEvent=lambda *a:'high'),MMEAnimationSafety=NS(Owns=lambda *a:False),
   MMEReactionAnimation=NS(StartCustomEvent=start,Reset=reset),
   ActorUtil=NS(AddPackageOverride=lambda actor,*a:setattr(actor,'held',True),RemovePackageOverride=lambda actor,*a:setattr(actor,'held',False)),
   MMEActorPreparation=NS(Begin=lambda actor,*a:setattr(actor,'held',True) or 1,GetReadiness=lambda actor,*a: -2 if not actor.available or actor.blocked else (0 if actor.sit else 1),Handoff=lambda *a:None,Release=lambda actor,*a:setattr(actor,'held',False) or actor.EvaluatePackage(),Recover=lambda:None),
   PreparationPackage=lambda:'hold',PreparationBlockReason=lambda actor,owner='':'' if actor.available and not actor.blocked else actor.blocked or 'unavailable',
   Worker=lambda i:self.workers[i],Schedule=lambda:None,LeadOwner=lambda w:str(w.Slot),
   RegisterForSingleUpdate=lambda *a:None,UnregisterForUpdate=lambda:None,StorageUtil=NS(UnsetIntValue=lambda *a:None))
  self.ns['Eligible']=lambda actor:actor is not None and actor.available and all(actor not in (w.SourceActor,w.DrinkerActor) for w in self.workers)
  self.ns['SelectionBlockReason']=lambda actor:'' if self.ns['Eligible'](actor) else 'unavailable'
  self.ns['LaunchBlockReason']=lambda actor:'' if actor is not None and actor.available and actor.sit==0 and not actor.blocked and not actor.owner else 'blocked'
  source=re.sub(r'(?m)^([ \t]*)MMELog\.[^\n]+',lambda m:m[1]+'Noop()',S)
  self.ns['Noop']=lambda:None
  source=re.sub(r'\b(?:MMEBreastfeedingSession|MMEGroupShoutController|MMEDebug|Package) (\w+)',lambda m:'Actor '+m[1],source)
  source=re.sub(r' as (?:MMEDebug|MMEBreastfeedingSession|MMEGroupShoutController)','',source)
  source=source.replace('Event OnUpdate()','Function OnUpdate()').replace('EndEvent','EndFunction')
  globals_=', '.join(k for k in self.ns if k[:1].isupper() and k not in ('Game','Utility','MMEExtensionsNative','MMEShoutBreastfeedingBridge','JsonUtil','MMEArousalAnimations','MMEReactionAnimation'))
  for name,args in [('HoldPreparation','item'),('ReleasePreparation','item'),('PreparePair','item, now'),('CurrentBatch','expectedCast, expectedEpoch'),('Cast','tier, target=None'),('Reserve','source, drinker'),('EndLead','item'),('ClearWorker','item'),('Recover',''),('OnUpdate','')]:
   lines=translate(name,args,source).splitlines();lines.insert(1,'    global '+globals_);exec('\n'.join(lines),self.ns)
 def tick(self,seconds):self.now+=seconds;self.ns['OnUpdate']()
 def test_limits_unique_actors_and_no_player_in_area(self):
  for tier,limit in [(2,2),(3,4)]:
   self.setup();self.ns['Cast'](tier)
   self.assertEqual(limit,self.ns['Count']);actors=[a for w in self.workers[:limit] for a in (w.SourceActor,w.DrinkerActor)]
   self.assertEqual(2*limit,len(set(actors)));self.assertLessEqual(actors.count(self.player),1);self.assertEqual(0,len(self.starts))
 def test_player_can_join_area_pair_once(self):
  self.setup(n=0);self.candidates=[self.player,Actor(1)]
  self.ns['Cast'](3)
  self.assertEqual(1,self.ns['Count'])
  self.assertIn(self.player,(self.workers[0].SourceActor,self.workers[0].DrinkerActor))
 def test_self_target_never_reserves_the_same_actor_twice(self):
  self.setup();self.ns['Cast'](1,self.player);self.assertEqual(0,self.ns['Count']);self.assertEqual(0,self.ns['Phase'])
 def test_scarce_sources_are_not_consumed_as_drinkers(self):
  for seed in range(25):
   self.setup(n=0);rng=random.Random(seed);self.ns['Utility'].RandomInt=rng.randint
   self.candidates=[self.player]+[Actor(1) for i in range(5)]+[Actor(0) for i in range(5)]
   self.ns['Cast'](3);self.assertEqual(4,self.ns['Count'])
 def test_low_targets_only_player_and_selected_actor(self):
  self.setup();npc=Actor();self.ns['Cast'](1,npc)
  self.assertEqual(1,self.ns['Count']);self.assertEqual((npc,self.player),(self.workers[0].SourceActor,self.workers[0].DrinkerActor))
 def test_lead_is_shared_deadline_not_three_seconds_per_actor(self):
  self.setup();self.ns['Cast'](3);self.tick(1.1)
  self.assertEqual(0,len(self.starts));self.assertEqual(1,sum(bool(w.calls) for w in self.workers))
  for i in range(4):self.tick(1.1)
  self.assertEqual(4,self.ns['Started'])

 def test_lead_off_skips_only_animation(self):
  self.setup(False);self.ns['Cast'](3);self.assertEqual([],self.starts);self.tick(1.1)
  self.assertEqual(1,len(self.workers[0].calls));self.assertEqual([],self.resets)
 def test_recast_does_not_overwrite_reservations(self):
  self.setup();self.ns['Cast'](2);first=self.workers[0].SourceActor;self.ns['Cast'](3)
  self.assertEqual(1,self.ns['CastID']);self.assertEqual(2,self.ns['Count']);self.assertIs(first,self.workers[0].SourceActor)
 def test_failure_does_not_cancel_other_pairs(self):
  self.setup(False);self.workers[0].reject=True;self.ns['Cast'](2)
  for i in range(3):self.tick(1.1)
  self.assertEqual(1,self.ns['Started']);self.assertTrue(self.workers[1].HasOwnedSession());self.assertFalse(self.workers[2].HasOwnedSession())
 def test_narrator_once_with_exact_confirmed_partners(self):
  for rejected in [(),(0,),(0,1)]:
   self.setup();self.ns['Cast'](2)
   for i in rejected:self.workers[i].reject=True
   for i in range(7):self.tick(1.1)
   pairs=''.join(f' {id(w.DrinkerActor)} drinks milk from {id(w.SourceActor)}.' for w in self.workers[:2] if w.Highlighted)
   self.assertEqual(self.narrations,[(1,pairs)] if pairs else [])
 def test_unload_during_lead_revalidates(self):
  self.setup();self.ns['Cast'](2);self.workers[0].SourceActor.available=False
  for i in range(3):self.tick(3.1 if i==0 else .36)
  self.assertEqual([],self.workers[0].calls);self.assertEqual(1,self.ns['Started'])
 def test_disable_cancels_owned_work_and_releases_all(self):
  self.setup(False);self.ns['Cast'](2);self.tick(1.1);self.enabled=False
  for i in range(4):self.tick(.4)
  self.assertEqual(0,self.ns['Phase']);self.assertTrue(all(w.SourceActor is None for w in self.workers))
 def test_disable_releases_lead_without_waiting_three_seconds(self):
  self.setup();self.ns['Cast'](2);self.enabled=False
  for i in range(4):self.tick(.4)
  self.assertEqual([],self.resets);self.assertFalse(any(w.calls for w in self.workers))
  self.assertTrue(all(w.SourceActor is None for w in self.workers))

 def test_load_does_not_launch_or_reuse_old_identities(self):
  self.setup();self.ns['Cast'](3);self.epoch+=1;self.tick(4)
  self.assertEqual(0,self.ns['Phase']);self.assertTrue(all(not w.calls and w.SourceActor is None for w in self.workers))
 def test_seated_actor_gets_bounded_exit_chance_before_lead(self):
  self.setup();npc=Actor();npc.sit=3;self.ns['Cast'](1,npc)
  self.assertTrue(npc.held);self.assertFalse(self.starts);self.tick(1)
  npc.sit=4;self.tick(1);self.assertFalse(self.workers[0].calls)
  npc.sit=0;self.tick(.25);self.assertEqual(0,len(self.workers[0].calls));self.tick(1.1);self.assertEqual(1,len(self.workers[0].calls));self.assertFalse(self.starts)

 def test_stuck_chair_times_out_and_releases_only_our_hold(self):
  self.setup();npc=Actor();npc.sit=3;self.ns['Cast'](1,npc);self.tick(8.1)
  self.assertFalse(npc.held);self.assertEqual(0,self.ns['Phase']);self.assertFalse(self.workers[0].calls)
 def test_later_pairs_do_not_resume_ai_before_their_handoff(self):
  self.setup();self.ns['Cast'](3)
  actors=[a for w in self.workers for a in (w.SourceActor,w.DrinkerActor) if a is not None]
  for actor in actors:actor.resume_sit=True
  self.tick(3.1)
  self.assertEqual(0,len(self.resets));self.assertTrue(all(a.held and a.sit==0 for a in actors))
  for i in range(4):self.tick(1.1)
  self.assertTrue(all(len(w.calls)==1 for w in self.workers[:4]));self.assertTrue(all(a.held for a in actors))
  for worker in self.workers:worker.state='completed'
  self.tick(1);self.assertTrue(all(not a.held for a in actors));self.assertEqual(0,self.ns['Phase'])
 def test_combat_or_external_scene_during_idle_exit_aborts(self):
  for reason in ['in combat','SexLab scene active','OStim scene active','arms restrained']:
   self.setup();npc=Actor();npc.sit=3;self.ns['Cast'](1,npc);npc.blocked=reason;self.tick(.5)
   self.assertFalse(npc.held);self.assertFalse(self.workers[0].calls)
 def test_load_releases_all_preparation_packages(self):
  self.setup();self.ns['Cast'](3);actors=[w.SourceActor for w in self.workers if w.SourceActor is not None]
  self.epoch+=1;self.tick(1);self.assertTrue(all(not actor.held for actor in actors))
 def test_visibility_is_not_rechecked_after_selection(self):
  for name in ['PreparationBlockReason','LaunchBlockReason']:
   body=S.split('Function '+name+'(',1)[1].split('EndFunction',1)[0]
   self.assertNotIn('HasLOS',body);self.assertIn('GetDistance',body)
  self.assertIn('HasLOS',S.split('Function SelectionBlockReason(',1)[1].split('EndFunction',1)[0])
 def test_only_feeder_uses_framework_stripping(self):
  for prefix in ('Source/Scripts','fomod/choices/ostim-only/Source/Scripts'):
   worker=(R/prefix/'MMEBreastfeedingSession.psc').read_text()
   hook=worker.split('Function OnRequestStarted()',1)[1].split('EndFunction',1)[0]
   self.assertIn('StripFemale(SourceActor)',hook)
   self.assertNotIn('StripFemale(DrinkerActor)',hook)
   self.assertIn('MMEShoutBreastfeedingBridge.CanStrip(target)',worker)
   self.assertIn('OUndress.CanUndress(torso)',worker)
   self.assertIn('target.UnequipItem(torso, False, True)',worker)
   self.assertNotIn('OActor.Undress(target)',worker)
  for prefix,skip in [('Source/Scripts','model.SetNoStripping(drinker)'),('fomod/choices/sexlab-pplus/Source/Scripts','model.SetCustomStrip(drinker, 0, False, False)')]:
   backend=(R/prefix/'MMESexLabBreastfeedingBackend.psc').read_text()
   group=backend.split('If hookName == "MMEExtensionsGroupBreastfeeding"',1)[1]
   self.assertIn('\n        '+skip+'\n',group)
   self.assertIn('"enableShoutFemaleStripping"',group)
 def test_shader_on_reservation_before_preparation(self):
  self.assertLess(S.index('item.ShowSelectedPair()'),S.index('HoldPreparation(item)',S.index('item.ShowSelectedPair()')));self.assertNotIn('shader.Play',W.split('Function OnRequestStarted()')[1]);self.assertIn('shader.Play(SourceActor, 5.0)',W);self.assertIn('shader.Play(DrinkerActor, 5.0)',W)
  self.assertNotIn('shader.Play',S);self.assertNotIn('UnequipAll',S+W)
class PreparationSafety(unittest.TestCase):
 def test_sitting_exception_never_bypasses_frameworks_or_restraints(self):
  source=(R/'Source/Scripts/MMEAnimationSafety.psc').read_text()
  for block in ['', 'combat', 'mount', 'MME', 'SexLab', 'OStim', 'DD', 'owner']:
   actor=NS(IsDead=lambda:False,IsDisabled=lambda:False,IsUnconscious=lambda:False,Is3DLoaded=lambda:True,IsInCombat=lambda:block=='combat',IsOnMount=lambda:block=='mount',GetSitState=lambda:3)
   milk=NS(SexLab=NS(IsActorActive=lambda a:block=='SexLab'))
   ns=dict(IsBasicActivityOwner=lambda owner:False,GetOwner=lambda a:'other' if block=='owner' else '',IsMMEMilking=lambda *a:block=='MME',MMEOStimIntegration=NS(IsActorInScene=lambda a:block=='OStim'),MMEAlertsController=NS(IsDhlpSuspended=lambda:False,IsFreeArmAnimationBlocked=lambda a:block=='DD'),Game=NS(GetPlayer=lambda:None))
   exec(translate('GetPreparationSafetyReason','target, milkController, requireFreeArms, allowSitting, allowBasicOwner, expectedOwner',source),ns)
   self.assertEqual(ns['GetPreparationSafetyReason'](actor,milk,True,True,False,'')=='',block=='')
   self.assertNotEqual(ns['GetPreparationSafetyReason'](actor,milk,True,False,False,''),'')
  self.assertIn('GetStartBlockReason(Actor target, MilkQUEST milkController, Bool requireFreeArms = True) Global',source)

class StripSafety(unittest.TestCase):
 def run_check(self,protected=False,framework=True,ostim=True,locked=False,present=True):
  class Checked(list):
   def Find(self,item):
    try:return self.index(item)
    except ValueError:return -1
  calls=[];item=NS(HasKeyword=lambda key:calls.append(key) or not ostim)
  actor=NS(GetWornForm=lambda mask:item if mask in (32,33) else None)
  ns=dict(MMETimedArmorLock=NS(IsLocked=lambda a:locked),Quest=NS(GetQuest=lambda *a:'milk'),
   Armor=NS(GetMaskForSlot=lambda slot:slot),MakeArray=lambda n:Checked([None]*n),
   MMEArmorScript=NS(GetMMEArmorProtectionReason=lambda *a:'protected' if protected else '',IsStripSafeByFramework=lambda *a:framework),
   Game=NS(GetModByName=lambda *a:1 if present else 255,GetFormFromFile=lambda *a:'NoStrip'))
  body=(R/'Source/Scripts/MMEShoutBreastfeedingBridge.psc').read_text()
  body=re.sub(r'(?m)^\s*MMELog\.[^\n]+','',body)
  body=body.replace('Armor[] checked = new Armor[32]','Actor checked = MakeArray(32)').replace('Armor item =','Actor item =').replace(' as Armor','').replace('Keyword noStrip =','Actor noStrip =').replace(' as Keyword','')
  exec(translate('CanStrip','subject',body),ns)
  result=ns['CanStrip'](actor)
  return result,calls
 def test_own_protection_and_lock_skip_stripping(self):
  self.assertFalse(self.run_check(protected=True)[0]);self.assertFalse(self.run_check(locked=True)[0])
 def test_each_framework_exclusion_is_authoritative(self):
  self.assertFalse(self.run_check(framework=False)[0]);self.assertFalse(self.run_check(ostim=False)[0])
 def test_absent_ostim_is_not_called(self):
  result,calls=self.run_check(present=False);self.assertTrue(result);self.assertEqual([],calls)
 def test_multislot_item_checked_once(self):
  result,calls=self.run_check();self.assertTrue(result);self.assertEqual(1,len(calls))

if __name__=='__main__':unittest.main()
