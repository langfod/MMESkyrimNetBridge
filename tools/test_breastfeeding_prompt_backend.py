"""Execute shared OStim/SexLab context resolution and role-aware shout guidance."""
from pathlib import Path
from types import SimpleNamespace as NS
import re,unittest
from test_tentacle_tiers import translate
R=Path(__file__).resolve().parents[1]
D=(R/'Source/Scripts/MMEDebug.psc').read_text(encoding='utf-8')
S=(R/'Source/Scripts/MMEAlertsSkyrimNet.psc').read_text(encoding='utf-8')
def load(name,args,source,ns):
 if "Game" in ns and hasattr(ns["Game"], "GetFormFromFile"):
  ns.setdefault("MMEGroupShoutController",NS(ServiceForActor=lambda actor:ns["Game"].GetFormFromFile(0,"MMEAlert.esp")))
 source=source.replace(' as Bool','').replace('; cleared',' cleared').replace(' as MMEDebug','').replace('MMEDebug service =','Actor service =').replace('sslThreadController thread =','Actor thread =')
 source=re.sub(r'(?m)^\s*MMELog\.[^\n]+','',source)
 exec(translate(name,args,source),ns)
class Tests(unittest.TestCase):
 def setUp(self):
  self.source=object();self.drinker=object();self.other=object();self.owned=True
  self.ns=dict(ActiveSession=True,ActiveStartupConfirmed=True,ActiveMilkSource=self.source,ActiveDrinker=self.drinker,StillOwnsThread=lambda:self.owned)
  load('GetOStimBreastfeedingRole','participant',D,self.ns)
 def test_confirmed_roles_do_not_require_maid_status(self):
  self.assertEqual('source',self.ns['GetOStimBreastfeedingRole'](self.source))
  self.assertEqual('drinker',self.ns['GetOStimBreastfeedingRole'](self.drinker))
  self.assertEqual('',self.ns['GetOStimBreastfeedingRole'](self.other))
 def test_unconfirmed_ended_and_lost_ownership_suppress_context(self):
  for key in ['ActiveSession','ActiveStartupConfirmed']:
   self.ns[key]=False;self.assertEqual('',self.ns['GetOStimBreastfeedingRole'](self.source));self.ns[key]=True
  self.owned=False;self.assertEqual('',self.ns['GetOStimBreastfeedingRole'](self.source))
 def role_ns(self,ostim,stored='',thread=None):
  return dict(IsExtensionsEnabled=lambda:True,TracePromptCallback=lambda *a:None,PromptCallbackReturn=lambda c,a,v,r:v,
   Game=NS(GetFormFromFile=lambda *a:NS(GetOStimBreastfeedingRole=lambda a:ostim)),
   StorageUtil=NS(GetStringValue=lambda *a:stored,GetIntValue=lambda *a:4),
   Quest=NS(GetQuest=lambda q:NS(SexLab=NS(GetActorController=lambda a:thread,IsActorActive=lambda a:True))),
   ClearBreastfeedingPromptState=lambda *a:None,ResolveActorName=lambda *a:'actor',MMELog=NS(Diagnostic=lambda *a:None))
 def test_standard_prefers_confirmed_ostim_before_sexlab_lookup(self):
  ns=self.role_ns('source');ns['StorageUtil']=None
  load('BreastfeedingPromptRole','participant',S,ns)
  self.assertEqual('source',ns['BreastfeedingPromptRole'](self.source))
 def test_standard_preserves_valid_sexlab_fallback(self):
  positions=NS(Find=lambda a:0)
  ns=self.role_ns('',stored='source',thread=NS(tid=4,Positions=positions))
  load('BreastfeedingPromptRole','participant',S,ns)
  self.assertEqual('source',ns['BreastfeedingPromptRole'](self.source))
 def test_unready_actor_array_defers_without_clearing(self):
  ns=self.role_ns('',stored='source',thread=NS(tid=4,Positions=None));cleared=[]
  ns['ClearBreastfeedingPromptState']=lambda *a:cleared.append(a)
  load('BreastfeedingPromptRole','participant',S,ns)
  self.assertEqual('',ns['BreastfeedingPromptRole'](self.source));self.assertEqual([],cleared)
 def test_no_framework_role_produces_no_context(self):
  ns=self.role_ns('');load('BreastfeedingPromptRole','participant',S,ns)
  self.assertEqual('',ns['BreastfeedingPromptRole'](self.source))
 def test_source_only_gets_positive_shout_cue(self):
  role=['source'];shout=[True];calls=[]
  ns=dict(TracePromptCallback=lambda *a:None,PromptCallbackReturn=lambda c,a,v,r:v,
   BreastfeedingPromptRole=lambda a:role[0],ResolveActorName=lambda *a:'Saadia',
   Game=NS(GetFormFromFile=lambda *a:NS(IsShoutBreastfeedingSource=lambda a:shout[0])),
   MMENarrationText=NS(Text=lambda f,k,*a:calls.append(k) or k))
  load('BreastfeedingGuidanceText','participant',S,ns)
  self.assertIn('source_reaction',ns['BreastfeedingGuidanceText'](self.source))
  role[0]='drinker';self.assertEqual('guidance',ns['BreastfeedingGuidanceText'](self.drinker))
  role[0]='source';shout[0]=False;self.assertEqual('guidance',ns['BreastfeedingGuidanceText'](self.source))
  role[0]='';self.assertEqual('',ns['BreastfeedingGuidanceText'](self.other))
 def test_variants_share_the_role_facade_and_cleanup_refreshes(self):
  variant=(R/'fomod/choices/ostim-only/Source/Scripts/MMEDebug.psc').read_text(encoding='utf-8')
  self.assertEqual(1,variant.count('String Function GetOStimBreastfeedingRole('))
  a=D.split('String Function GetOStimBreastfeedingRole(',1)[1].split('EndFunction',1)[0]
  b=variant.split('String Function GetOStimBreastfeedingRole(',1)[1].split('EndFunction',1)[0]
  self.assertEqual(a,b)
  clear=D.split('Function ClearSessionState()',1)[1].split('EndFunction',1)[0]
  self.assertLess(clear.index('ActiveSession = False'),clear.index('MMEActorPromptState.Refresh(promptSource)'))
  self.assertIn('MMEActorPromptState.Refresh(promptDrinker)',clear)
 def test_footprints_are_gated_and_alarm_uses_rate_limited_owner(self):
  body=D.split('Function TraceOStimPromptSnapshot(',1)[1].split('EndFunction',1)[0]
  self.assertIn('MMELog.MasterDiagnostic',body);self.assertNotIn('MMEShoutBreastfeedingBridge.Alarm',body)
  self.assertIn('bounded readiness retry',body)
if __name__=='__main__':unittest.main()
