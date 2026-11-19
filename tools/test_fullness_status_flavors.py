"""Fullness flavor publication and optional-blank validation execute production Papyrus."""
from pathlib import Path
from types import SimpleNamespace as NS
import sys,unittest,json,re
R=Path(__file__).resolve().parents[1];sys.path.insert(0,str(R/'tools'))
from test_tentacle_tiers import translate
class Tests(unittest.TestCase):
 def test_all_flavors_publish_and_clear_without_actor_state_mutation(self):
  store={};values={k:k+' flavor' for k in ['empty','below_half','half_to_full','full']}
  ns=dict(StorageUtil=NS(SetStringValue=lambda actor,key,v:store.update({(actor,key):v})),MMENarrationText=NS(GetRaw=lambda f,k:values[k]),MMELog=NS(MasterDiagnostic=lambda *a:None))
  src=(R/'Source/Scripts/MMEActorPromptState.psc').read_text()
  exec(translate('RefreshFullnessFlavors','',src),ns);ns['RefreshFullnessFlavors']()
  self.assertEqual(len(store),4);self.assertTrue(all(a is None and k.startswith('MME.Prompt.FullnessFlavor.') for a,k in store))
  values['empty']='';values['full']='Edited';ns['RefreshFullnessFlavors']()
  self.assertEqual(store[None,'MME.Prompt.FullnessFlavor.empty'],'');self.assertEqual(store[None,'MME.Prompt.FullnessFlavor.full'],'Edited')
 def test_blank_exception_is_limited_to_known_flavor_routes(self):
  schema=json.loads((R/'tools/narration-schema.json').read_text());allowed={(f,k) for f,rs in schema.items() for k,m in rs.items() if m.get('allowEmpty')}
  self.assertEqual(allowed,{('ActorStatus',k) for k in ['empty','below_half','half_to_full','full']})
  defaults=NS(Tokens=lambda f,k:'||' if f=='ActorStatus' or (f,k)==('Lore','shared_guidance') else '',AllowsEmpty=lambda f,k:(f,k) in allowed)
  ns=dict(CanonicalToken=lambda t:t,MMENarrationDefaults=defaults,IsBlank=lambda v:not v.strip(),StringUtil=NS(Find=lambda s,k,start=0:s.find(k,start),GetLength=len,Substring=lambda s,a,n=None:s[a:] if not n else s[a:a+n]))
  exec(translate('ValidTemplate','fileKey,routeKey,value',(R/'Source/Scripts/MMENarrationText.psc').read_text()),ns)
  valid=ns['ValidTemplate']
  self.assertTrue(valid('ActorStatus','empty',''));self.assertTrue(valid('ActorStatus','full','   '));self.assertFalse(valid('Lore','shared_guidance',''));self.assertFalse(valid('Bogus','empty',''))
  self.assertTrue(valid('ActorStatus','below_half','A modest bounty.'));self.assertFalse(valid('ActorStatus','below_half','{actor}'))
 def test_refresh_uses_existing_load_edit_reload_boundary(self):
  src=(R/'Source/Scripts/MMEActorPromptState.psc').read_text();self.assertEqual(src.count('    RefreshFullnessFlavors()'),1)
  self.assertIn('    RefreshFullnessFlavors()',src.split('Function Initialize() Global')[1].split('EndFunction')[0]);self.assertNotIn('RegisterForUpdate',src)
  prompt=(R/'SkyrimNetPrompts/0260_mme_extensions_milkmaid.prompt').read_text();self.assertNotIn('MME.Prompt.Leak',prompt);self.assertNotIn('leaking.',prompt)
if __name__=='__main__':unittest.main()
