"""Execute developer chest gates with mocked optional plugins and engine APIs."""
from pathlib import Path
from types import SimpleNamespace as NS
import unittest
from test_tentacle_tiers import translate,Memory
ROOT=Path(__file__).resolve().parents[1]
RAW=(ROOT/'Source/Scripts/MMEDevQuickStart.psc').read_text(encoding='utf-8').replace('ObjectReference','Actor').replace(' as Actor','')
SOURCE='\n'.join(line for line in RAW.splitlines() if not line.strip().startswith('MMELog.MasterDiagnostic('))
class Gates(unittest.TestCase):
 def setUp(self):
  self.enabled=True;self.quick=False;self.pooled=[];self.present=True;self.module=True;self.started=[];self.epoch=1;self.done=True;self.lookups=0;self.memory=Memory();self.memory.GetFormValue=lambda *a:None;self.memory.UnsetIntValue=self.memory.UnsetFloatValue
  def lookup(*a):self.lookups+=1;return 'chest'
  self.ns={'Enabled':lambda:self.enabled,'Game':NS(GetModByName=lambda _:1 if self.present else 255,GetFormFromFile=lookup),
   'MMEChestEventPool':NS(ResolveChest=lambda identity:identity,ResourcesAvailable=lambda:self.module,StartCreature=lambda *a:self.started.append(a) or self.done,HandleActivation=lambda *a:self.pooled.append(a)),
   'MMEAlertsController':NS(IsExtensionsEnabled=lambda:True),'JsonUtil':NS(GetIntValue=lambda f,k,d:int(self.quick) if f=='/MMEAlerts/QuickStart' else d),'StorageUtil':self.memory,
   'MMEExtensionsNative':NS(GetMovementSlapSession=lambda:self.epoch),'Utility':NS(GetCurrentRealTime=lambda:100.,Wait=lambda _:None),
   'MMELog':NS(MasterDiagnostic=lambda _:None,Alarm=lambda _:None)}
  for name,args in [('GetMimicTestChest',''),('HandleMimicTest','opener,identity'),('ResetMimicTest',''),('GetQuickStartChest',''),('HandleQuickStartChest','opener,identity')]:
   code=translate(name,args,SOURCE).replace('+ accepted','+ str(accepted)');exec(code,self.ns)
 def test_no_developer_option_no_lookup_or_effect(self):
  self.enabled=False;self.ns['HandleMimicTest']('player','chest');self.assertEqual(self.lookups,0);self.assertEqual(self.started,[])
 def test_quick_start_routes_normal_pool(self):
  self.enabled=False;self.quick=True;self.ns['HandleMimicTest']('player','chest');self.assertEqual(self.pooled,[('player','chest',False)]);self.assertEqual(self.started,[])
 def test_developer_takes_precedence_over_quick_start(self):
  self.quick=True;self.ns['HandleMimicTest']('player','chest');self.assertEqual(len(self.started),1);self.assertEqual(self.pooled,[])
 def test_quick_start_without_ap_skips_without_lookup(self):
  self.enabled=False;self.quick=True;self.present=False;self.ns['HandleMimicTest']('player','chest');self.assertEqual(self.pooled,[]);self.assertEqual(self.lookups,0)
 def test_quick_start_rejects_other_chest(self):
  self.enabled=False;self.quick=True;self.ns['HandleMimicTest']('player','other');self.assertEqual(self.pooled,[])
 def test_quick_start_load_during_menu_wait_is_discarded(self):
  self.enabled=False;self.quick=True;self.ns['Utility'].Wait=lambda _:setattr(self,'epoch',2);self.ns['HandleMimicTest']('player','chest');self.assertEqual(self.pooled,[])
 def test_missing_optional_plugin_no_form_lookup(self):
  self.present=False;self.ns['HandleMimicTest']('player','chest');self.assertEqual(self.lookups,0);self.assertEqual(self.started,[])
 def test_other_chests_never_selected(self):self.ns['HandleMimicTest']('player','other');self.assertEqual(self.started,[])
 def test_missing_resources_deduplicates_alarm(self):
  self.module=False;self.ns['HandleMimicTest']('player','chest');self.assertEqual(self.started,[]);self.assertEqual(self.memory.GetIntValue('chest','MME.Dev.AP.MissingResource'),1)
 def test_once_per_test_and_explicit_reset(self):
  self.ns['HandleMimicTest']('player','chest');self.ns['HandleMimicTest']('player','chest');self.assertEqual(len(self.started),1)
  self.assertTrue(self.ns['ResetMimicTest']());self.ns['HandleMimicTest']('player','chest');self.assertEqual(len(self.started),2)
 def test_test_plugin_uses_actual_pinemoon_chest(self):
  source=(ROOT/'tools/dungeon-surprise-builder/Program.cs').read_text();self.assertIn('02B000:Skyrim.esm',source);self.assertIn('0C89C5:Skyrim.esm',source);self.assertNotIn('replaced.Base.SetTo',source)
 def test_developer_ap_selects_worm(self):
  self.ns['HandleMimicTest']('player','chest');self.assertEqual(self.started,[('chest','player',1)])
 def test_failed_entry_remains_retryable(self):
  self.done=False;self.ns['HandleMimicTest']('player','chest');self.assertEqual(self.memory.GetIntValue('chest','MME.Dev.AP.Worm.Done'),0)
 def test_save_load_during_menu_wait_does_not_start_stale_test(self):
  self.ns['Utility'].Wait=lambda _:setattr(self,'epoch',2);self.ns['HandleMimicTest']('player','chest');self.assertEqual(self.started,[])
 def test_active_encounter_blocks_reset(self):
  self.memory.GetFormValue=lambda *a:'active';self.assertFalse(self.ns['ResetMimicTest']())
 def test_native_exact_reference_branch_precedes_normal_classifier(self):
  source=(ROOT/'src/Plugin.cpp').read_text(encoding='utf-8');body=source.split('void ProcessOpenedDungeonChest(',1)[1].split('SocialVenue FindSocialVenue',1)[0]
  self.assertIn('0x317E7D, "AlternatePerspective.esp"',body)
  self.assertIn('developerChest && chest == developerChest',body)
  self.assertLess(body.index('MMEExtensions_DevMimicChestOpened'),body.index('IsCuratedDungeonBossChest(baseObject)'))
