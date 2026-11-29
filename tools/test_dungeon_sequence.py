"""Execute production resource and sequence decisions against mocked engine APIs."""
from pathlib import Path
from types import SimpleNamespace as NS
import json,re,unittest
from test_tentacle_tiers import translate
ROOT=Path(__file__).resolve().parents[1]
MILK=(ROOT/'Source/Scripts/MMETrapMilking.psc').read_text(encoding='utf-8')
SEQ=(ROOT/'Source/Scripts/MMEDungeonSurprise.psc').read_text(encoding='utf-8')

class ResourceTests(unittest.TestCase):
 def setUp(self):
  self.milk=20.;self.enabled=True;self.registered=True;self.removed=[];self.cap=True;self.created=False;self.allow=True
  self.actor=NS(IsChild=lambda:False)
  def setmilk(a,value,maximum):self.milk=value
  def assign(a):self.created=True;self.registered=self.allow
  self.ns={'MMEDungeonTrapReactions':NS(EffectEnabled=lambda *_:True),'MMEAlertsController':NS(IsExtensionsEnabled=lambda:self.enabled),'MMEExtensionsAPI':NS(IsMilkMaid=lambda _:self.registered),
   'JsonUtil':NS(GetIntValue=lambda f,k,d:d),'MME_Storage':NS(getMilkCurrent=lambda _:self.milk,setMilkCurrent=setmilk),
   'MMEChestEventPool':NS(HasCapacity=lambda _:self.cap),'Quest':NS(GetQuest=lambda _:NS(AssignSlotMaid=assign)),
   'MMELog':NS(MasterDiagnostic=lambda _:None)}
  for name,args in [('Drain','target,fraction,kind=2'),('Prepare','target,kind=2')]:exec(translate(name,args,MILK).replace('+ target', '+ str(target)'),self.ns)
 def test_drain_all_over_ten_ticks(self):
  removed=sum(self.ns['Drain'](self.actor,1/(10-i)) for i in range(10))
  self.assertAlmostEqual(self.milk,0);self.assertAlmostEqual(removed,20)
 def test_completed_empty_feeding_counts_soreness(self):
  events=[]
  self.ns.update(MMENippleSoreness=NS(Complete=lambda actor,source:events.append((actor,source))),
                 MME_Storage=NS(setLactacidCurrent=lambda *args:None))
  code=translate('Complete','target,removed,kind=2',MILK)
  exec(code[:code.index('    MMELog.MasterDiagnostic')],self.ns)
  self.ns['Complete'](self.actor,0)
  self.assertEqual(events,[(self.actor,'DungeonTrap')])
 def test_release_notification_requires_successful_exhaustion_start(self):
  body=SEQ.split('Function BeginAftermath()',1)[1].split('EndFunction',1)[0]
  self.assertLess(body.index('If ExhaustionRequest <= 0'),body.index('PublishReleaseText()'))
  self.assertEqual(1,body.count('PublishReleaseText()'))
 def test_delay_does_not_make_negative_milk(self):
  self.assertEqual(self.ns['Drain'](self.actor,7),20);self.assertEqual(self.milk,0)
 def test_resource_change_between_ticks_is_respected(self):
  self.ns['Drain'](self.actor,.5);self.milk=3
  self.assertEqual(self.ns['Drain'](self.actor,1),3)
 def test_disabled_and_unregistered_do_not_mutate(self):
  self.enabled=False;self.assertEqual(self.ns['Drain'](self.actor,1),0);self.assertEqual(self.milk,20)
  self.enabled=True;self.registered=False;self.assertEqual(self.ns['Drain'](self.actor,1),0)
 def test_full_registry_does_not_create_maid(self):
  self.registered=False;self.cap=False;self.assertEqual(self.ns['Prepare'](self.actor),0);self.assertFalse(self.created)
 def test_registration_postcondition_is_authoritative(self):
  self.registered=False;self.allow=False;self.assertEqual(self.ns['Prepare'](self.actor),0)
  self.allow=True;self.assertEqual(self.ns['Prepare'](self.actor),2)

