"""Offline transaction checks; engine calls are mocked, no Skyrim process is used."""
from pathlib import Path
from types import SimpleNamespace as NS
import unittest
from test_tentacle_tiers import translate,Memory,ActorSnapshot
ROOT=Path(__file__).resolve().parents[1]
RAW=(ROOT/'Source/Scripts/MMEDungeonTrapEquipment.psc').read_text()
SOURCE=RAW.replace('Trace(target, "equip requested | awaiting readback | item=" + item)', 'pass').replace('Trace(target, "unequip pending | retained for restore | item=" + item)', 'pass').replace('Armor[] seen = new Armor[32]','Actor[] seen = Slots([None] * 32)').replace('Armor item =','Actor item =').replace('Form worn =','Actor worn =')
class Item:
 def __init__(self,mask=4,protected=''):self.mask=mask;self.protected=protected
 def __radd__(self,other):return other+"item"
 def GetSlotMask(self):return self.mask
class Actor:
 def __init__(self):self.inventory={};self.worn=set();self.loaded=True;self.dead=False;self.disabled=False;self.owner='trap';self.reject=False;self.removals=[]
 def wear(self,item,count=1):self.inventory[item]=count;self.worn.add(item);return item
 def GetItemCount(self,item):return self.inventory.get(item,0)
 def IsDead(self):return self.dead
 def IsDisabled(self):return self.disabled
 def Is3DLoaded(self):return self.loaded
 def GetWornForm(self,bit):return next((i for i in self.worn if i.mask & bit),None)
 def IsEquipped(self,item):return item in self.worn
 def UnequipItem(self,item,*args):self.worn.discard(item);self.removals.append(item)
 def EquipItem(self,item,*args):
  if not self.reject:self.worn.add(item)
 def EquipItemEx(self,item,*args):self.worn.add(item)