class Capacity(unittest.TestCase):
 def check(self,slots,mastery=1,player=False,registered=False,missing=False):
  class Slots(list):
   def Find(self,value,start=0):
    try:return self.index(value,start)
    except ValueError:return -1
  milk=None if missing else NS(MilkMaid=Slots(slots),Milklvl0fix=lambda:mastery)
  ns={'Quest':NS(GetQuest=lambda _:milk),'Game':NS(GetPlayer=lambda:'player'),'MMEExtensionsAPI':NS(IsMilkMaid=lambda _:registered)}
  source=(ROOT/'Source/Scripts/MMEChestEventPool.psc').read_text(encoding='utf-8')
  exec(translate('HasCapacity','target',source),ns);return ns['HasCapacity']('player' if player else 'ally')
 def test_missing_controller_fails_closed(self):self.assertFalse(self.check([],missing=True))
 def test_empty_registry_fails_closed(self):self.assertFalse(self.check([],player=True))
 def test_player_uses_reserved_slot(self):self.assertTrue(self.check([None,'full'],player=True))
 def test_existing_maid_does_not_need_new_slot(self):self.assertTrue(self.check([None,'full'],registered=True))
 def test_full_physical_registry_does_not_expand(self):self.assertFalse(self.check([None,'full'],mastery=100))
 def test_mastery_limited_slot_not_used(self):self.assertFalse(self.check([None,'full',None],mastery=1))
 def test_unlocked_free_slot_available(self):self.assertTrue(self.check([None,'full',None],mastery=2))

if __name__=='__main__':unittest.main()