class SequenceTests(unittest.TestCase):
 def setUp(self):
  self.calls=[];self.now=5;self.live=True
  self.ns={'Is3DLoaded':lambda:True,'CreatureReloadUntil':0.,'StoryPending':False,'StoryOpened':False,'StoryStarted':0,'UI':NS(IsMenuOpen=lambda _:False),'ResumeStoryClock':lambda:self.calls.append(('resume',)), 'ExhaustionRequest':0,'MMEExhaustion':NS(IsActive=lambda a:False),'AlignmentMidpoint':True,'HoldStarted':0.,'TraceAlignment':lambda label:self.calls.append(('alignment',label)),'Phase':2,'MilkState':1,'LastTick':0.,'Deadline':10.,'Removed':0.,'Subject':NS(IsInCombat=lambda:False),'Presses':0,'EscapeKey':17,
   'Kind':1,'IsLive':lambda:self.live,'Utility':NS(GetCurrentRealTime=lambda:self.now),'MMETrapMilking':NS(Update=lambda a,f,kind:self.calls.append(('drain',f)) or f),
   'MMEAlertsController':NS(IsExtensionsEnabled=lambda:True),'Finish':lambda x:self.calls.append(('cleanup',x)),
   'Fail':lambda x:self.calls.append(('fail',x)),'ReleaseTrap':lambda x:self.calls.append(('release',x)),
   'RegisterForSingleUpdate':lambda x:self.calls.append(('update',x))}
  for name,args in [('OnUpdate','')]:
   source=SEQ.replace('Event '+name+'(','Function '+name+'(').replace('EndEvent','EndFunction')
   code=translate(name,args,source).replace('+ Phase', '+ str(Phase)').splitlines();code.insert(1,'    global Phase,MilkState,LastTick,Deadline,Removed,Subject,Presses,EscapeKey,AlignmentMidpoint,StoryOpened')
   exec('\n'.join(code),self.ns)
 def test_unloaded_creature_grace_does_not_drain(self):
  self.ns['Is3DLoaded']=lambda:False;self.ns['CreatureReloadUntil']=10.
  self.ns['OnUpdate']();self.assertEqual(self.calls,[('update',1.)])
 def test_unloaded_creature_after_grace_cleans_up(self):
  self.ns['Is3DLoaded']=lambda:False
  self.ns['OnUpdate']();self.assertEqual(self.calls,[('cleanup',False)])
 def test_reading_story_blocks_drain_release_and_escape(self):
  self.ns['StoryPending']=True;self.ns['UI'].IsMenuOpen=lambda _:True;self.now=100
  self.ns['OnUpdate']()
  self.assertEqual(self.calls,[('update',1)]);self.assertTrue(self.ns['StoryOpened'])
 def test_missing_popup_resumes_instead_of_locking(self):
  self.ns['StoryPending']=True;self.now=100;self.ns['OnUpdate']()
  self.assertEqual(self.calls,[('resume',),('update',1)])
 def test_hold_tick_drains_fraction_and_rearms_once(self):
  self.ns['OnUpdate']();self.assertEqual(self.calls,[('drain',.5),('update',1)])
 def test_alignment_midpoint_is_logged_only_once(self):
  self.ns['AlignmentMidpoint']=False;self.ns['OnUpdate']();self.ns['OnUpdate']();self.assertEqual(self.calls.count(('alignment','mid hold')),1)
 def test_ten_second_deadline_releases(self):
  self.now=10;self.ns['OnUpdate']();self.assertEqual(self.calls,[('drain',1.),('release',True)])
 def test_entry_timeout_aborts_without_completion(self):
  self.ns['Phase']=1;self.now=11;self.ns['OnUpdate']();self.assertEqual(self.calls,[('fail','animation phase timeout | phase=1')])
 def test_lost_ownership_aborts_without_drain(self):
  self.live=False;self.ns['OnUpdate']();self.assertEqual(self.calls,[('cleanup',False)])
 def test_automatic_release_has_no_escape_registration(self):
  self.assertNotIn('RegisterForKey(EscapeKey)',SEQ)
  self.assertNotIn('Event OnKeyDown(',SEQ)
 def test_aftermath_handoff_not_cleaned_before_token_published(self):
  self.ns['Phase']=4;self.ns['ExhaustionRequest']=0;self.ns['OnUpdate']()
  self.assertEqual(self.calls,[('update',1)])
 def test_finished_exhaustion_is_cleaned_after_handoff(self):
  self.ns['Phase']=4;self.ns['ExhaustionRequest']=12;self.ns['OnUpdate']()
  self.assertEqual(self.calls,[('cleanup',False)])

