"""Build-time contracts and production dispatch at mocked engine boundaries. No gameplay."""
from pathlib import Path
from types import SimpleNamespace as NS
import re,unittest,json
from test_tentacle_tiers import translate
ROOT=Path(__file__).resolve().parents[1]
RAW=(ROOT/'Source/Scripts/MMEDungeonTrapReactions.psc').read_text()
SOURCE=re.sub(r'(?m)^([ \t]*)MMELog\.[^\n]+',lambda m:m[1]+'Noop()',RAW)
class Actor:
 def IsDead(self):return False
 def IsDisabled(self):return False
 def IsChild(self):return False
class Reactions(unittest.TestCase):
 def setUp(self):
  self.actor=Actor();self.calls=[];self.result=0;self.settings={}
  self.ns=dict(StringUtil=NS(Find=lambda text, sub:text.find(sub)),JsonUtil=NS(GetIntValue=lambda f,k,d:self.settings.get(k,d)),Noop=lambda:None,MMENarrationText=NS(IsBlank=lambda s:not s.strip()),
   MMEActorPromptState=NS(Refresh=lambda a:None),StorageUtil=NS(SetStringValue=lambda *a:None),MMEDialogueKnowledge=NS(ForRequest=lambda *a:'style'),
   SkyrimNetApi=NS(DirectNarration=lambda *a:self.record('reaction',*a),RegisterPersistentEvent=lambda *a:self.record('history',*a)),Alarm=lambda *a:self.calls.append(('alarm',*a)))
  exec(translate('EffectKey','kind,effect',SOURCE),self.ns)
  exec(translate('EffectEnabled','kind,effect,initial=1,settings=None',SOURCE),self.ns)
  exec(translate('NarrationEnabled','completed,kind=2',SOURCE),self.ns)
  exec(translate('Publish','subject,fact,completed=False,kind=2',SOURCE),self.ns)
 def record(self,kind,*args):self.calls.append((kind,*args));return self.result if kind=='reaction' else 0
 def test_capture_uses_automatic_speakers_and_separate_scene_tag(self):
  self.ns['Publish'](self.actor,'Lydia is captured.')
  self.assertEqual([('reaction','[MME dungeon capture] Lydia is captured.',None,self.actor)],self.calls)
 def test_volunteer_is_a_selection_event(self):
  fact='[MME mimic volunteer] Hulda eagerly volunteers.'
  self.ns['Publish'](self.actor,fact)
  self.assertEqual([('reaction',fact,None,self.actor)],self.calls)
 def test_release_is_one_persistent_capable_request(self):
  self.settings['enableDungeonTrapReleaseNarration']=1
  self.ns['Publish'](self.actor,'Lydia is released.',True)
  self.assertEqual([('reaction','[MME dungeon release] Lydia is released.',None,self.actor)],self.calls)
 def test_failed_dispatch_preserves_named_victim_in_history(self):
  self.settings['enableDungeonTrapReleaseNarration']=1
  self.result=1;self.ns['Publish'](self.actor,'fact',True)
  self.assertEqual(('history','fact',self.actor,None),self.calls[-1])
 def test_release_defaults_to_history_without_dialogue(self):
  self.ns['Publish'](self.actor,'Lydia is released.',True)
  self.assertEqual([('history','Lydia is released.',self.actor,None)],self.calls)
 def test_capture_off_does_not_block_release_on(self):
  self.settings.update(enableDungeonTrapNarration=0,enableDungeonTrapReleaseNarration=1)
  self.ns['Publish'](self.actor,'captured')
  self.ns['Publish'](self.actor,'released',True)
  self.assertEqual(['history','reaction'],[c[0] for c in self.calls])
 def test_independent_effects_and_legacy_defaults(self):
  self.settings.update(enableDungeonTrapNarration=0,mimicTrapNarration=1,enableDungeonTrapStories=0)
  enabled=self.ns['EffectEnabled']
  self.assertTrue(enabled(2,'Narration'));self.assertFalse(enabled(1,'Narration'));self.assertFalse(enabled(3,'Narration'))
  self.assertTrue(enabled(3,'Stories'));self.assertFalse(enabled(2,'Stories'))
 def test_failed_silent_history_alarms(self):
  self.ns['SkyrimNetApi'].RegisterPersistentEvent=lambda *a:1
  self.ns['Publish'](self.actor,'released',True)
  self.assertEqual('alarm',self.calls[-1][0])
 def test_worm_realignment_uses_reference_loop_transition_only(self):
  source=(ROOT/'Source/Scripts/MMEDungeonSurprise.psc').read_text()
  start=source.index('Function StartHold(')
  end=source.index('    TraceAlignment("loop start")',start)+len('    TraceAlignment("loop start")')
  code=source[start:end]+'\nEndFunction'
  for kind,live,accepted,expected in [(1,True,True,['trace','move','trace']),(2,True,True,['trace']),(1,False,True,['finish']),(1,True,False,['fail'])]:
   calls=[]
   actor=NS(PlayIdle=lambda _:accepted)
   ns=dict(Kind=kind,Subject=actor,GetDistance=lambda _:10.0,GetIdle=lambda _:None,IsLive=lambda:live,LiveBlockReason=lambda:'test interruption',Fail=lambda _:calls.append('fail'),Finish=lambda _:calls.append('finish'),Utility=NS(GetCurrentRealTime=lambda:0),MoveTo=lambda a:calls.append('move'),Trace=lambda _:None,TraceAlignment=lambda _:calls.append('trace'))
   exec(translate('StartHold','',code),ns)
   ns['StartHold']()
   self.assertEqual(expected,calls)
 def test_transient_unload_defers_to_watchdog(self):
  source=(ROOT/'Source/Scripts/MMEDungeonSurprise.psc').read_text()
  code=source[source.index('Event OnUnload()'):].split('EndEvent',1)[0]+'EndEvent'
  for phase,closing,expected in [(2,False,[1.0]),(0,False,[]),(2,True,[])]:
   calls=[]
   ns=dict(Phase=phase,Closing=closing,ReleaseConfirmed=False,Trace=lambda _:None,RegisterForSingleUpdate=lambda delay:calls.append(delay))
   exec(translate('OnUnload','',code.replace('Event OnUnload()','Function OnUnload()').replace('EndEvent','EndFunction')),ns)
   ns['OnUnload']();self.assertEqual(expected,calls)
 def test_invalid_or_blank_does_not_dispatch(self):
  self.ns['Publish'](None,'fact');self.ns['Publish'](self.actor,' ');self.assertEqual([],self.calls)
 def test_no_muting_filtering_or_forced_witness(self):
  self.assertNotRegex(RAW,r'IsWitness|Witness\(|Blacklist|PurgeDialogue|IsPlayerTeammate')
 def test_release_confirmed_once(self):
  source=(ROOT/'Source/Scripts/MMEDungeonSurprise.psc').read_text();calls=[]
  ns=dict(ReleaseConfirmed=False,ReleaseTextPublished=False,Subject='victim',Kind=2,MilkState=1,MMEDungeonTrapText=NS(NotifyRelease=lambda *a:calls.append(a)))
  code=translate('PublishReleaseText','',source).replace('def PublishReleaseText():','def PublishReleaseText():\n    global ReleaseTextPublished');exec(code,ns)
  ns['PublishReleaseText']();self.assertFalse(calls);ns['ReleaseConfirmed']=True
  ns['PublishReleaseText']();ns['PublishReleaseText']();self.assertEqual(1,len(calls))
 def test_release_dialogue_follows_completed_exhaustion(self):
  trap=(ROOT/'Source/Scripts/MMEDungeonSurprise.psc').read_text()
  begin=trap.split('Function BeginAftermath()',1)[1].split('EndFunction',1)[0]
  finish=trap.split('Function Finish(Bool',1)[1].split('EndFunction',1)[0]
  self.assertNotIn('NarrateRelease',begin)
  self.assertIn('MMEExhaustion.EndedNormally(Subject, ExhaustionRequest)',finish)
  self.assertLess(finish.index('MMEAnimationSafety.Release'),finish.index('MMEDungeonTrapText.NarrateRelease'))
 def test_concise_facts_keep_victim_and_partial_capture(self):
  d=json.loads((ROOT/'SKSE/Plugins/StorageUtilData/MMEAlerts/DungeonTraps.json').read_text(encoding='utf-8'))
  for key,value in d['narration'].items():
   text=value['template'];self.assertIn('{actor}',text);self.assertLess(len(text),180)
   self.assertNotRegex(text,r'Narrator:|Describe |Do not |React |Return |unable to speak')
   if not key.endswith('complete'):self.assertIn('partly swallowed',text)
 def test_scoped_inline_narration_respects_user_setting(self):
  prompt=(ROOT/'SkyrimNetPrompts/0501_mme_dungeon_scene.prompt').read_text()
  self.assertIn('is_narration_enabled()',prompt);self.assertIn('in *asterisks*',prompt)
  self.assertIn('Then speak naturally as your own character.',prompt)
  self.assertIn('[MME dungeon capture]',prompt);self.assertIn('[MME dungeon release]',prompt)
  self.assertNotRegex(prompt,r'cannot speak|unable to speak|only moans|do not speak')
if __name__=='__main__':unittest.main()
