"""Request coverage and execution of the actual Papyrus text-composition subset."""
from pathlib import Path
import re,json,unittest,sys
from types import SimpleNamespace
ROOT=Path(__file__).resolve().parents[1]
HELPER=(ROOT/'Source/Scripts/MMEDialogueKnowledge.psc').read_text(encoding='utf-8')

def function(name):
 return re.search(r'String Function '+name+r'\([^\n]+\n(.*?)EndFunction',HELPER,re.S)[1]

class Composer:
 def __init__(self,milk='Milk background.',guidance='Shared test guidance.'):
  self.milk,self.guidance=milk,guidance;self.alarms=[];self.shared={}
 def run(self,name,**values):
  storage=SimpleNamespace(GetIntValue=lambda *a:0,SetIntValue=lambda *a:None,SetStringValue=lambda a,k,v:self.shared.update({k:v}))
  text=SimpleNamespace(GetRaw=lambda file,key:self.milk if key=='milk_lore' else self.guidance,IsBlank=lambda s:not s.strip())
  strings=SimpleNamespace(Find=lambda s,t:s.lower().find(t.lower()),GetLength=len,Substring=lambda s,start,length=None:s[start:] if length is None else s[start:start+length])
  values.update(MMENarrationText=text,StringUtil=strings,StorageUtil=storage,ForRequest=self.ForRequest,Append=self.Append)
  active=[True]
  for raw in function(name).splitlines():
   line=raw.strip()
   if not line or line.startswith(';'):continue
   def expr(s):return eval(s.replace('||',' or ').replace('&&',' and '),{'__builtins__':{}},values)
   if line.startswith('If '):active.append(active[-1] and bool(expr(line[3:])));continue
   if line=='EndIf':active.pop();continue
   if not active[-1]:continue
   if line.startswith('MMELog.') or line.startswith('StorageUtil.SetInt') or line.startswith('MMEActorPromptState.Refresh('):continue
   if line.startswith('StorageUtil.SetStringValue('):expr(line);continue
   if line.startswith('AlarmOnce('):self.alarms.append('missing lore');continue
   if line.startswith('Return '):return expr(line[7:])
   match=re.fullmatch(r'(?:(?:String|Int) )?(\w+) = (.+)',line);assert match,line
   values[match[1]]=expr(match[2])
  raise AssertionError('No return in '+name)
 def ForRequest(self,speaker,route):return self.run('ForRequest',speaker=speaker,route=route)
 def Append(self,content,speaker):return self.run('Append',content=content,speaker=speaker)

