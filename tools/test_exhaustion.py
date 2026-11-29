"""Execute production exhaustion lifecycle against mocked engine boundaries."""
from pathlib import Path
from types import SimpleNamespace as NS
import unittest,re
from test_tentacle_tiers import translate,Memory
SOURCE=(Path(__file__).resolve().parents[1]/'Source/Scripts/MMEExhaustion.psc').read_text()
class Exhaustion(unittest.TestCase):
 def setUp(self):
  self.store=Memory();self.now=100.;self.epoch=1;self.enabled=True;self.owner='';self.play=True;self.pose=object();self.calls=[];self.reason=''
  self.actor='actor'
  class Actor:
   def PlayIdle(a,p):self.calls.append(('play',p));return self.play
  self.actor=Actor()
  self.store.SetStringValue=self.store.SetFloatValue;self.store.GetStringValue=self.store.GetFloatValue
  self.store.UnsetIntValue=self.store.UnsetFloatValue;self.store.UnsetStringValue=self.store.UnsetFloatValue
  def acquire(a,o):
   if self.owner:return False
   self.owner=o;return True
  def reset(a,o,*_):self.calls.append(('reset',o));self.owner=''
  self.ns={'Root':lambda:'X.', 'StorageUtil':self.store,
   'MMEAlertsController':NS(IsExtensionsEnabled=lambda:self.enabled),
   'Game':NS(GetFormFromFile=lambda i,p:NS(ScheduleNextUpdate=lambda:self.calls.append('schedule')) if i==0x800 else self.pose,GetModByName=lambda _:1),
   'Quest':NS(GetQuest=lambda _:None),'Utility':NS(GetCurrentRealTime=lambda:self.now,RandomInt=lambda *_:1),
   'MMEExtensionsNative':NS(GetMovementSlapSession=lambda:self.epoch),
   'MMEAnimationSafety':NS(GetStartBlockReason=lambda *_:self.reason,GetResetBlockReason=lambda a,q,o:self.reason if self.owner==o else 'ownership changed',TryAcquire=acquire,Owns=lambda a,o:self.owner==o),
   'MMEReactionAnimation':NS(LockMovement=lambda *a:self.calls.append('lock'),Reset=reset),
   'MMELog':NS(MasterDiagnostic=lambda _:None,Alarm=lambda _:self.calls.append('alarm')),
   'CheckPoseExits':lambda:None,'ResumePoseExits':lambda:None,'StopVoice':lambda *_:None,'UpdateVoice':lambda *_:None}
  source='\n'.join(x for x in SOURCE.splitlines() if 'MMELog.' not in x)
  source=source.replace('MMEAlertsController controller =','Actor controller =').replace('Idle selected =','Actor selected =').replace(' as MMEAlertsController','').replace(' as Idle','')
  for name,args in [('TorsoState','dx,dy,dz'),('IsActive','target'),('EndedNormally','target,request'),('Start','target,duration=10.,pose=-1,callerOwner=""'),('Cancel','target,request,reason="cancelled"'),('SettleDue','target,request,owner'),('NextDeadline',''),('Tick',''),('Recover',''),('Alarm','target,reason')]:
   code=translate(name,args,source.replace('(callerOwner == "") as Int','int(callerOwner == "")'))
   code=code.replace('(callerOwner == "") as Int','int(callerOwner == "")')
   # Papyrus casts/concatenates mixed types implicitly; normalize only logging.
   code=code.replace('"Exhaustion." + request','"Exhaustion." + str(request)').replace('"missing IDLE | pose=" + pose','"missing IDLE | pose=" + str(pose)')
   code=code.replace('"PlayIdle rejected | IDLE=" + selected + " | pose=" + pose + " | request=" + request','"PlayIdle rejected"')
   exec(code,self.ns)
 def test_standalone_ten_seconds_and_cleanup(self):
  token=self.ns['Start'](self.actor);self.assertGreater(token,0);self.assertIn('lock',self.calls)
  self.now=109;self.ns['Tick']();self.assertTrue(self.ns['IsActive'](self.actor))
  self.now=110;self.ns['Tick']();self.assertFalse(self.ns['IsActive'](self.actor));self.assertEqual(self.owner,'')
 def test_borrowed_never_unlocks_or_resets_caller(self):
  self.owner='trap';token=self.ns['Start'](self.actor,10,0,'trap');self.assertGreater(token,0)
  self.ns['Cancel'](self.actor,token);self.assertEqual(self.owner,'trap');self.assertNotIn('lock',self.calls)
  self.assertFalse(any(isinstance(c,tuple) and c[0]=='reset' for c in self.calls))
 def test_trap_dialogue_only_after_its_own_completed_pose(self):
  self.owner='trap'
  token=self.ns['Start'](self.actor,10,0,'trap')
  self.now=109;self.ns['Tick']();self.assertFalse(self.ns['EndedNormally'](self.actor,token))
  self.now=110;self.ns['Tick']();self.assertTrue(self.ns['EndedNormally'](self.actor,token))
  next_token=self.ns['Start'](self.actor,10,0,'trap')
  self.now=120;self.reason='combat';self.ns['Tick']()
  self.assertFalse(self.ns['EndedNormally'](self.actor,next_token))
 def test_watchdog_settles_only_due_and_safe_borrowed_pose(self):
  self.owner='trap';token=self.ns['Start'](self.actor,10,0,'trap')
  self.ns['SettleDue'](self.actor,token,'trap');self.assertTrue(self.ns['IsActive'](self.actor))
  self.now=118
  self.ns['SettleDue'](self.actor,token+1,'trap')
  self.reason='combat';self.ns['SettleDue'](self.actor,token,'trap')
  self.assertTrue(self.ns['IsActive'](self.actor))
  self.reason='';self.ns['SettleDue'](self.actor,token,'trap')
  self.assertTrue(self.ns['EndedNormally'](self.actor,token))
 def test_duplicate_and_stale_cancel(self):
  token=self.ns['Start'](self.actor);self.assertEqual(self.ns['Start'](self.actor),0)
  self.assertFalse(self.ns['Cancel'](self.actor,token+1));self.assertTrue(self.ns['IsActive'](self.actor))
  self.ns['Cancel'](self.actor,token);new=self.ns['Start'](self.actor)
  self.assertNotEqual(token,new);self.assertFalse(self.ns['Cancel'](self.actor,token))
 def test_recovery_and_session_change(self):
  for action in ('Recover','Tick'):
   self.ns['Start'](self.actor);self.epoch+=1;self.ns[action]();self.assertFalse(self.ns['IsActive'](self.actor));self.assertEqual(self.owner,'')
 def test_new_owner_preserved(self):
  token=self.ns['Start'](self.actor);self.owner='new owner';self.ns['Cancel'](self.actor,token);self.assertEqual(self.owner,'new owner')
 def test_rejected_playback_cleans_request_and_lock(self):
  self.play=False;self.assertEqual(self.ns['Start'](self.actor),0);self.assertFalse(self.ns['IsActive'](self.actor));self.assertEqual(self.owner,'')
 def test_missing_pose_and_invalid_duration(self):
  self.pose=None;self.assertEqual(self.ns['Start'](self.actor),0);self.assertEqual(self.owner,'')
  self.assertEqual(self.ns['Start'](self.actor,0),0)
 def test_posture_confirmation(self):
  state=self.ns["TorsoState"]
  self.assertEqual([state(0,0,0),state(45,8,10),state(4,6,51)],[-1,0,1])
 def setup_pose_exit(self):
  actor=self.actor
  for name in ('IsDead','IsSneaking','IsSwimming','IsBleedingOut','GetCurrentScene','GetSleepState'):
   setattr(actor,name,lambda:False)
  self.ns['MMEAnimationSafety'].GetOwner=lambda _:self.owner
  self.ns['Debug']=NS(SendAnimationEvent=lambda *_:self.calls.append('exit'))
  self.rise=5
  self.ns['NetImmerse']=NS(HasNode=lambda *_:True,
   GetNodeWorldPositionX=lambda _,node,fp:40 if 'Head' in node else 0,
   GetNodeWorldPositionY=lambda *_:0,
   GetNodeWorldPositionZ=lambda _,node,fp:self.rise if 'Head' in node else 0)
  for name in ('QueuePoseExit','ResumePoseExits','ClosePoseExit','CheckPoseExits','CheckPoseExit'):
   args={'QueuePoseExit':'target,request','ClosePoseExit':'target','CheckPoseExit':'target'}.get(name,'')
   source='\n'.join(line for line in SOURCE.splitlines() if 'MMELog.' not in line)
   source=source.replace('MMEAlertsController controller =','Actor controller =').replace(' as MMEAlertsController','')
   exec(translate(name,args,source),self.ns)
  self.ns['QueuePoseExit'](actor,11)
 def pose_tick(self):
  self.now+=3
  self.ns['CheckPoseExits']()
 def test_unconfirmed_reset_retries_until_two_upright_samples(self):
  self.setup_pose_exit();self.pose_tick();self.pose_tick()
  self.assertEqual(self.calls.count('exit'),2)
  self.rise=55
  self.pose_tick();self.assertEqual(self.store.FormListCount(None,'X.PoseLedger'),1)
  self.pose_tick();self.assertEqual(self.store.FormListCount(None,'X.PoseLedger'),0)
 def test_parked_actor_retries_after_load(self):
  self.setup_pose_exit();self.reason='actor unavailable';self.pose_tick()
  self.assertEqual(self.calls.count('exit'),0)
  self.assertEqual(self.store.FormListCount(None,'X.PoseChecks'),0)
  self.assertEqual(self.store.FormListCount(None,'X.PoseLedger'),1)
  self.reason='';self.ns['ResumePoseExits']();self.pose_tick()
  self.assertEqual(self.calls.count('exit'),1)
 def test_failed_exit_parks_without_continual_updates(self):
  self.setup_pose_exit()
  for _ in range(6):self.pose_tick()
  self.assertEqual(self.calls.count('exit'),3)
  self.assertEqual(self.store.FormListCount(None,'X.PoseChecks'),0)
  self.assertEqual(self.store.FormListCount(None,'X.PoseLedger'),1)
 def test_superseding_owner_ends_pose_verification(self):
  self.setup_pose_exit();self.owner='other scene';self.pose_tick()
  self.assertEqual(self.calls.count('exit'),0)
  self.assertEqual(self.store.FormListCount(None,'X.PoseLedger'),0)
 def test_multiple_actors_are_independent(self):
  # Independent borrowed ownership is normally per actor; exercise registry tokens.
  self.owner='trap';other=type(self.actor)();one=self.ns['Start'](self.actor,10,0,'trap');two=self.ns['Start'](other,10,1,'trap')
  self.assertNotEqual(one,two);self.ns['Cancel'](self.actor,one);self.assertTrue(self.ns['IsActive'](other))
if __name__=='__main__':unittest.main()
