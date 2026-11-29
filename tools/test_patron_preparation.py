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
  self.ns=dict(AutoEpisode=0,AutoEpoch=0,AutoFeedingObserved=False,ObserveStanding=lambda:None,SampleTravel=lambda:None,EndTravelTiming=lambda reason:None,Phase='preparing',Maid=maid,Patron=patron,Owner='test',Epoch=1,Deadline=10,MaidPreparation=1,PatronPreparation=2,
   PlayerSource=False,PlayerReceives=False,DirectDialogue=False,Busy=lambda:self.ns['Phase']!='cancelled',Enabled=lambda:True,Safe=lambda a:True,CancelRequested=False,
   MMEExtensionsNative=NS(GetMovementSlapSession=lambda:1),
   MMEActorPreparation=NS(SocialBlockReason=lambda a,o:self.reason[index(a)],GetReadiness=lambda a,o,n:self.ready[index(a)]),
   Finish=finish,BeginApproach=approach,FeedingService=lambda:None,QueueApproachRetry=lambda *args:False,GetTravelScene=lambda:None,GetReplyScene=lambda:None,
   Utility=NS(GetCurrentRealTime=lambda:self.now),Alarm=lambda reason:self.result.append(('alarm',reason)),
   TraceHandoffWait=lambda detail:None,RegisterForSingleUpdate=lambda seconds:self.result.append(('tick',seconds)))
  source=SOURCE.replace('Scene maidScene','Actor maidScene').replace('Scene patronScene','Actor patronScene').replace('Event OnUpdate()','Function OnUpdate()').replace('EndEvent','EndFunction').replace('MMEDebug feed','Actor feed').replace('Scene travel','Actor travel').replace('Scene reply','Actor reply').replace('Package hold','Actor hold').replace('If Phase == "settling_offer"'+chr(10)+'                Trace("timing | standing hold confirmed | seconds=" + (Utility.GetCurrentRealTime() - (Deadline - 5.0)))'+chr(10)+'            EndIf'+chr(10)+'            If PlayerSource','If PlayerSource')
  exec(translate('Busy','',source),self.ns)
  exec(translate('ScheduleEncounterUpdate','',source),self.ns)
  code=translate('OnUpdate','',re.sub(r'(?m)^ +TraceHandoffWait\(.*\)\r?$','',source))
  code=code.replace('def OnUpdate():','def OnUpdate():\n    global Phase, Deadline, FeedRequest')
  exec(code,self.ns)
 def test_installed_menu_signatures(self):
  for name,count in [('MilkRole',3),('Candidate',2),('CandidateInSearch',5)]:
   params=re.search(r'Bool Function '+name+r'\(([^)]*)\)', SOURCE).group(1)
   self.assertEqual(len(params.split(',')),count,name)
 def test_invited_maid_allowed_but_search_and_slave_exclusions_still_apply(self):
  roles=[]
  milk=NS(MilkSlave=NS(Find=lambda actor:-1),MilkMaid=NS(Find=lambda actor:0),MilkMaidFaction=None,MilkSlaveFaction=None)
  ns=dict(StorageUtil=NS(HasFloatValue=lambda *args:True))
  source=SOURCE.replace('Faction role = elsieRoles[i] as Faction','Actor role = elsieRoles[i]')
  exec(translate('MilkRoleForOffer','target,milk,elsieRoles,allowInvitedMaid=False',source),ns)
  blocked=ns['MilkRoleForOffer']
  self.assertTrue(blocked(Actor(),milk,roles))
  self.assertFalse(blocked(Actor(),milk,roles,True))
  milk.MilkSlave.Find=lambda actor:0
  self.assertTrue(blocked(Actor(),milk,roles,True))
  self.assertIn('invitedMaidAllowed = mode == 2 && playerOffer && explicitPatron != None', SOURCE)
 def test_clicked_line_finishes_while_patron_stands(self):
  maid,patron=self.ns['Maid'],self.ns['Patron']
  maid.GetCurrentScene=patron.GetCurrentScene=lambda:None
  patron.GetCurrentPackage=lambda:'hold'
  self.ns['MMEActorPreparation'].HoldPackage=lambda:'hold'
  self.ns.update(Phase='clicked_closing',ExpectedTurn=3,ActiveTurn=-1,
   GetReplyScene=lambda:NS(IsPlaying=lambda:False),DialoguePairInRange=lambda a,b:True,
   MMEAnimationSafety=NS(Owns=lambda a,o:True),Trace=lambda msg:None)
  self.ready[:]=[1,0]
  self.ns['OnUpdate']()
  self.assertEqual(self.ns['Phase'],'clicked_closing')
  self.ready[1]=1
  self.ns['OnUpdate']()
  self.assertEqual(self.ns['Phase'],'offering')

 def test_clicked_offer_cues_pose_once_and_keeps_final_turn(self):
  clicked=SOURCE.split("Int Function RequestClickedOffer(")[1].split("EndFunction")[0]
  self.assertLess(clicked.index("If earlyPose"),clicked.index("ElseIf customOpening"))
  self.assertEqual(clicked.count("SendAnimationEvent(source, \"ELVHandsBehindPose\")"),1)
  self.assertIn("ExpectedTurn = 2",SOURCE)
  early=(Path(__file__).resolve().parents[1]/"Source/Scripts/MMEDrinkTracker.psc").read_text().split("Event OnPatronSpeechStarted(")[1].split("EndEvent")[0]
  self.assertLess(early.index("IsMilkMaid(player)"),early.index("SendAnimationEvent"))
  self.assertNotIn("Utility.Wait",early)
  self.assertLess(early.index("FeedingHasPairMember"),early.index("SendAnimationEvent"))
  self.assertLess(clicked.index("FeedingHasPairMember"),clicked.index("SendAnimationEvent"))
  cleanup=clicked.split("CloseClickObservers()",1)[1]
  self.assertLess(cleanup.index("FeedingHasPairMember"),cleanup.index("IdleForceDefaultState"))
  self.assertLess(cleanup.index("ExternalResetBlockReason"),cleanup.index("IdleForceDefaultState"))
 def test_queued_feeding_and_external_scenes_block_either_participant(self):
  api=(Path(__file__).resolve().parents[1]/"Source/Scripts/MMEPatronEncounterAPI.psc").read_text()
  api=api.replace('MMEDebug service =','Actor service =').replace(' as MMEDebug','')
  owned=set()
  ostim=set()
  sexlab=set()
  ns=dict(Game=NS(GetFormFromFile=lambda *_:NS(OwnsParticipant=owned.__contains__)),
          MMEOStimIntegration=NS(IsActorInScene=ostim.__contains__,IsActorInSexLab=sexlab.__contains__))
  exec(translate('FeedingHasPairMember','source,receiver',api),ns)
  blocked=ns['FeedingHasPairMember']
  for system in (owned,ostim,sexlab):
   system.add('someone else')
   self.assertFalse(blocked('player','Jenassa'))
   for actor in ('player','Jenassa'):
    system.add(actor)
    self.assertTrue(blocked('player','Jenassa'))
    system.remove(actor)
 def test_offer_holds_the_pair_before_dialogue(self):
  hold=object()
  def request_hold(actor,owner):
   self.result.append(('hold',actor))
   return True
  self.ns.update(Phase='ready_offer',PlayerSource=True,Trace=lambda msg:None,
   MMEAnimationSafety=NS(Owns=lambda *args:True),
   PlayOfferPose=lambda turn:self.result.append(('pose',turn)),ObservePatronGesture=lambda:None,
   GetReplyScene=lambda:NS(Start=lambda:self.result.append(('reply',))))
  prep=self.ns['MMEActorPreparation']
  prep.HoldForSocialPresentation=request_hold
  prep.HoldPackage=lambda:hold
  for actor in (self.ns['Maid'],self.ns['Patron']):
   actor.GetCurrentScene=lambda:None
   actor.GetCurrentPackage=lambda:hold
  for expected in ('settling_offer','offering'):
   self.ns['OnUpdate']()
   self.assertEqual(expected,self.ns['Phase'])
   self.assertTrue(self.ns['Busy']())
  self.assertEqual([('reply',)],
   [result for result in self.result if result[0]!='tick'])
 def test_waits_for_both_without_starting_or_holding_movement(self):
  self.ready=[1,0];self.ns['OnUpdate']();self.assertEqual([('tick',0.25)],self.result)
 def test_standing_pair_reuses_hold_until_travel_changes_it(self):
  prep=self.ns['MMEActorPreparation']
  prep.HoldForSocialPresentation=lambda *args:self.result.append(('refresh',)) or True
  self.ready=[1,1]
  exec(translate('EnsurePresentationHold','target, preparation',SOURCE),self.ns)
  self.assertTrue(self.ns['EnsurePresentationHold'](self.ns['Maid'],2147483647))
  self.assertEqual([],self.result)
  self.ns['Phase']='approaching'
  self.assertTrue(self.ns['EnsurePresentationHold'](self.ns['Maid'],2147483647))
  self.assertEqual([('refresh',)],self.result)
 def test_both_ready_handoff(self):
  self.ready=[1,1];self.ns['OnUpdate']();self.assertEqual([('approach',),('tick',1.0)],self.result)
 def test_failed_preparation_cleans_without_rescheduling(self):
  self.ready=[1,-2];self.ns['OnUpdate']();self.assertEqual([('finish',False,'preparation interrupted')],self.result)
 def test_new_foreign_scene_blocks(self):
  self.reason[1]='dialogue or scene active';self.ns['OnUpdate']();self.assertEqual('finish',self.result[0][0]);self.assertEqual(1,len(self.result))
 def test_normal_standing_timeout_is_not_an_alarm(self):
  self.now=11;self.ns['OnUpdate']();self.assertEqual([('finish',False,'phase timeout')],self.result)
 def test_disabled_encounter_cleans_before_preparation(self):
  self.ns['Enabled']=lambda:False;self.ns['OnUpdate']();self.assertEqual([('finish',False,'patron offers disabled')],self.result)
 def test_queued_cancellation_cleans_before_preparation(self):
  self.ns['CancelRequested']=True
  self.ns['OnUpdate']()
  self.assertEqual([('finish',False,'cancelled by caller')],self.result)
 def test_return_to_furniture_cancels_before_any_offer_pose(self):
  self.ns['Maid'].sit=3
  exec(translate('BeginOffer','',SOURCE.replace('Scene travel','Actor travel').replace('Scene clickedReply','Actor clickedReply')),self.ns)
  self.ns['BeginOffer']()
  self.assertEqual([('finish',False,'actor returned to furniture before offer')],self.result)
 def test_return_to_furniture_queues_retry_without_starting_offer(self):
  self.ns['Patron'].sit=3
  def queue(stand,reason):
   self.result.append(('retry',stand,reason))
   self.ns.update(Phase='retrying',Deadline=self.now+10)
   return True
  self.ns['QueueApproachRetry']=queue
  exec(translate('BeginOffer','',SOURCE.replace('Scene travel','Actor travel').replace('Scene clickedReply','Actor clickedReply')),self.ns)
  self.ns['BeginOffer']()
  self.assertEqual([('retry',True,'actor returned to furniture')],self.result)
 def test_approach_timeout_preserves_player_and_requires_owned_destination(self):
  self.ns['Phase']='approaching'
  maid=self.ns['Maid']
  maid.GetDistance=lambda other:240
  self.ns['Game']=NS(GetPlayer=lambda:maid)
  self.now=10
  self.ns['OnUpdate']()
  self.assertEqual([('finish',False,'approach destination unavailable')],self.result)
 def test_timed_out_npc_moves_once_to_owned_partner(self):
  import math
  maid=self.ns['Maid']
  patron=self.ns['Patron']
  maid.GetDistance=lambda other:240
  maid.GetParentCell=patron.GetParentCell=lambda:'inn'
  patron.GetAngleZ=lambda:0
  maid.MoveTo=lambda *args:self.result.append(('move',args))
  self.ns.update(Phase='approaching',Game=NS(GetPlayer=lambda:None),MMEAnimationSafety=NS(Owns=lambda a,o:True),
   Math=NS(Sin=math.sin,Cos=math.cos),DialoguePairInRange=lambda a,b:True,
   Trace=lambda text:None,BeginOffer=lambda:self.ns.update(Phase='ready_offer',Deadline=15))
  self.now=10
  self.ns['OnUpdate']()
  self.assertEqual([('move',(patron,0.0,70.0,0.0,False))],[r for r in self.result if r[0]=='move'])
 def test_holds_are_not_applied_until_preparation_ready(self):
  request=SOURCE.split('Function RequestInternal(',1)[1].split('Function BeginApproach()',1)[0]
  self.assertNotIn('SetDontMove(',request);self.assertNotIn('ApproachScene.Start()',request)
  self.assertIn('ReleasePlayerMovement()\n            Phase = "starting"',SOURCE)
  self.assertIn('ReleasePlayerMovement()\n    If MaidAlias',SOURCE)
 def test_nearby_visible_pair_skips_the_travel_scene(self):
  self.check_close_range_route(148,True,True)
 def test_farther_or_obstructed_pairs_keep_the_travel_scene(self):
  self.check_close_range_route(181,True,False)
  self.check_close_range_route(148,False,False)
 def test_player_movement_release_is_owned_and_only_changes_movement(self):
  calls=[]
  ns=dict(PlayerMovementHeld=False,Game=NS(EnablePlayerControls=lambda *flags:calls.append(flags),
   IsMovementControlsEnabled=lambda:True),Trace=lambda msg:None,Alarm=lambda msg:self.fail(msg))
  code=translate('ReleasePlayerMovement','',SOURCE)
  code=code.replace('def ReleasePlayerMovement():','def ReleasePlayerMovement():\n    global PlayerMovementHeld')
  exec(code,ns)
  ns['ReleasePlayerMovement']()
  self.assertEqual([],calls)
  ns['PlayerMovementHeld']=True
  ns['ReleasePlayerMovement']()
  ns['ReleasePlayerMovement']()
  self.assertEqual([(True,False,False,False,False,False,False,False)],calls)
 def check_close_range_route(self,distance,visible,skip):
  calls=[]
  maid=NS(GetDistance=lambda a:distance,HasLOS=lambda a:visible,GetCurrentScene=lambda:None,IsInDialogueWithPlayer=lambda:False)
  patron=NS(HasLOS=lambda a:visible,GetCurrentScene=lambda:None,IsInDialogueWithPlayer=lambda:False,SetDontMove=lambda hold:None,EvaluatePackage=lambda:None)
  ns=dict(StartTravelTiming=lambda *args:None,Maid=maid,Patron=patron,Owner='test',NPCTravel=None,RequestedAt=0,PlayerSource=False,PlayerReceives=False,DirectDialogue=False,
   Game=NS(GetFormFromFile=lambda *a:'run'),MMEActorPreparation=NS(BeginPatronTravel=lambda *a:calls.append('travel') or True),
   StorageUtil=NS(SetStringValue=lambda *a:None),Utility=NS(GetCurrentRealTime=lambda:0),Trace=lambda *a:None,
   BeginOffer=lambda:calls.append('offer'),ApproachGate=NS(SetValue=lambda x:None),ApproachScene=NS(Start=lambda:calls.append('travel')))
  exec(translate('BeginApproach','',SOURCE.replace(' as Package','').replace('Package route =','route =')),ns)
  ns['BeginApproach']()
  self.assertEqual(['offer' if skip else 'travel'],calls)
if __name__=='__main__':unittest.main()
