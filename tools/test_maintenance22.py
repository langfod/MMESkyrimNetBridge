"""Execute maintenance preview, fallback and bounded prompt refresh code."""
from pathlib import Path
from types import SimpleNamespace as NS
import re,unittest
from test_tentacle_tiers import translate
R=Path(__file__).resolve().parents[1]
A=(R/'Source/Scripts/MMEActorPromptState.psc').read_text(encoding='utf-8')
V=(R/'Source/MMECompatibilityOverrides/MilkLactacidScr.psc').read_text(encoding='utf-8')
D=(R/'Source/Scripts/MMEDwemerBlacksmithDialogue.psc').read_text(encoding='utf-8')
def load(name,args,source,ns):
 source=re.sub(r'(?m)^\s*MMELog\.[^\n]+','',source)
 source=source.replace('sslBaseVoice voice =','Actor voice =').replace('Armor wornArmor =','Actor wornArmor =')
 exec(translate(name,args,source),ns)
class Tests(unittest.TestCase):
 def test_pending_updates_use_one_writer_and_one_immediate_replay(self):
  state={'token':0,'busy':False,'dirty':False};owned=[];retry=[]
  def begin(actor):
   if state['busy']:state['dirty']=True;return 0
   state.update(busy=True,token=state['token']+1);return state['token']
  def end(actor,token,replay):
   if state['dirty'] and replay:state['dirty']=False;return 1
   result=2 if state['dirty'] else 0;state.update(busy=False,dirty=False);return result
  ns=dict(MMEExtensionsNative=NS(BeginActorPromptRefresh=begin,EndActorPromptRefresh=end),QueueRefreshRetry=lambda a:retry.append(a))
  def compose(actor):
   owned.append(actor);ns['Refresh'](actor)
  ns['RefreshOwned']=compose;load('Refresh','target',A,ns)
  ns['Refresh']('actor')
  self.assertEqual(['actor','actor'],owned);self.assertEqual(['actor'],retry);self.assertFalse(state['busy'])
 def test_stale_native_release_does_not_schedule_new_load_work(self):
  composed=[];retry=[]
  ns=dict(MMEExtensionsNative=NS(BeginActorPromptRefresh=lambda a:1,EndActorPromptRefresh=lambda *a:-1),RefreshOwned=lambda a:composed.append(a),QueueRefreshRetry=lambda a:retry.append(a))
  load('Refresh','target',A,ns);ns['Refresh']('actor');self.assertEqual(['actor'],composed);self.assertEqual([],retry)
 def test_preview_has_no_item_resolution_and_checks_cached_types(self):
  native=[0];protected=[False];locked=[False]
  def classify(*a):self.assertIsNone(a[-1]);return 0
  ns=dict(Quest=NS(GetQuest=lambda q:object()),Game=NS(GetPlayer=lambda:'player'),GetEligibilityFailure=lambda *a:'',GetWornBodyArmor=lambda a:'armor',
   MMEExtensionsNative=NS(GetWornItemAttachmentClass=lambda *a:native[0]),MMETimedArmorLock=NS(IsLocked=lambda a:locked[0],GetLockedArmor=lambda a:'armor'),
   MMEArmorScript=NS(ClassifyArmor=classify,GetMMEArmorProtectionReason=lambda *a:'protected' if protected[0] else ''))
  load('GetLiveServiceState','blacksmith',D,ns)
  self.assertEqual(1,ns['GetLiveServiceState']('smith'));native[0]=4;self.assertEqual(2,ns['GetLiveServiceState']('smith'))
  native[0]=2;self.assertEqual(3,ns['GetLiveServiceState']('smith'));native[0]=0;locked[0]=True;self.assertEqual(3,ns['GetLiveServiceState']('smith'))
  locked[0]=False;protected[0]=True;self.assertEqual(3,ns['GetLiveServiceState']('smith'))
  preview=D.split('Int Function GetLiveServiceState(',1)[1].split('EndFunction',1)[0]
  self.assertNotRegex(preview,r'MMEDwemerAttachment\.(Has|Identity|Request)|Utility\.Wait')
 def test_missing_sexlab_voice_uses_shared_fallback_only(self):
  fallback=[];voice=[]
  ns=dict(MMEReactionSounds=NS(Enabled=lambda key:True),MMEExtPlayVoiceFallback=lambda *a:fallback.append(a),StorageUtil=NS(UnsetIntValue=lambda *a:None),Utility=NS(RandomInt=lambda *a:80))
  load('MMEExtPlayVoiceSafe','MilkQ,akTarget',V,ns)
  ns['MMEExtPlayVoiceSafe'](NS(SexLab=None),'actor')
  ns['MMEExtPlayVoiceSafe'](NS(SexLab=NS(PickVoice=lambda a:None)),'actor')
  ns['MMEExtPlayVoiceSafe'](NS(SexLab=NS(PickVoice=lambda a:NS(Moan=lambda *a:voice.append(a)))),'actor')
  ns['MMEReactionSounds'].Enabled=lambda key:False
  ns['MMEExtPlayVoiceSafe'](NS(SexLab=None),'actor')
  self.assertEqual(2,len(fallback));self.assertEqual([('actor',80,False)],voice)
 def test_fallback_suppression_is_not_a_failure(self):
  alarms=[];result=[0]
  ns=dict(MMEReactionSounds=NS(PlayNewMilkMaidMoan=lambda a:result[0]),MMEExtVoiceFailure=lambda *a:alarms.append(a),StorageUtil=NS(UnsetIntValue=lambda *a:None))
  load('MMEExtPlayVoiceFallback','akTarget,reason',V,ns)
  ns['MMEExtPlayVoiceFallback']('actor','no voice');self.assertEqual([],alarms)
  result[0]=-1;ns['MMEExtPlayVoiceFallback']('actor','no voice');self.assertEqual(1,len(alarms))
 def test_legacy_conversion_property_and_early_preview_contract(self):
  self.assertIn('MilkQUEST Property MilkQ Auto',V)
  wrapper=(R/'Source/Scripts/MMEBlacksmithDialogue.psc').read_text(encoding='utf-8').split('Function Fragment_RefreshBlacksmithArmorState(',1)[1].split('EndFunction',1)[0]
  self.assertLess(wrapper.index('MMEDwemerBlacksmithDialogue.GetLiveServiceState'),wrapper.index('Parent.Fragment_00'))
  self.assertIn('MME Vendor Timing',wrapper)
if __name__=='__main__':unittest.main()