class Contracts(unittest.TestCase):
 def test_editable_shared_guidance_and_current_defaults(self):
  data=ROOT/'SKSE/Plugins/StorageUtilData/MMEAlerts/Narration'
  lore=json.loads((data/'Lore.json').read_text(encoding='utf-8'))['routes']
  guidance=lore['shared_guidance']['template']
  self.assertNotIn(guidance,lore['milk_lore']['template'])
  for speaker in ['Player','Lydia',None]:
   c=Composer(milk=lore['milk_lore']['template'],guidance=guidance);output=c.Append('Event.',speaker)
   self.assertNotIn(guidance,output)
   self.assertEqual(c.shared['MME.Prompt.ReactionStyle'],guidance)
   self.assertNotIn('## Milk Maid Status',output)
   self.assertNotIn(lore['milk_lore']['template'],output)
  full=json.loads((data/'Fullness.json').read_text())['routes']
  for key in ['narrate_milk_full_1','build_restrained_capacity_content_1']:
   self.assertIn('leaking',full[key]['template'])
  self.assertIn('"shared_guidance"', (ROOT/'Source/Scripts/MMENarrationDefaults.psc').read_text())
  presentation=json.loads((ROOT/'tools/narration-presentation.json').read_text(encoding='utf-8'))['entries']
  self.assertEqual(presentation['Lore.shared_guidance']['order'],presentation['Lore.milk_lore']['order']+1)
 def test_actual_composition_neutral_identity_and_fresh_text(self):
  c=Composer();output=c.Append('Lydia drinks milk.','Lydia')
  self.assertEqual(output,'[MME reaction:self] Lydia drinks milk.')
  self.assertNotIn('Shared test guidance.',output)
  self.assertEqual(c.shared['MME.Prompt.ReactionStyle'],'Shared test guidance.')
  self.assertNotIn('Lydia is a Milk Maid',output)
  self.assertNotIn('Narration instructions:',output)
  self.assertNotIn('[MME shared knowledge]',output)
  c.guidance='EDITED shared guidance.'
  self.assertEqual(c.Append('Another event.',None),'[MME reaction:observer] Another event.')
  self.assertEqual(c.shared['MME.Prompt.ReactionStyle'],'EDITED shared guidance.')
 def test_named_observer_keeps_observer_perspective(self):
  c=Composer();text=c.run('AppendObserver',content='Lydia is caught by a mimic.',observer='Hulda')
  self.assertEqual(text,'[MME reaction:observer] Lydia is caught by a mimic.')
  self.assertNotIn('Hulda',text)
 def test_no_duplicate_empty_or_cross_request_state(self):
  c=Composer();first=c.Append('An event.','Hulda')
  self.assertEqual(c.Append(first,'Hulda'),first)
  for text in ['', '   ', '\n']:self.assertEqual(c.Append(text,None),text)
  self.assertEqual(c.ForRequest(None,'automatic'),c.ForRequest('Lydia','known'))
  self.assertNotIn('Hulda',c.ForRequest('Lydia','known'))
 def test_bad_lore_preserves_original_event(self):
  for c in [Composer(guidance='')]:
   self.assertEqual(c.Append('Original event.',None),'[MME reaction:observer] Original event.')
   self.assertEqual(len(c.alarms),1)
 def test_legacy_general_lore_is_not_injected(self):
  self.assertEqual(Composer(milk='old personal lore').ForRequest(None,'test'),Composer(milk='').ForRequest(None,'test'))
  self.assertNotIn('GetRaw("Lore", "milk_lore")',HELPER)
 def test_every_direct_request_uses_its_actual_originator(self):
  count=0
  for filename in ['MMEAlertsSkyrimNet','MMEChestCurseNarration']:
   source=(ROOT/'Source/Scripts'/f'{filename}.psc').read_text(encoding='utf-8')
   calls=re.findall(r'(\w+) = MMEDialogueKnowledge.Append\((\w+), ([^\n]+)\)\s+Int result = SkyrimNetApi.DirectNarration\((\w+), ([^,\n]+), ([^\n]+)\)',source)
   if filename=='MMEAlertsSkyrimNet':
    body=source.split('Int Function RequestShoutFeederReaction(',1)[1].split('EndFunction',1)[0]
    self.assertIn('prompt = MMEDialogueKnowledge.Append(prompt, feeder)',body)
    self.assertIn('Int result = SkyrimNetApi.DirectNarration(prompt, feeder, drinker)',body)
    self.assertLess(body.index('MMEDialogueKnowledge.Append'),body.index('service.GetBreastfeedingRequestState'))
    calls.append(('prompt','prompt','feeder','prompt','feeder','drinker'))
   expected=17 if filename=='MMEAlertsSkyrimNet' else 1
   self.assertEqual(len(calls),expected)
   self.assertEqual(source.count('SkyrimNetApi.DirectNarration('),expected)
   for assigned,content,known,submitted,origin,target in calls:
    self.assertEqual(assigned,content);self.assertEqual(content,submitted);self.assertEqual(known,origin)
   count+=len(calls)
  self.assertEqual(count,18)
 def test_all_private_contexts_escape_and_render_knowledge(self):
  count=0
  for filename in ['MMEAlertsSkyrimNet','MMEChestCurseNarration']:
   source=(ROOT/'Source/Scripts'/f'{filename}.psc').read_text(encoding='utf-8')
   lines=[l for l in source.splitlines() if 'String contextJson =' in l]
   self.assertEqual(len(lines),source.count('SkyrimNetApi.SendCustomPromptToLLM('))
   for line in lines:
    self.assertIn('MMEDialogueKnowledge.ForRequest(Game.GetPlayer(), "player self-comment")',line)
    self.assertRegex(line,r'EscapeJsonString\(MMEDialogueKnowledge.ForRequest')
    self.assertIn('milkKnowledge',line)
   count+=len(lines)
  self.assertEqual(count,9)
  template=(ROOT/'SkyrimNetPrompts/mme_wearer_self_comment.prompt').read_text(encoding='utf-8')
  system=template.split('[ system ]')[1].split('[ end system ]')[0]
  self.assertIn('{{ milkKnowledge }}',system);self.assertIn('{{ playerInstructions }}',system)
  sample=Composer(milk='A quote: "milk"; slash \\; Unicode: \u00e9; newline\n').ForRequest('Player','test')
  self.assertEqual(json.loads(json.dumps({'milkKnowledge':sample}))['milkKnowledge'],sample)
 def test_no_new_dependencies_or_gameplay_and_existing_identity(self):
  self.assertNotRegex(HELPER,r'SkyrimNetApi|AssignSlot|setMilk|setLactacid|JsonUtil\.|RegisterFor|Utility.Wait')
  self.assertIn('MMELog.MasterDiagnostic(',HELPER);self.assertIn('MMELog.Alarm(',HELPER)
  self.assertIn('StorageUtil.GetIntValue(None, alarmKey, 0) == 0',HELPER)
  bridge=(ROOT/'Source/Scripts/MMEAlertsSkyrimNet.psc').read_text(encoding='utf-8')
  body=bridge.split('String Function MilkLoreText(',1)[1].split('EndFunction',1)[0]
  self.assertIn('If IsRealMMEMilkmaid(participant)',body)
  self.assertIn('ResolveActorName(participant, "The Milk Maid")',body)
  self.assertIn('$scriptNames += "MMEDialogueKnowledge"',(ROOT/'build-package.ps1').read_text(encoding='utf-8'))

