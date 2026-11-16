"""Execute the production legacy flush with isolated MME/JSON boundaries."""
from pathlib import Path
from types import SimpleNamespace as NS
import re,unittest
from test_tentacle_tiers import translate
R=Path(__file__).resolve().parents[1]
S=(R/'Source/Scripts/MMECustomArmorRegistry.psc').read_text(encoding='utf-8')
class Tests(unittest.TestCase):
 def setUp(self):
  self.root=['old robe'];self.typed=['old dress'];self.forms=['old form'];self.good=True;self.exists=True;self.save_ok=True;self.saves=0;self.alarms=[]
  self.current={'individual-upgrades':['unique item A','unique item B'],'locks':['lock A'],'milk-progress':[4,6],'dwemer_forms':['static compatibility']}
  self.milk=NS(MilkingEquipment=['robe'],BasicLivingArmor=['Empty'],ParasiteLivingArmor=['dress'])
  def purge():
   for name in ['MilkingEquipment','BasicLivingArmor','ParasiteLivingArmor']:setattr(self.milk,name,['Empty']*10)
  self.milk.Armor_Purge=purge
  def clear(*args):self.root.clear()
  def restore(file,path,values):self.root=list(values)
  def save(*args):self.saves+=1;return self.save_ok
  ns=dict(Quest=NS(GetQuest=lambda q:self.milk),GetConfigFile=lambda:'registry',GetDwemerArtisanKey=lambda:'legacy forms',LegacyFlushAlarm=lambda msg:self.alarms.append(msg),
    JsonUtil=NS(JsonExists=lambda f:self.exists,IsGood=lambda f:self.good,
     PathStringElements=lambda *a:list(self.root) if self.exists else [],StringListToArray=lambda *a:list(self.typed) if self.exists else [],
     ClearPath=clear,StringListClear=lambda *a:self.typed.clear(),Save=save,SetPathStringArray=restore,
     StringListAdd=lambda f,k,value,dup:self.typed.append(value)),
    StorageUtil=NS(FormListCount=lambda *a:len(self.forms),FormListClear=lambda *a:self.forms.clear()))
  src=re.sub(r'(?m)^\s*Trace\([^\n]*','',S).replace('(entries as Bool)','bool(entries)').replace('malformed; no','malformed, no').replace('failed; save','failed, save')
  for name,args in [('CountLegacyNames','entries'),('FlushLegacyArtisanArmor','')]:exec(translate(name,args,src),ns)
  self.run_flush=ns['FlushLegacyArtisanArmor']
 def test_clears_only_legacy_and_is_repeatable(self):
  before=repr(self.current);self.assertEqual(5,self.run_flush());self.assertEqual([],self.forms);self.assertEqual([],self.root);self.assertEqual([],self.typed)
  self.assertEqual(before,repr(self.current));self.assertEqual(0,self.run_flush());self.assertEqual(1,self.saves)
 def test_failed_json_save_rolls_back_cache_before_touching_save(self):
  self.save_ok=False;self.assertEqual(-1,self.run_flush());self.assertEqual(['old robe'],self.root);self.assertEqual(['old dress'],self.typed)
  self.assertEqual(['robe'],self.milk.MilkingEquipment);self.assertEqual(['old form'],self.forms);self.assertEqual(1,len(self.alarms))
 def test_malformed_json_fails_closed(self):
  self.good=False;self.assertEqual(-1,self.run_flush());self.assertEqual(['robe'],self.milk.MilkingEquipment);self.assertEqual(['old form'],self.forms);self.assertEqual(0,self.saves)
 def test_absent_cache_still_clears_legacy_save_lists(self):
  self.exists=False;self.assertEqual(3,self.run_flush());self.assertEqual(0,self.saves);self.assertEqual([],self.forms)
 def test_current_attachment_apis_are_outside_cleanup(self):
  body=S.split('Int Function FlushLegacyArtisanArmor(',1)[1].split('EndFunction',1)[0]
  for token in ['QueueDwemerAttachment','MMEItemAttachments.','RemoveItem','Unequip','MMETimedArmorLock','milk_forms','dwemer_forms']:
   self.assertNotIn(token,body)
if __name__=='__main__':unittest.main()