class CleanupTests(unittest.TestCase):
 def setUp(self):
  self.calls=[];self.owns=True;self.actor=NS(SetVehicle=lambda x:self.calls.append('vehicle'),Is3DLoaded=lambda:True)
  self.ns={'MMEDungeonTrapEquipment':NS(Restore=lambda *a:None),'MMEExhaustion':NS(Cancel=lambda *a:self.calls.append('exhaustion-cancel')), 'ExhaustionRequest':0,'Closing':False,'Phase':3,'EscapeKey':17,'Subject':self.actor,'Owner':'ours','MilkController':object(),'OwnMovement':True,'MilkState':1,'Removed':12.,'Anchor':None,'ExitAnchor':None,'Self':object(),'Kind':1,
   'StoryPending':False,'UnregisterForMenu':lambda _:None,'ReleaseConfirmed':False,'StopMilkingAudio':lambda:None,'IsLootChest':lambda:False,'IsLive':lambda:self.owns,'UnregisterForUpdate':lambda:self.calls.append('timer'),'UnregisterForKey':lambda k:self.calls.append('key'),
   'UnregisterForAnimationEvent':lambda *a:None,'EntryEvent':lambda:'entry','ExitEvent':lambda:'exit',
   'MMEAnimationSafety':NS(Owns=lambda *a:self.owns,GetResetBlockReason=lambda *a:'',Release=lambda *a:self.calls.append('owner')),
   'Game':NS(GetPlayer=lambda:self.actor,SetPlayerAIDriven=lambda x:self.calls.append('controls')),
   'Debug':NS(SendAnimationEvent=lambda *a:self.calls.append('reset')),'MMETrapMilking':NS(Finish=lambda *a:self.calls.append('effects'),Stop=lambda *a:None),
   'MMEDungeonTrapText':NS(PublishWithEffects=lambda *a:self.calls.extend(['notify','narrate'])),'PublishReleaseText':lambda:self.calls.extend(['notify','narrate']),
   'UnregisterForModEvent':lambda *a:None,'StorageUtil':NS(GetFormValue=lambda *a:None,GetIntValue=lambda *a:0),'DisableNoWait':lambda:None,'Delete':lambda:self.calls.append('delete')}
  self.ns.update(ClosingEpoch=-1,MMEExtensionsNative=NS(GetMovementSlapSession=lambda:2))
  code=translate('Finish','completed=False',SEQ).splitlines()
  code.insert(1,'    global ExhaustionRequest,Closing,ClosingEpoch,Phase,EscapeKey,Subject,Owner,MilkController,OwnMovement,MilkState,Removed,Anchor,ExitAnchor,Self,Kind')
  exec('\n'.join(code),self.ns)
 def saved_pose(self):
  self.ns["MMEExhaustion"].QueuePoseExit=lambda *args:self.calls.append("verify-pose")
  self.ns.update(ExhaustionRequest=1,Phase=4,ReleaseConfirmed=True,Epoch=1,MMEExtensionsNative=NS(GetMovementSlapSession=lambda:2),IsLive=lambda:False)
  self.ns['MMEAnimationSafety'].GetOwner=lambda _: 'ours' if self.owns else 'foreign'
  self.ns['Game'].GetFormFromFile=lambda *a:object()
 def test_saved_pose_queues_one_posture_check(self):
  self.saved_pose()
  self.ns['Finish'](False)
  self.ns['Finish'](False)
  self.assertEqual(self.calls.count('verify-pose'),1)
 def test_saved_pose_respects_foreign_owner(self):
  self.saved_pose()
  self.owns=False
  self.ns['MMEAnimationSafety'].GetResetBlockReason=lambda *a:'ownership changed'
  self.ns['Finish'](False)
  self.assertNotIn('verify-pose',self.calls)
 def test_saved_pose_waits_for_graph(self):
  self.saved_pose()
  self.actor.Is3DLoaded=lambda:False
  self.actor.IsDead=self.actor.IsDisabled=lambda:False
  self.ns['RegisterForSingleUpdate']=lambda _:self.calls.append('defer')
  self.ns['Finish'](False)
  self.assertEqual(self.calls,['defer'])
  self.assertIs(self.ns['Subject'],self.actor)
 def test_pending_mimic_recovery_flushes_after_other_creature(self):
  self.ns['StorageUtil'].GetIntValue=lambda *a:1
  self.ns['MMEMimicPlacement']=NS(RestoreAll=lambda:self.calls.append('restore-all'))
  self.ns['Finish'](True);self.assertIn('restore-all',self.calls)
 def test_completed_effects_once_and_input_removed(self):
  self.ns['Finish'](True);self.ns['Finish'](True)
  self.assertEqual(self.calls.count('effects'),1);self.assertEqual(self.calls.count('delete'),1)
  self.assertLess(self.calls.index('key'),self.calls.index('effects'));self.assertNotIn('notify',self.calls)  # Cleanup cannot publish an exhaustion-start message.
 def test_loot_chest_survives_cleanup(self):
  self.ns['IsLootChest']=lambda:True;self.ns['PlayAnimation']=lambda _:True;self.ns['Trace']=lambda _:None
  self.ns['Finish'](True);self.assertNotIn('delete',self.calls);self.assertIn('controls',self.calls)
 def test_replacement_restores_exit_position_and_disposes_marker(self):
  exit=NS(GetAngleZ=lambda:1.,DisableNoWait=lambda:None,Delete=lambda:self.calls.append('exit-delete'))
  self.ns['ExitAnchor']=exit;self.actor.MoveTo=lambda marker:self.calls.append(('exit-move',marker));self.actor.SetAngle=lambda *a:None
  self.ns['IsLootChest']=lambda:True;self.ns['PlayAnimation']=lambda _:True;self.ns['Trace']=lambda _:None
  self.ns['Finish'](True);self.assertIn(('exit-move',exit),self.calls);self.assertIn('exit-delete',self.calls);self.assertNotIn('delete',self.calls)
 def test_abort_restores_controls_without_completion(self):
  self.ns['Finish'](False);self.assertIn('controls',self.calls);self.assertNotIn('effects',self.calls);self.assertNotIn('notify',self.calls)
 def test_load_recovery_clears_saved_cleanup_guard(self):
  self.ns['Closing']=True
  self.ns['Finish']=lambda completed:self.calls.append(('recovered',completed))
  code=translate('Recover','',SEQ).splitlines();code.insert(1,'    global Closing')
  exec('\n'.join(code),self.ns);self.ns['Recover']()
  self.assertFalse(self.ns['Closing']);self.assertEqual(self.calls,[('recovered',False)])
 def test_load_event_does_not_restart_current_cleanup(self):
  self.ns.update(Closing=True,ClosingEpoch=2)
  self.ns['Finish']=lambda completed:self.fail('concurrent cleanup restarted')
  code=translate('Recover','',SEQ).splitlines();code.insert(1,'    global Closing')
  exec('\n'.join(code),self.ns);self.ns['Recover']()
  self.assertTrue(self.ns['Closing'])
 def test_foreign_owner_not_reset_or_reported_complete(self):
  self.owns=False;self.ns['Finish'](True)
  self.assertNotIn('controls',self.calls);self.assertNotIn('effects',self.calls);self.assertNotIn('notify',self.calls)

