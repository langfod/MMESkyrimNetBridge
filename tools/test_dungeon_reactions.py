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
  self.actor=Actor();self.calls=[];self.result=0
  self.ns=dict(Noop=lambda:None,MMENarrationText=NS(IsBlank=lambda s:not s.strip()),
   MMEActorPromptState=NS(Refresh=lambda a:None),StorageUtil=NS(SetStringValue=lambda *a:None),MMEDialogueKnowledge=NS(ForRequest=lambda *a:'style'),
   SkyrimNetApi=NS(DirectNarration=lambda *a:self.record('reaction',*a),RegisterPersistentEvent=lambda *a:self.record('history',*a)),Alarm=lambda *a:self.calls.append(('alarm',*a)))
  exec(translate('Publish','subject,fact,completed=False',SOURCE),self.ns)
 def record(self,kind,*args):self.calls.append((kind,*args));return self.result if kind=='reaction' else 0
 def test_capture_uses_automatic_speakers_and_separate_scene_tag(self):
  self.ns['Publish'](self.actor,'Lydia is captured.')
  self.assertEqual([('reaction','[MME dungeon capture] Lydia is captured.',None,self.actor)],self.calls)
 def test_release_is_one_persistent_capable_request(self):
  self.ns['Publish'](self.actor,'Lydia is released.',True)
  self.assertEqual([('reaction','[MME dungeon release] Lydia is released.',None,self.actor)],self.calls)
 def test_failed_dispatch_preserves_named_victim_in_history(self):
  self.result=1;self.ns['Publish'](self.actor,'fact',True)
  self.assertEqual(('history','fact',self.actor,None),self.calls[-1])
 def test_invalid_or_blank_does_not_dispatch(self):
  self.ns['Publish'](None,'fact');self.ns['Publish'](self.actor,' ');self.assertEqual([],self.calls)
 def test_no_muting_filtering_or_forced_witness(self):
  self.assertNotRegex(RAW,r'IsWitness|Witness\(|Blacklist|PurgeDialogue|IsPlayerTeammate')
 def test_release_confirmed_once(self):
  source=(ROOT/'Source/Scripts/MMEDungeonSurprise.psc').read_text();calls=[]
  ns=dict(ReleaseConfirmed=False,ReleaseTextPublished=False,Subject='victim',Kind=2,MilkState=1,MMEDungeonTrapText=NS(PublishWithEffects=lambda *a:calls.append(a)))
  code=translate('PublishReleaseText','',source).replace('def PublishReleaseText():','def PublishReleaseText():\n    global ReleaseTextPublished');exec(code,ns)
  ns['PublishReleaseText']();self.assertFalse(calls);ns['ReleaseConfirmed']=True
  ns['PublishReleaseText']();ns['PublishReleaseText']();self.assertEqual(1,len(calls))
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
