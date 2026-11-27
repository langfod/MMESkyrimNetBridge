"""Execute production armor arbitration; do not approximate its weights."""
from pathlib import Path
from types import SimpleNamespace as NS
import sys,re,unittest
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
from test_tentacle_tiers import translate
SOURCE=(ROOT/'Source/Scripts/MMEArmorTrapPool.psc').read_text()
class Tests(unittest.TestCase):
 def dispatch(self,mask,pick,variants=1,player=False,eligible=True,regional=None):
  calls=[];bounds=[]
  def random(a,b):
   bounds.append((a,b));return pick if len(bounds)==1 else b
  class Item:pass
  source=re.sub(r'\bArmor(\[\])? ',lambda m:'Actor'+(m[1] or '')+' ',SOURCE)
  source=source.replace('new Actor[7]','[None] * 7')
  source='\n'.join(x for x in source.splitlines() if 'MMELog.' not in x)
  ns={'PreparationAlarm':lambda *a:None,'Enabled':lambda i,*_:bool(mask&(1<<i)), 'Pieces':lambda _: [Item() for _ in range(variants)]+[None],
   'Target':lambda _,i:'actor'+str(i) if eligible else None,
   'Game':NS(GetPlayer=lambda:'player'),'Utility':NS(RandomInt=random),
   'MMEChestTrapTargets':NS(IsEligible=lambda *_:eligible),
   'MMEChestAttachmentTrap':NS(RegisterTrapWearer=lambda _:None,Apply=lambda a,c,ch:calls.append(('attachment',c,a)) or True),
   'MMEChestArmorTrap':NS(EnsureCustomClassification=lambda *_:None,GetCatalogClass=lambda _:2,MarkTrapEquip=lambda *_:None),
   'MMETimedArmorLock':NS(TryLock=lambda *a:calls.append(('addon',a[0])) or True)}
  class Actor(str):
   def GetItemCount(self,_):return 1
  ns['Target']=lambda _,i:Actor('actor'+str(i)) if eligible else None
  ns['Game'].GetPlayer=lambda:Actor('player')
  for name,args in [('Prepare','center,dwemer,playerOnly=False,first=0,end=7'),('DispatchPrepared','center,identity,dwemer,prepared'),('Dispatch','center,identity,dwemer,playerOnly=False')]:
   exec(translate(name,args,source),ns)
  if regional is not None:
   dwemer,mora=regional
   ns['JsonUtil']=NS(GetIntValue=lambda _,key,default:default)
   ns['MMEChestArmorTrap'].IsMoraRegion=lambda _:mora
   return ns['Prepare']('center',dwemer,False,0,4),bounds
  return ns['Dispatch']('center','chest',False,player),calls,bounds
 def test_regional_preference_and_overlap(self):
  for region,options in [((True,False),[2]),((False,True),[3]),((True,True),[2,3]),((False,False),[0,1,2,3])]:
   for pick,winner in enumerate(options):
    prepared,bounds=self.dispatch(15,pick,regional=region)
    self.assertEqual(bounds,[(0,len(options)-1)])
    self.assertIsNotNone(prepared[winner])
 def test_every_enabled_subset_has_one_equal_ticket_per_outcome(self):
  for mask in range(1,128):
   enabled=[i for i in range(7) if mask&(1<<i)]
   for pick,winner in enumerate(enabled):
    ok,calls,bounds=self.dispatch(mask,pick)
    self.assertTrue(ok);self.assertEqual(bounds[0],(0,len(enabled)-1))
    self.assertEqual(len(calls),1)
    self.assertEqual(calls[0][0],'attachment' if winner>=4 else 'addon')
    if winner>=4:self.assertEqual(calls[0][1],winner-2)
 def test_trap_conversion_follows_confirmed_lock(self):
  body=SOURCE.split('Bool Function DispatchPrepared(',1)[1].split('EndFunction',1)[0]
  failure=body.split('If !MMETimedArmorLock.TryLock(',1)[1].split('EndIf',1)[0]
  self.assertIn('ClearTrapEquip',failure)
  self.assertIn('Return False',failure)
  self.assertGreater(body.index('RegisterTrapWearer(wearer)'),body.index(failure))
 def test_npc_equip_confirmation_uses_unpaused_time(self):
  lock=(ROOT/'Source/Scripts/MMETimedArmorLock.psc').read_text()
  confirm=lock.split('While !target.IsEquipped(targetArmor)',1)[1].split('EndWhile',1)[0]
  self.assertIn('Utility.Wait(0.25)',confirm)
  self.assertNotIn('WaitMenuMode',confirm)
  self.assertIn('GetLockedArmor(target) != targetArmor',confirm)
  self.assertIn('GetMovementSlapSession()',confirm)
 def test_cosmetic_count_does_not_change_outcome_weight(self):
  for count in (1,3,20):
   _,_,bounds=self.dispatch(127,0,count)
   self.assertEqual(bounds,[(0,6),(0,count-1)])
 def test_no_valid_target_never_rolls(self):
  ok,calls,bounds=self.dispatch(127,0,eligible=False)
  self.assertFalse(ok);self.assertEqual(calls,[]);self.assertEqual(bounds,[])
 def test_first_bonus_keeps_player_target(self):
  _,calls,_=self.dispatch(1<<4,0,player=True)
  self.assertEqual(calls,[('attachment',2,'player')])
if __name__=='__main__':unittest.main()
