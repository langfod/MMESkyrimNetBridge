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
   'StopVoice':lambda *_:None,'UpdateVoice':lambda *_:None}
  source='\n'.join(x for x in SOURCE.splitlines() if 'MMELog.' not in x)
  source=source.replace('MMEAlertsController controller =','Actor controller =').replace('Idle selected =','Actor selected =').replace(' as MMEAlertsController','').replace(' as Idle','')
  for name,args in [('IsActive','target'),('EndedNormally','target,request'),('Start','target,duration=10.,pose=-1,callerOwner=""'),('Cancel','target,request,reason="cancelled"'),('NextDeadline',''),('Tick',''),('Recover',''),('Alarm','target,reason')]:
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
 def test_multiple_actors_are_independent(self):
  # Independent borrowed ownership is normally per actor; exercise registry tokens.
  self.owner='trap';other=type(self.actor)();one=self.ns['Start'](self.actor,10,0,'trap');two=self.ns['Start'](other,10,1,'trap')
  self.assertNotEqual(one,two);self.ns['Cancel'](self.actor,one);self.assertTrue(self.ns['IsActive'](other))
if __name__=='__main__':unittest.main()
