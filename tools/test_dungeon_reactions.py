"""Execute the actual witness and event-publication code at mocked engine boundaries."""
from pathlib import Path
from types import SimpleNamespace as NS
import re,unittest,json
from test_tentacle_tiers import translate
ROOT=Path(__file__).resolve().parents[1]
RAW=(ROOT/'Source/Scripts/MMEDungeonTrapReactions.psc').read_text()
SOURCE=re.sub(r'(?m)^([ \t]*)MMELog\.[^\n]+',lambda m:m[1]+'Noop()',RAW).replace('Keyword npcType','Actor npcType').replace(' as Keyword','')
class Actor:
 def __init__(self,name='npc',distance=100,follower=False):
  self.name=name;self.distance=distance;self.follower=follower;self.dead=False;self.sleep=0;self.child=False;self.disabled=False;self.unconscious=False;self.loaded=True;self.cell=1;self.hostile=False;self.scene=None;self.dialogue=False;self.combat=False;self.owner='';self.npc=True;self.sit=3
 def IsChild(self):return self.child
 def IsDead(self):return self.dead
 def IsDisabled(self):return self.disabled
 def IsUnconscious(self):return self.unconscious
 def Is3DLoaded(self):return self.loaded
 def GetSleepState(self):return self.sleep
 def GetParentCell(self):return self.cell
 def GetDistance(self,a):return self.distance
 def IsHostileToActor(self,a):return self.hostile
 def HasKeyword(self,k):return self.npc
 def GetCurrentScene(self):return self.scene
 def IsInDialogueWithPlayer(self):return self.dialogue
 def IsInCombat(self):return self.combat
 def IsPlayerTeammate(self):return self.follower
class Reactions(unittest.TestCase):
 def setUp(self):
  self.player=Actor('player');self.victim=Actor('victim');self.nearby=[];self.calls=[];self.directResult=0;self.historyResult=0
  self.ns=dict(Game=NS(GetPlayer=lambda:self.player,GetFormFromFile=lambda *a:'npc keyword'),
   MMEExtensionsNative=NS(GetNearbyActors=lambda radius:self.nearby),
   MMEAnimationSafety=NS(GetOwner=lambda a:a.owner),Noop=lambda:None,
   MMENarrationText=NS(IsBlank=lambda s:not s.strip()),
   MMEDialogueKnowledge=NS(AppendObserver=lambda f,s:'OBSERVER:'+f,Append=lambda f,s:'SELF:'+f),
   SkyrimNetApi=NS(RegisterPersistentEvent=lambda *a:self.record('history',*a),DirectNarration=lambda *a:self.record('reaction',*a)),Alarm=lambda *a:self.calls.append(('alarm',*a)))
  for name,args in [('IsWitness','candidate,subject'),('Witness','subject'),('Publish','subject,fact,completed=False')]:exec(translate(name,args,SOURCE),self.ns)
 def record(self,kind,*args):
  self.calls.append((kind,*args));return self.directResult if kind=='reaction' else self.historyResult
 def test_neutral_seated_vampire_can_witness_without_maid_or_friend_requirement(self):
  vampire=Actor('neutral vampire');self.assertTrue(self.ns['IsWitness'](vampire,self.victim))
 def test_victim_player_and_unavailable_witnesses_are_excluded(self):
  self.assertFalse(self.ns['IsWitness'](self.victim,self.victim));self.assertFalse(self.ns['IsWitness'](self.player,self.victim))
  for key,value in [('dead',True),('sleep',3),('child',True),('disabled',True),('unconscious',True),('loaded',False),('cell',2),('hostile',True),('scene',object()),('dialogue',True),('combat',True),('owner','other scene'),('npc',False),('distance',1600)]:
   a=Actor();setattr(a,key,value);self.assertFalse(self.ns['IsWitness'](a,self.victim),key)
 def test_follower_preferred_then_nearest_other_witness(self):
  near=Actor(distance=20);far=Actor(distance=200);follower=Actor(distance=500,follower=True)
  self.nearby=[far,near,follower];self.assertIs(follower,self.ns['Witness'](self.victim))
  self.nearby=[far,near];self.assertIs(near,self.ns['Witness'](self.victim))
 def test_capture_observer_addresses_player_not_captured_npc(self):
  a=Actor();self.nearby=[self.victim,self.player,a];self.ns['Publish'](self.victim,'capture fact')
  self.assertEqual([('reaction','[MME dungeon witness] OBSERVER:capture fact',a,self.player)],self.calls)
 def test_solo_capture_records_history_without_forcing_victim_speech(self):
  self.ns['Publish'](self.victim,'capture fact');self.assertEqual([('history','capture fact',self.victim,None)],self.calls)
 def test_release_with_witness_is_one_history_capable_reaction_not_duplicate_event(self):
  a=Actor();self.nearby=[a];self.ns['Publish'](self.victim,'released fact',True)
  self.assertEqual([('reaction','[MME dungeon witness] OBSERVER:released fact',a,self.player)],self.calls)
 def test_released_npc_can_react_when_alone(self):
  self.ns['Publish'](self.victim,'release',True);self.assertEqual([('reaction','SELF:release',self.victim,self.player)],self.calls)
 def test_solo_player_release_stays_in_history(self):
  self.ns['Publish'](self.player,'release',True);self.assertEqual([('history','release',self.player,None)],self.calls)
 def test_failed_reaction_preserves_history(self):
  self.nearby=[Actor()];self.directResult=1;self.ns['Publish'](self.victim,'release',True)
  self.assertEqual(['reaction','history'],[c[0] for c in self.calls])
 def test_empty_or_invalid_event_skips(self):
  self.ns['Publish'](None,'x');self.ns['Publish'](self.victim,' ');self.assertFalse(self.calls)
 def test_release_publish_waits_for_confirmed_exit_and_runs_once(self):
  source=(ROOT/'Source/Scripts/MMEDungeonSurprise.psc').read_text();calls=[]
  ns=dict(ReleaseConfirmed=False,ReleaseTextPublished=False,Subject='victim',Kind=2,MilkState=1,MMEDungeonTrapText=NS(PublishWithEffects=lambda *a:calls.append(a)))
  code=translate('PublishReleaseText','',source).replace('def PublishReleaseText():','def PublishReleaseText():\n    global ReleaseTextPublished');exec(code,ns)
  ns['PublishReleaseText']();self.assertFalse(calls)
  ns['ReleaseConfirmed']=True;ns['PublishReleaseText']();ns['PublishReleaseText']();self.assertEqual(1,len(calls))
 def test_defaults_are_concise_facts_and_both_capture_types_are_partial(self):
  d=json.loads((ROOT/'SKSE/Plugins/StorageUtilData/MMEAlerts/DungeonTraps.json').read_text(encoding='utf-8'))
  for key,value in d['narration'].items():
   text=value['template'];self.assertNotRegex(text,r'Narrator:|Describe |Do not |React |Return ')
   self.assertLess(len(text),180)
   if not key.endswith('complete'):self.assertIn('partly swallowed',text)
  self.assertIn('AppendObserver(fact, speaker)',RAW)
if __name__=='__main__':unittest.main()
