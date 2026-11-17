"""Execute shared request state transitions and retain installer/text contracts."""
from pathlib import Path
from types import SimpleNamespace as NS
import json,re,unittest,xml.etree.ElementTree as ET
from test_tentacle_tiers import translate
R=Path(__file__).resolve().parents[1]
S=(R/'Source/Scripts/MMEShoutBreastfeedingBridge.psc').read_text(encoding='utf-8')
Q=(R/'Source/Scripts/MMEBreastfeedingShoutEffect.psc').read_text(encoding='utf-8')
D=(R/'Source/Scripts/MMEDebug.psc').read_text(encoding='utf-8')
class Tests(unittest.TestCase):
 def setUp(self):
  self.events=[];self.stops=[];self.ticks=[];self.idle_blocks=[];self.idle_refreshes=[];self.now=100.;self.epoch=3
  self.actor=NS(IsInCombat=lambda:False)
  self.ns=dict(BFState='accepted',BFRequest=1000001,BFEpoch=3,BFThread=7,BFSource=self.actor,BFDrinker=self.actor,
    BFAbortedSource=None,BFAbortedDrinker=None,BFAbortedThread=-1,BFAbortedBackend='',BFAbortedAt=-100.,BFPlayerReplyTag='',BFPlayerReplyState=0,BFPlayerReplyAfterScene=False,BFPlayerReplyExpiresAt=0.,BFBackend='OStim',BFCaller='API',BFFailure='',BFDeadline=120.,BFStarting=False,BFCancelled=False,BFMMEStarted=True,BFEnding=False,BFStopRequested=False,
    MMEFullnessState=NS(Block=lambda *a:self.idle_blocks.append(a),Refresh=self.idle_refreshes.append),
    MMEExtensionsNative=NS(GetMovementSlapSession=lambda:self.epoch),
    Utility=NS(GetCurrentRealTime=lambda:self.now),
    MMEShoutBreastfeedingBridge=NS(Safe=lambda a:True,IsEnabled=lambda:True,Alarm=lambda *a:None),
    MMEAlertsController=NS(IsExtensionsEnabled=lambda:True),
    MMEExtensionsAPI=NS(PublishBreastfeedingStage=lambda *a:self.events.append(a),PublishBreastfeedingAborted=lambda *a:self.events.append(a)),
    StopBFThread=lambda:self.stops.append(True),RequestWatchdog=lambda:self.ticks.append(True),TryShoutFeederReaction=lambda:None)
  self.ns.update(Noop=lambda:None,BFTraceSexLabBoundary=lambda *a:None,ActiveSession=False,ActiveEndHandling=False)
  source=re.sub(r'(?m)^([ \t]*)MMELog\.[^\n]+',r'\1Noop()',D).replace('"bf:" + BFRequest','"bf:" + str(BFRequest)')
  globals_=', '.join(k for k in self.ns if k.startswith('BF'))
  for name,args in [('BFIsBusy',''),('BFTerminal','completed, reason'),('GetBreastfeedingRequestState','requestID'),('GetBreastfeedingRequestBackend','requestID'),('GetBreastfeedingRequestFailure','requestID'),('CancelBreastfeedingRequest','requestID'),('BFWatchdog','')]:
   py=translate(name,args,source).splitlines();py.insert(1,'    global '+globals_);exec('\n'.join(py),self.ns)
 def test_duplicate_terminal_is_at_most_once(self):
  self.ns['BFTerminal'](True,'done');self.ns['BFTerminal'](True,'duplicate')
  self.assertEqual('completed',self.ns['BFState']);self.assertEqual(1,len(self.events))
 def test_old_completion_keeps_its_own_idle_tokens_during_reentrant_acceptance(self):
  source=object();drinker=object();self.ns['BFSource']=source;self.ns['BFDrinker']=drinker
  def publish(*args):
   self.events.append(args)
   self.ns.update(BFRequest=1000002,BFState='accepted',BFSource='new source',BFDrinker='new drinker')
  self.ns['MMEExtensionsAPI'].PublishBreastfeedingStage=publish
  self.ns['BFTerminal'](True,'done')
  self.assertEqual([(source,'bf:1000001',False),(drinker,'bf:1000001',False)],self.idle_blocks)
  self.assertEqual([source,drinker],self.idle_refreshes)
  self.assertEqual('accepted',self.ns['BFState'])
 def test_cancellation_during_launch_waits_for_bound_identity(self):
  self.ns['BFStarting']=True
  self.assertTrue(self.ns['CancelBreastfeedingRequest'](1000001));self.assertTrue(self.ns['BFCancelled']);self.assertEqual([],self.stops)
 def test_wrong_or_expired_request_cannot_cancel(self):
  self.assertFalse(self.ns['CancelBreastfeedingRequest'](42));self.epoch=4
  self.assertFalse(self.ns['CancelBreastfeedingRequest'](1000001));self.assertEqual([],self.stops)
  self.assertEqual('unknown',self.ns['GetBreastfeedingRequestState'](1000001))
 def test_cancelled_scene_cannot_complete(self):
  self.ns['CancelBreastfeedingRequest'](1000001);self.ns['BFTerminal'](True,'late end')
  self.assertEqual('aborted',self.ns['BFState']);self.assertEqual(1,len(self.events));self.assertEqual(1,len(self.stops))
 def test_deadline_waits_for_callback_in_both_backends(self):
  for backend in ['OStim','Standard SexLab']:
   self.ns.update(BFState='started',BFBackend=backend,BFDeadline=90.,BFStopRequested=False);self.stops.clear()
   self.ns['BFWatchdog']();self.assertEqual('started',self.ns['BFState']);self.assertEqual([True],self.stops);self.assertEqual(110.,self.ns['BFDeadline'])
   self.ns['BFTerminal'](True,'backend ended');self.assertEqual('completed',self.ns['BFState'])
 def test_unconfirmed_end_aborts_after_grace(self):
  self.ns.update(BFState='started',BFDeadline=90.,BFStopRequested=True)
  self.ns['BFWatchdog']();self.assertEqual('aborted',self.ns['BFState'])
 def test_load_invalidates_without_stopping_reused_thread(self):
  self.epoch=4;self.ns['BFWatchdog']();self.assertEqual('aborted',self.ns['BFState']);self.assertEqual([],self.stops)
 def test_trigger_uses_mme_without_raw_scene_or_bonus(self):
  begin=S.split('Function Begin(',1)[1].split('EndFunction',1)[0]
  self.assertIn('group.Cast(1, participant)',begin)
  for text in ['UnequipAll','MoveTo','SendAnimationEvent','RestoreActorValue','AddPackageOverride','DisablePlayerControls']:
   self.assertNotIn(text,begin)
  self.assertNotIn('MMEMilkBoost.Apply',S)
 def test_learning_requires_real_player_milk_and_preserves_known_power(self):
  class Player:
   def __init__(self,sex):self.sex=sex;self.known=False;self.added=0
   def HasSpell(self,power):return self.known
   def AddSpell(self,power,silent):self.known=True;self.added+=1;return True
  for sex in [0,1]:
   player=Player(sex);settings={};messages=[]
   ns=dict(Game=NS(GetPlayer=lambda:player,GetFormFromFile=lambda *a:'power'),IsEnabled=lambda:True,
     JsonUtil=NS(GetIntValue=lambda p,k,d:settings.get(k,d)),Alarm=lambda *a:None,
     MMETextPool=NS(Pick=lambda *a:'learned'),Debug=NS(Notification=lambda text:messages.append(text)))
   body=re.sub(r'(?m)^\s*MMELog\.[^\n]+','',S).replace('Spell power =','String power =').replace(' as Spell','').replace('Shout voice =','String voice =').replace(' as Shout','')
   ns['GrantShout']=lambda:player.AddSpell('power',False)
   exec(translate('LearnFromMilkDrink','drinker, drinkKind',body),ns)
   for kind in [0,2]:ns['LearnFromMilkDrink'](player,kind)
   ns['LearnFromMilkDrink'](object(),1)
   settings['enableShoutBreastfeedingLearning']=0;ns['LearnFromMilkDrink'](player,1)
   self.assertEqual(0,player.added)
   settings.clear();ns['LearnFromMilkDrink'](player,3);ns['LearnFromMilkDrink'](player,1)
   self.assertEqual(1,player.added);self.assertEqual(['learned'],messages)
  for name in ['Learn','RecoverAndLearn']:
   self.assertNotIn('AddSpell',S.split('Function '+name+'()',1)[1].split('EndFunction',1)[0])
  self.assertNotIn('AddSpell',Q);self.assertNotIn('Event OnInit',Q)
 def test_shout_bypasses_dry_gate_but_generic_api_does_not(self):
  prefix=D.split('Int Function RequestBreastfeeding(',1)[1].split('    BFSequence += 1',1)[0]
  source='Int Function RequestBreastfeeding('+prefix+'    Return 1\nEndFunction'
  source=re.sub(r'(?m)^\s*MMELog\.[^\n]+','',source)
  ns=dict(GroupReservationAllows=lambda *a:True,BFIsBusy=lambda:False,BFStarting=False,ActiveSession=False,
   MMEAlertsController=NS(IsExtensionsEnabled=lambda:True),MMEShoutBreastfeedingBridge=NS(Safe=lambda a:True,IsSourceEligible=lambda a,c:c=="Shout"),
   MMEExtensionsAPI=NS(IsMilkMaid=lambda a:True),MME_Storage=NS(getMilkCurrent=lambda a:0.),AvailableBFBackend=lambda:'OStim')
  py=translate('RequestBreastfeeding','milkSource, drinker, caller',source).splitlines();py.insert(1,'    global BFStarting');exec('\n'.join(py),ns)
  self.assertEqual(1,ns['RequestBreastfeeding']('source','drinker','Shout'))
  self.assertEqual(0,ns['RequestBreastfeeding']('source','drinker','API'))
  self.assertIn('(!BFMMEStarted && BFCaller != "Shout") || BFCancelled',D)
 def test_ordinary_sources_are_shout_only_and_adult_female(self):
  actor=NS(GetActorBase=lambda:NS(GetSex=lambda:1))
  ns=dict(MMEExtensionsAPI=NS(IsMilkMaid=lambda a:False),Safe=lambda a:a is actor)
  exec(translate('IsSourceEligible','sourceActor, caller',S.replace('ActorBase sourceBase =','Actor sourceBase =')),ns)
  self.assertTrue(ns['IsSourceEligible'](actor,'Shout'))
  self.assertFalse(ns['IsSourceEligible'](actor,'API'))
  actor.GetActorBase=lambda:NS(GetSex=lambda:0)
  self.assertFalse(ns['IsSourceEligible'](actor,'Shout'))
  self.assertFalse(ns['IsSourceEligible'](None,'Shout'))
  ns['MMEExtensionsAPI'].IsMilkMaid=lambda a:True
  self.assertTrue(ns['IsSourceEligible'](actor,'API'))
 def test_cast_sound_is_independent_of_hit_or_scene_acceptance(self):
  played=[];player=object(); enabled=[True]
  sound=NS(Play=lambda actor:played.append(actor) or 7)
  settings=NS(GetIntValue=lambda p,k,d:1,GetFloatValue=lambda *a:100)
  wind=[]
  ns=dict(IsEnabled=lambda:enabled[0],Game=NS(GetPlayer=lambda:player,GetFormFromFile=lambda *a:NS(Cast=lambda *a:wind.append(a))),
   JsonUtil=settings,MMEReactionSounds=NS(Resolve=lambda *a:sound),Sound=NS(SetInstanceVolume=lambda *a:None),Alarm=lambda *a:None)
  body=re.sub(r'(?m)^\s*MMELog\.[^\n]+','',S).replace('Sound reaction =','Actor reaction =').replace('Spell wind =','Actor wind =').replace(' as Spell','')
  exec(translate('PlayTierMoan','tier',body),ns)
  exec(translate('PlayCastMoan','tier',body),ns)
  for tier in [1,2,3]:ns['PlayCastMoan'](tier)
  self.assertEqual([player]*3,played)
  ns['PlayCastMoan'](4);enabled[0]=False;ns['PlayCastMoan'](3)
  self.assertEqual(3,len(played));self.assertEqual(3,len(wind))
  self.assertLess(Q.index('PlayCastMoan(Tier)'),Q.index('Begin(selected)'))

 def test_ostim_duplicate_end_cannot_abort_or_award_twice(self):
  # Re-enter the opposite callback at the first external call: the actual race
  # seen in-game when modern and legacy OStim end events arrive together.
  for first,other in [('OnOStimThreadEnd','OnOStimEnd'),('OnOStimEnd','OnOStimThreadEnd')]:
   effects=[];terminal=[];ns=self.ns.copy()
   ns.update(ActiveSession=True,ActiveEndHandling=False,ActiveThreadID=0,ActiveIncludesPlayer=True,
    ActiveOwnsThread=True,ActiveStartupConfirmed=True,ActiveMMERequested=True,ActiveMMEStarted=True,ActiveMMECompleted=False,
    ActiveMilkSource='source',ActiveDrinker='drinker',ActiveSemanticIntent='',BFThread=-1,
    AlarmActive=lambda *a:None,RelinquishOwnership=lambda *a:None,
    CompleteBreastfeedingDrink=lambda *a:effects.append(a),
    MMENewMilkMaid=NS(HandleBreastfeedingCompleted=lambda *a:None,TraceStep=lambda *a:None))
   def finish(*args):terminal.append(args);ns['ActiveSession']=False
   ns['EndSession']=finish
   def trace(*args):ns[other]('event','',0,None)
   ns['TraceActive']=trace
   body=D.replace('Event OnOStimThreadEnd(', 'Function OnOStimThreadEnd(').replace('Event OnOStimEnd(', 'Function OnOStimEnd(').replace('EndEvent','EndFunction').replace('threadID as Int','int(threadID)')
   body=re.sub(r'(?m)^(\s*)TraceActive\([^\n]*',r'\1TraceActive("test callback")',body)
   for name in ['OnOStimThreadEnd','OnOStimEnd']:
    args='eventName, json, threadID, sender' if name=='OnOStimThreadEnd' else 'eventName, json, numArg, sender'
    lines=translate(name,args,body).splitlines();lines.insert(1,'    global ActiveEndHandling');exec('\n'.join(lines),ns)
   ns[first]('event','',0,None)
   self.assertEqual(1,len(effects));self.assertEqual(1,len(terminal));self.assertTrue(terminal[0][1])
 def test_power_is_core_without_external_shout_requirement(self):
  doc=ET.parse(R/'fomod/ModuleConfig.xml')
  self.assertFalse(any(p.attrib['name'].startswith('Shout Breastfeeding') for p in doc.findall('.//plugin')))
  self.assertNotIn('suckbreasts_shout.esp',S)
  self.assertIn('0x0009E1, "MMEAlert.esp"',S)
  self.assertNotIn('ShoutCompatibility',S)
  self.assertIn('MMEShoutBreastfeedingBridge.Begin(akTarget)',Q)
  self.assertIn('Game.GetCurrentCrosshairRef() as Actor',Q)
 def test_user_text_contracts_and_editor_entries(self):
  data=R/'SKSE/Plugins/StorageUtilData/MMEAlerts'
  pools=json.loads((data/'ShoutBreastfeedingNotifications.json').read_text());doc=json.loads((data/'Narration/ShoutBreastfeeding.json').read_text())
  for route in ['player_suckles_npc','npc_suckles_player']:
   self.assertEqual(5,len(pools[route]));self.assertTrue(all(len(t)<=90 and '{actor}' in t for t in pools[route]))
   self.assertIn('{actor}',doc['routes'][route]['template'])
  self.assertNotIn('_authoring',Q+S)
 def test_defaults_and_mcm_are_missing_only_and_read_only(self):
  m=(R/'Source/Scripts/MMEAlertsMCM.psc').read_text()
  for k in ['enableShoutBreastfeeding','enableShoutBreastfeedingEffects','enableShoutBreastfeedingNotifications','enableShoutBreastfeedingNarration']:
   self.assertIn('If !JsonUtil.HasIntValue(SettingsFile, "'+k+'")',m)
  self.assertNotIn('shoutDetectedOption = AddToggleOption',m)
  self.assertIn('Enable Breastfeeding Shout',m)
if __name__=='__main__':unittest.main()
