from pathlib import Path
from types import SimpleNamespace as NS
import unittest,sys
R=Path(__file__).resolve().parents[1];sys.path.insert(0,str(R/'tools'))
from test_tentacle_tiers import translate
S=(R/'Source/Scripts/MMELockProtection.psc').read_text()
class Tests(unittest.TestCase):
 def resolve(self,saved='',locked=True,result='ok|17',queue=1):
  values={'tag':saved};calls=[];alarms=[]
  storage=NS(GetStringValue=lambda *a:values['tag'],GetIntValue=lambda a,k,d:int(locked) if k.endswith('Locked') else 0,SetStringValue=lambda a,k,v:values.update(tag=v),SetIntValue=lambda *a:None)
  native=NS(QueueItemAttachment=lambda *a:calls.append(a) or queue,GetDwemerAttachmentResult=lambda *a:result)
  ns=dict(StorageUtil=storage,MMEExtensionsNative=native,Utility=NS(WaitMenuMode=lambda *a:None),StringUtil=NS(Find=lambda a,b:a.find(b),Substring=lambda a,n:a[n:]),MMELog=NS(MasterDiagnostic=lambda *a:None,Alarm=alarms.append))
  exec(translate('ResolveItemTag','target,item',S),ns)
  return ns['ResolveItemTag']('actor','armor'),values,calls,alarms
 def test_saved_serial_needs_no_native_request(self):
  tag,v,c,a=self.resolve(saved='42');self.assertEqual(tag,'42');self.assertEqual(c,[])
 def test_missing_saved_string_recovers_owned_serial(self):
  tag,v,c,a=self.resolve();self.assertEqual(tag,'17');self.assertEqual(v['tag'],'17');self.assertEqual(c[0][2],9);self.assertEqual(a,[])
 def test_unlocked_actor_cannot_adopt_owned_item(self):
  self.assertEqual(self.resolve(locked=False)[0],'');self.assertEqual(self.resolve(locked=False)[2],[])
 def test_other_copy_not_adopted(self):
  self.assertEqual(self.resolve(result='skip|no owned item lock')[0],'')
 def test_ambiguous_ownership_rejected_and_alarmed(self):
  tag,v,c,a=self.resolve(result='error|ambiguous owned item locks');self.assertEqual(tag,'');self.assertEqual(len(a),1)
 def test_queue_failure_rejected(self):self.assertEqual(self.resolve(queue=-1)[0],'')
 def test_native_load_recovers_locks(self):
  s=(R/'Source/Scripts/MMEAlertsController.psc').read_text().split('If reason == "load"',1)[1];self.assertIn('MMETimedArmorLock.RecoverAfterLoad()',s)
 def test_missing_exact_identity_stays_locked_and_alarms_once(self):
  calls=[];values={}
  def get(a,k,d=0):return 1 if k.endswith('ItemLock') else values.get(k,d)
  ns=dict(GetItemTag=lambda _:"",StorageUtil=NS(GetIntValue=get,SetIntValue=lambda a,k,v:values.update({k:v})),MMEExtensionsNative=NS(GetMovementSlapSession=lambda:7),Alarm=calls.append)
  src=(R/'Source/Scripts/MMETimedArmorLock.psc').read_text()
  exec(translate('ClearState','target',src),ns)
  ns['ClearState']('actor');ns['ClearState']('actor');self.assertEqual(len(calls),1)
 def test_failed_unlock_never_unequips_or_reports_success(self):
  ns=dict(IsLocked=lambda _:True,GetLockedArmor=lambda _:'armor',GetItemTag=lambda _:'17',ClearState=lambda _:None)
  src=(R/'Source/Scripts/MMETimedArmorLock.psc').read_text().replace('Armor targetArmor =','Actor targetArmor =')
  exec(translate('ReleaseInternal','target,source,showNotification',src),ns)
  self.assertFalse(ns['ReleaseInternal']('actor','test',False))
if __name__=='__main__':unittest.main()
