from pathlib import Path
import unittest,re
from types import SimpleNamespace as NS
from test_tentacle_tiers import translate, Memory
ROOT=Path(__file__).resolve().parents[1]
raw=(ROOT/'Source/Scripts/MMEMimicPlacement.psc').read_text().replace('ObjectReference','Actor')
source='\n'.join(x for x in raw.splitlines() if not x.strip().startswith('MMELog.'))
class Store(Memory):
 def GetFormValue(self,actor,key,default=None):return self.values.get((actor,key),default)
 GetStringValue=GetFormValue
 UnsetStringValue=Memory.UnsetFloatValue
 SetFormValue=Memory.SetFloatValue
 UnsetFormValue=Memory.UnsetFloatValue
 UnsetIntValue=Memory.UnsetFloatValue
class Chest:
 def __init__(self,locked=False):self.locked=locked;self.disabled=False;self.deleted=False;self.items=['original loot'];self.calls=[]
 def GetNumItems(self):return len(self.items)
 def RemoveAllItems(self,dest,keep,quest):dest.items.extend(self.items);self.items.clear()
 def IsLocked(self):return self.locked
 def Lock(self,b):self.locked=b;self.calls.append(('lock',b))
 def Enable(self):self.disabled=False;self.calls.append('enable')
 def Disable(self):self.disabled=True;self.calls.append('disable')
 def Delete(self):self.deleted=True
 def IsDisabled(self):return self.disabled
class Recovery(unittest.TestCase):
 def setUp(self):
  self.store=Store();self.original=Chest(True);self.original.disabled=True;self.proxy=Chest();self.proxy.items=[]
  self.store.SetFormValue(self.proxy,'MME.Mimic.Original',self.original);self.store.FormListAdd(None,'MME.Mimic.Proxies',self.proxy,False)
  self.settings={};self.safe=True;self.enabled=True;self.now=1
  self.ns={'MMEChestTrapTargets':NS(PlayerEnabled=lambda:self.settings.get('enableTrapPlayerTarget',1)==1),'MMEChestEventPool':NS(ResolveChest=lambda identity:identity,ScopeAllows=lambda chest:True),'StorageUtil':self.store,'JsonUtil':NS(GetIntValue=lambda p,k,d=0:self.settings.get(k,d),SetIntValue=lambda p,k,v:self.settings.__setitem__(k,v),GetFloatValue=lambda p,k,d=0:self.settings.get(k,d)),'MMEExtensionsNative':NS(IsSafeMimicChest=lambda *a:self.safe),'MMEDevQuickStart':NS(Enabled=lambda:False),'MMEAlertsController':NS(IsExtensionsEnabled=lambda:self.enabled),'Utility':NS(GetCurrentGameTime=lambda:self.now),'Game':NS(GetPlayer=lambda:'player'),'MMEExtensionsAPI':NS(IsMilkMaid=lambda _:False)}
  # Papyrus implicitly converts the cooldown duration to text when reporting a refusal.
  reason = translate('StartBlockReason', 'proxy,opener,shoutVolunteer=False', source)
  exec(reason.replace('+ ((nextAllowed - now) * 24.0)', '+ str((nextAllowed - now) * 24.0)'), self.ns)
  for name,args in [('CanStart','proxy,opener'),('Accepted','proxy,opener'),('Restore','proxy'),('RestoreAll',''),('IsClaimed','identity')]:exec(translate(name,args,source),self.ns)
 def test_restore_preserves_original_identity_and_loot(self):
  result=self.ns['Restore'](self.proxy);self.assertIs(result,self.original);self.assertEqual(result.items,['original loot']);self.assertFalse(result.disabled);self.assertTrue(self.proxy.deleted);self.assertFalse(result.locked)
 def test_partial_loot_returns_only_remainder(self):
  self.original.items=[];self.proxy.items=["remaining"];self.store.SetIntValue(self.proxy,"MME.Mimic.HoldsLoot",1)
  self.assertIs(self.ns["Restore"](self.proxy), self.original)
  self.assertEqual(self.original.items, ["remaining"]);self.assertTrue(self.proxy.deleted)
 def test_cancelled_lockpick_preserves_lock(self):
  self.proxy.locked=True;self.ns['Restore'](self.proxy);self.assertTrue(self.original.locked)
 def test_locked_proxy_cannot_start(self):
  self.proxy.locked=True;self.assertFalse(self.ns['CanStart'](self.proxy,'player'))
 def test_runtime_quest_or_ownership_guard_rechecked(self):
  self.safe=False;self.assertFalse(self.ns['CanStart'](self.proxy,'player'))
 def test_cooldown_blocks_without_consuming_bonus(self):
  self.store.SetFloatValue(None,'MMEExtensions.ChestArmor.NextAllowedGameDay',2);self.assertFalse(self.ns['CanStart'](self.proxy,'player'));self.assertEqual(self.store.GetIntValue('player','MMEExtensions.ChestPool.FirstUsed'),0)
 def test_recovery_defers_while_scene_owns_actor(self):
  self.store.SetFormValue(None,'MMEExtensions.DungeonSurprise.Active','active');self.ns['RestoreAll']();self.assertEqual(self.settings['enableDungeonMimic'],0);self.assertTrue(self.original.disabled);self.assertEqual(self.store.GetIntValue(None,'MME.Mimic.RestorePending'),1)
 def test_idle_recovery_restores_all(self):
  self.ns['RestoreAll']();self.assertFalse(self.original.disabled);self.assertEqual(self.store.FormListCount(None,'MME.Mimic.Proxies'),0)
 def test_failed_roll_does_not_block_legacy_but_placed_mimic_does(self):
  self.store.SetIntValue(self.original,'MME.Mimic.Rolled',1);self.assertFalse(self.ns['IsClaimed'](self.original))
  self.store.SetIntValue(self.original,'MME.Mimic.Claimed',1);self.assertTrue(self.ns['IsClaimed'](self.original))
 def test_only_accepted_encounter_consumes_bonus(self):
  self.ns['Accepted'](self.proxy,'player');self.assertEqual(self.store.GetIntValue('player','MMEExtensions.ChestPool.FirstUsed'),1)
 def test_player_opt_out_preserves_first_bonus(self):
  self.settings['enableTrapPlayerTarget']=0
  self.ns['Accepted'](self.proxy,'player')
  self.assertEqual(self.store.GetIntValue('player','MMEExtensions.ChestPool.FirstUsed'),0)
 def test_external_trigger_restored_and_loot_preserved(self):
  trigger=Chest();trigger.Disable()
  self.store.SetFormValue(self.proxy,'MME.Mimic.Trigger',trigger)
  self.ns['Restore'](self.proxy)
  self.assertFalse(trigger.IsDisabled())
  self.assertFalse(self.original.IsDisabled())
  self.assertEqual(self.original.items,['original loot'])
  self.assertIsNone(self.store.GetFormValue(self.proxy,'MME.Mimic.Trigger'))
 def test_external_roll_endpoints_and_no_reroll(self):
  exec(translate('ChooseExternal','original,source',source),self.ns)
  self.ns['Utility'].RandomInt=lambda lo,hi:50
  for chance,expected in [(0,False),(49,False),(50,True),(100,True)]:
   original=Chest();self.settings['externalMimicShare']=chance
   self.assertEqual(self.ns['ChooseExternal'](original,'OMNOMS'),expected)
   self.assertFalse(self.ns['ChooseExternal'](original,'OMNOMS'))