class LoadTests(unittest.TestCase):
 def run_load(self,active,epoch):
  calls=[];instance=object();ns={'WardrobeMaid':None,'BlockActivation':lambda _:None,'IsLootChest':lambda:False,'Epoch':epoch,'Self':instance,'StorageUtil':NS(GetFormValue=lambda *a:instance if active else None),'MMEExtensionsNative':NS(GetMovementSlapSession=lambda:7),'Recover':lambda:calls.append('recover')}
  source=SEQ.replace('Event OnLoad()', 'Function OnLoad()').replace('EndEvent','EndFunction')
  exec(translate('OnLoad','',source),ns);ns['OnLoad']();return calls
 def test_fresh_spawn_load_does_not_delete_uninitialized_trap(self):self.assertEqual(self.run_load(False,0),[])
 def test_saved_active_cleanup_is_recovered(self):self.assertEqual(self.run_load(True,6),['recover'])
 def test_current_session_load_preserves_active_encounter(self):self.assertEqual(self.run_load(True,7),[])

class AssetContracts(unittest.TestCase):
 def test_binding_cannot_leak_between_mcm_pages(self):
  source=(ROOT/'Source/Scripts/MMEAlertsMCM.psc').read_text(encoding='utf-8')
  reset=source.split('Event OnPageReset(',1)[1].split('EndEvent',1)[0]
  self.assertIn('dungeonTrapKeyOption = -1',reset)
 def test_namespaced_clips_have_exact_manifest(self):
  folder=ROOT/'fomod/choices/dungeon-surprises/meshes/actors/character/animations/MMETraps'
  lines=(folder/'FNIS_MMETraps_List.txt').read_text().splitlines()
  self.assertEqual(len(lines),8)
  for line in lines:
   parts=line.split();self.assertTrue(parts[-2].startswith('MMETrap'));self.assertTrue((folder/parts[-1]).is_file())
 def test_text_stubs_have_distinct_timing_and_length(self):
  data=json.loads((ROOT/'SKSE/Plugins/StorageUtilData/MMEAlerts/DungeonTraps.json').read_text(encoding='utf-8'))
  self.assertEqual(len(data['notifications']),6)
  for key,pool in data['notifications'].items():
   self.assertIn(key,data['narration'])
   for text in pool:self.assertLessEqual(len(text),90);self.assertIn('{actor}',text)

if __name__=='__main__':unittest.main()