class ReactionRouting(unittest.TestCase):
 def test_speaker_role_is_event_local_and_legacy_instruction_block_removed(self):
  c=Composer()
  a=c.Append('Ion finished milking.','Ion')
  b=c.Append('The player drank milk.',None)
  self.assertEqual(a,'[MME reaction:self] Ion finished milking.')
  self.assertEqual(b,'[MME reaction:observer] The player drank milk.')
  self.assertNotIn('Ion',str(c.shared))
  self.assertEqual(a,'[MME reaction:self] Ion finished milking.')
  self.assertEqual(c.Append('Fact. Narration instructions: old guidance','Ion'),'[MME reaction:self] Fact. ')
  self.assertEqual(c.Append('Narration instructions: old guidance','Ion'),'')
 def test_real_speaker_helper_and_echo_guard(self):
  from test_tentacle_tiers import translate
  player=object();npc=object();alarms=[]
  ns={'Game':SimpleNamespace(GetPlayer=lambda:player),'StringUtil':SimpleNamespace(Find=lambda s,t:s.lower().find(t.lower())), 'AlarmOnce':lambda *args:alarms.append(args)}
  exec(translate('SelfSpeaker','affected',HELPER),ns)
  exec(translate('IsInstructionEcho','line',HELPER),ns)
  self.assertIs(ns['SelfSpeaker'](npc),npc)
  self.assertIsNone(ns['SelfSpeaker'](player))
  self.assertFalse(ns['IsInstructionEcho']('Ah, what a relief!'))
  for line in ['Narration instructions: Be playful.', '[MME reaction:self] Fact.', 'Return one brief, first-person spoken line as Ion.']:
   self.assertTrue(ns['IsInstructionEcho'](line))
  self.assertEqual(len(alarms),3)
 def test_speaker_assignment_and_observer_exceptions(self):
  s=(ROOT/'Source/Scripts/MMEAlertsSkyrimNet.psc').read_text()
  for name in ['NarrateArmorEquip','NarrateArmorStrip','NarrateMilkFull','NarrateMilkHalfFull','NarrateChestMilkDrink','NarrateNPCMilkDrink','NarrateMilkMaidThought','NarrateBoundMilkMaidThought']:
   body=s.split('Function '+name+'(',1)[1].split('EndFunction',1)[0]
   self.assertIn('MMEDialogueKnowledge.SelfSpeaker(',body,name)
   self.assertIn('DirectNarration(content, reactionSpeaker, reactionListener)',body,name)
  observer=s.split('Function NarratePlayerMilkDrink(',1)[1].split('EndFunction',1)[0]
  self.assertIn('DirectNarration(content, None, None)',observer)
  feeder=s.split('Function RequestShoutFeederReaction(',1)[1].split('EndFunction',1)[0]
  self.assertIn('DirectNarration(prompt, feeder, drinker)',feeder)
 def test_system_extension_is_scoped_to_trigger_not_history_or_actor_flags(self):
  prompt=(ROOT/'SkyrimNetPrompts/0265_mme_reaction.prompt').read_text()
  for text in ['triggeringEvent.type == "direct_narration"','triggeringEvent.data.narration','[MME reaction:self]','[MME reaction:observer]']:
   self.assertIn(text,prompt)
  self.assertNotRegex(prompt,r'get_recent_events|for event|MME.Prompt.Role|SetStringValue')
  self.assertIn('submodules\\system_head\\0265_mme_reaction.prompt',(ROOT/'build-package.ps1').read_text())

if __name__=='__main__':unittest.main(testRunner=unittest.TextTestRunner(stream=sys.stdout))