class NativeBindings(unittest.TestCase):
 def test_base_binding_is_allowed_but_custom_scripts_are_not(self):
  text=(ROOT/'include/MimicSafety.h').read_text()
  condition=re.search(r'if \(name && \((.*?)\)\) continue;',text).group(1)
  condition=condition.replace('||',' or ')
  predicate=lambda name:eval(condition,{'_stricmp':lambda a,b:0 if a.lower()==b.lower() else 1,'name':name})
  for name in ['ObjectReference','Form']:self.assertTrue(predicate(name),name)
  for name in ['defaultAddBookScript','defaultBlockActivation','MMEDungeonSurprise','CustomQuestChest']:self.assertFalse(predicate(name),name)
 def test_only_authorized_exact_starter_can_keep_its_quest_alias(self):
  text=(ROOT/'include/MimicSafety.h').read_text()
  starter=re.search(r'const bool starter = (.*?);',text).group(1).replace('&&',' and ')
  rejection=re.search(r'if \(([^\n]+)\) return rejected\("runtime quest alias"\);',text).group(1)
  rejection=rejection.replace('!starter','not starter').replace('!aliases->aliases.empty()','has_alias').replace('&&',' and ')
  for authorized,ap,chest,expected in [(True,'ap','ap',False),(False,'ap','ap',True),(True,'ap','other',True),(True,None,'other',True)]:
   is_starter=bool(eval(starter,{},dict(developer=authorized,ap=ap,chest=chest)))
   self.assertEqual(expected,bool(eval(rejection,{},dict(starter=is_starter,has_alias=True))))
  self.assertIn('return rejected("custom attached script")',text)
  self.assertIn('return rejected("quest inventory")',text)
if __name__=='__main__':unittest.main()