class Equipment(unittest.TestCase):
 def setUp(self):
  self.actor=Actor();self.store=Memory();self.enabled=1;self.epoch=7;self.alarms=[];self.external=False
  self.store.FormListClear=lambda a,k:self.store.lists.update({(a,k):[]})
  self.store.GetStringValue=self.store.GetFloatValue;self.store.SetStringValue=self.store.SetFloatValue
  self.store.UnsetStringValue=self.store.UnsetFloatValue;self.store.UnsetIntValue=self.store.UnsetFloatValue
  self.ns=dict(MMEDungeonTrapReactions=NS(EffectEnabled=lambda *_:bool(self.enabled)),Root=lambda:'E.',StorageUtil=self.store,Slots=ActorSnapshot,Math=NS(LogicalAnd=lambda a,b:a&b),Armor=NS(GetMaskForSlot=lambda slot:1<<(slot-30)),
   MMEAnimationSafety=NS(Owns=lambda a,o:a is not None and bool(o) and a.owner==o,GetOwner=lambda a:a.owner),
   MMEExtensionsNative=NS(GetMovementSlapSession=lambda:self.epoch),MMEAlertsController=NS(IsExtensionsEnabled=lambda:True),
   MMEOStimIntegration=NS(IsActorInScene=lambda a:self.external,IsActorInSexLab=lambda a:False),MMEArmorScript=NS(GetDungeonStripBlockReason=lambda a,i:i.protected),JsonUtil=NS(GetIntValue=lambda *a:self.enabled),
   StringUtil=NS(Find=lambda a,b:a.find(b)),Alarm=lambda *a:self.alarms.append(a))
  self.store.FormListHas=lambda a,k,v:v in self.store.lists.get((a,k),[])
  self.queued=[];self.ns["QueueRetry"]=lambda target:self.queued.append(target)
  for name,args in [('Current','target,owner'),('Strip','target,owner,kind=2'),('HasConflict','target,item'),('Restore','target,owner,reason="end"'),('Recover','')]:exec(translate(name,args,SOURCE),self.ns)
 def strip(self):return self.ns['Strip'](self.actor,'trap')
 def restore(self):self.ns['Restore'](self.actor,'trap')
 def test_safe_multislot_item_removed_once_and_restored_without_inventory_change(self):
  item=self.actor.wear(Item(12));self.assertEqual(1,self.strip());self.assertEqual([item],self.actor.removals)
  self.restore();self.assertIn(item,self.actor.worn);self.assertEqual(1,self.actor.inventory[item]);self.assertFalse(self.alarms)
 def test_protected_item_and_ambiguous_duplicates_stay_equipped(self):
  protected=self.actor.wear(Item(4,'DD'));duplicate=self.actor.wear(Item(8),2)
  self.assertEqual(0,self.strip());self.assertEqual({protected,duplicate},self.actor.worn)
 def test_delayed_outfit_change_still_restores(self):
  item=self.actor.wear(Item())
  self.actor.UnequipItem=lambda *_:None
  self.strip()
  self.actor.worn.remove(item)
  self.restore()
  self.assertIn(item,self.actor.worn)
 def test_later_equipped_item_wins_slot(self):
  old=self.actor.wear(Item());self.strip();new=self.actor.wear(Item());self.restore()
  self.assertEqual({new},self.actor.worn);self.assertNotIn(old,self.actor.worn)
 def test_later_duplicate_keeps_restore_pending_and_alarms(self):
  item=self.actor.wear(Item());self.strip();self.actor.inventory[item]=2;self.restore()
  self.assertNotIn(item,self.actor.worn);self.assertEqual(1,self.store.FormListCount(self.actor,'E.Removed'));self.assertTrue(self.alarms)
 def test_refused_equip_stays_pending(self):
  self.actor.wear(Item());self.strip();self.actor.reject=True;self.restore()
  self.assertEqual(1,self.store.FormListCount(self.actor,'E.Removed'));self.assertFalse(self.alarms)
  self.ns['Restore'](self.actor,'trap','load/disable recovery');self.assertFalse(self.alarms)
 def test_rejected_equip_schedules_followup_only_while_pending(self):
  piece=self.actor.wear(Item());self.strip();self.actor.reject=True
  self.restore()
  self.assertEqual(self.queued,[self.actor])
  self.ns['Restore'](self.actor,'trap','wardrobe retry')
  self.assertIn(piece,self.actor.worn)
  self.assertEqual(len(self.queued),1)
 def test_unloaded_actor_defers_then_load_recovery_restores(self):
  item=self.actor.wear(Item());self.strip();self.actor.loaded=False;self.restore();self.assertEqual(1,self.store.FormListCount(self.actor,'E.Removed'))
  self.actor.loaded=True;self.epoch=8;self.actor.owner='';self.ns['Recover']();self.assertIn(item,self.actor.worn)
 def test_saved_outfit_recovers_without_owner_string(self):
  pieces=[self.actor.wear(Item(mask)) for mask in (2,4,8)]
  self.strip();self.actor.owner=''
  self.store.UnsetStringValue(self.actor,'E.Owner')
  self.ns['Recover']()
  self.assertEqual(self.actor.worn,set(pieces))
 def test_newer_animation_owner_is_respected(self):
  item=self.actor.wear(Item());self.strip();self.actor.owner='other';self.restore();self.assertNotIn(item,self.actor.worn);self.assertEqual(1,self.store.FormListCount(self.actor,'E.Removed'))
 def test_death_closes_ledger_without_destroying_clothes(self):
  item=self.actor.wear(Item());self.strip();self.actor.dead=True;self.restore()
  self.assertEqual(1,self.actor.inventory[item]);self.assertEqual(0,self.store.FormListCount(self.actor,'E.Removed'));self.assertEqual(0,self.store.FormListCount(None,'E.Actors'))
 def test_other_framework_scene_defers_redress(self):
  item=self.actor.wear(Item());self.strip();self.external=True;self.restore();self.assertNotIn(item,self.actor.worn)
  self.external=False;self.actor.owner='';self.ns['Recover']();self.assertIn(item,self.actor.worn)
 def test_toggle_off_does_not_block_existing_restore(self):
  item=self.actor.wear(Item());self.strip();self.enabled=0;self.restore();self.assertIn(item,self.actor.worn)
 def test_framework_policy_is_shared_and_no_framework_scene_is_started(self):
  policy=(ROOT/'Source/Scripts/MMEArmorScript.psc').read_text().split('Function GetDungeonStripBlockReason(',1)[1]
  for word in ['GetMMEArmorProtectionReason','IsStripSafeByFramework','MMETimedArmorLock','0x000DB1','zad_']:self.assertIn(word,policy)
  self.assertNotIn('OActor.Undress',RAW);self.assertNotIn('RegisterForUpdate',RAW)
if __name__=='__main__':unittest.main()
