"""Run actual trap commit code with controlled inventory/registration failures."""
from pathlib import Path
from types import SimpleNamespace as NS
import unittest,sys,re
R=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(R/'tools'))
from test_tentacle_tiers import translate
SOURCE=(R/'Source/Scripts/MMEChestAttachmentTrap.psc').read_text()
class Tests(unittest.TestCase):
 def run_case(self,capacity=True,conversion=True,install=True,lock=True,maid=False,excluded=False,rollback=True):
  calls=[];current=[maid]
  class Actor:
   def GetWornForm(self,_):return 'armor'
  actor=Actor()
  def assign(_):calls.append('convert');current[0]=True
  ns={'MME_Storage':NS(getMaidLevel=lambda _:6), 'StringUtil':NS(Find=lambda a,b:a.find(b)), 'IsEligible':lambda _:True,'MMEExtensionsNative':NS(GetMovementSlapSession=lambda:1),
   'Armor':NS(GetMaskForSlot=lambda _:4),
   'MMEItemAttachments':NS(Capture=lambda *_:'identity',Request=lambda *_:'ok|installed' if install else 'skip|changed',Remove=lambda *_:calls.append('rollback') or rollback),
   'MMETimedArmorLock':NS(TryLockItem=lambda *_:lock,GetItemTag=lambda _:'serial'),
   'Quest':NS(GetQuest=lambda _:NS(PlayerCantBeMilkmaid=excluded,AssignSlotMaid=assign)),
   'MMEExtensionsAPI':NS(IsMilkMaid=lambda _:current[0]),
   'JsonUtil':NS(GetIntValue=lambda *_:int(conversion)),
   'MMEChestEventPool':NS(HasCapacity=lambda _:capacity),
   'Game':NS(GetPlayer=lambda:actor),
   'MMECustomArmorRegistry':NS(HandleCustomArmorEquipped=lambda *_:calls.append('milk-effects')),
   'Present':lambda a,c,m:calls.append(('present',m)),
   'Alarm':lambda *a:calls.append('alarm')}
  s='\n'.join(x for x in SOURCE.splitlines() if 'MMELog.' not in x)
  s=re.sub(r'\bArmor item =','Actor item =',s)
  exec(translate('RegisterTrapWearer','target',s),ns)
  exec(translate('Apply','target,armorClass,chestIdentity',s),ns)
  return ns['Apply'](actor,2,'chest'),calls
 def test_capacity_full_keeps_presentation_without_registration(self):
  ok,calls=self.run_case(capacity=False)
  self.assertTrue(ok);self.assertEqual(calls,[('present',False)])
 def test_disabled_conversion_does_not_call_equip_conversion(self):
  ok,calls=self.run_case(conversion=False)
  self.assertTrue(ok);self.assertEqual(calls,[('present',False)])
 def test_player_exclusion_preserved(self):
  self.assertEqual(self.run_case(excluded=True),(True,[('present',False)]))
 def test_existing_maid_no_new_registration(self):
  self.assertEqual(self.run_case(maid=True),(True,['milk-effects',('present',True)]))
 def test_success_registers_before_milk_effects(self):
  self.assertEqual(self.run_case(),(True,['convert','milk-effects',('present',True)]))
 def test_failed_install_never_converts_or_presents(self):
  self.assertEqual(self.run_case(install=False),(False,[]))
 def test_failed_lock_rolls_back_before_any_conversion(self):
  self.assertEqual(self.run_case(lock=False),(False,['rollback']))
 def test_failed_rollback_alarms(self):
  self.assertEqual(self.run_case(lock=False,rollback=False),(False,['rollback','alarm']))
if __name__=='__main__':unittest.main()
