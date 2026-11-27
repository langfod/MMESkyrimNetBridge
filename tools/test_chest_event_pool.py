"""Execute production arbitration and identity parsing with mocked engine services."""
from pathlib import Path
from types import SimpleNamespace as NS
import ctypes,re,unittest
from test_tentacle_tiers import translate,Memory

ROOT=Path(__file__).resolve().parents[1]
SOURCE=(ROOT/'Source/Scripts/MMEChestEventPool.psc').read_text()

class Harness:
 def __init__(self,mask=15,roll=1,index=0,success=True):
  self.settings={'enableChestPoolFirstBonus':0,'enableDungeonMimic':0}
  self.settings.update(dict(zip(['enableChestArmorTrap','enableMilkMaidCurseTrap','enableChestMilkTrap','enableDungeonWorm'],[int(bool(mask&(1<<i))) for i in range(4)])))
  self.store=Memory();self.selected=[];self.rolls=0;self.mask=mask;self.roll=roll;self.index=index;self.now=100.;self.day=1.;self.success=success
  self.store.GetFormValue=lambda actor,key,default=None:self.store.values.get((actor,key),default)
  def random(a,b):
   return a+self.index
  def outcome(n,*args):self.selected.append(n);return self.success
  def chance(*args):
   self.rolls+=1
   return args[-1] or self.roll <= self.settings.get('chestEventPoolChance',10)
  self.ns={'StorageUtil':self.store,'JsonUtil':NS(GetIntValue=lambda f,k,d=0:self.settings.get(k,d),GetFloatValue=lambda f,k,d=0:self.settings.get(k,d)),
   'MMEAlertsController':NS(IsExtensionsEnabled=lambda:True),'ResolveChest':lambda x:x,'Trace':lambda x:None,
   'Utility':NS(GetCurrentRealTime=lambda:self.now,GetCurrentGameTime=lambda:self.day,RandomInt=random),
   'Game':NS(GetPlayer=lambda:'player'),'MMEExtensionsAPI':NS(IsMilkMaid=lambda _:False),'MMEExtensionsNative':NS(GetMovementSlapSession=lambda:1),
   'WormChestAllowed':lambda _:True,'IsTestChest':lambda _:False,'ResourcesAvailable':lambda:True,'MixWeights':lambda:[1,1,1,1,0], 'ArmorAvailable':lambda *a:True,'HasCapacity':lambda _:True,
   'MMEChestTrapTargets':NS(SelectTarget=lambda *a:'ally',IsEligible=lambda *a:True),
   'MMEChestArmorTrap':NS(HandlePoolActivation=lambda *a:outcome(0,*a)),
   'MMEDungeonChestConversion':NS(HandlePoolActivation=lambda *a:outcome(1,*a)),
   'MMEChestMilkTrap':NS(SelectExoticMilk=lambda:object(),HandlePoolActivation=lambda *a:outcome(2,*a)),
   'MMEArmorTrapPool':NS(Available=lambda *a:True,Prepare=lambda *a:['player' if a[2] else 'ally']+[None]*6,PreparedActor=lambda a:a[0],DispatchPrepared=lambda *a:outcome(0,*a)),
   'MMETrapChance':NS(Roll=chance),
   'StartCreature':lambda *a:outcome(3,*a),'MMELog':NS(Alarm=lambda _:None)}
  source=SOURCE.replace('ObjectReference chest','Actor chest').replace('new Actor[5]','new Int[5]').replace('new Actor[7]','new Int[7]')
  exec(translate('ChestEnabled',"boss,settings='/MMEAlerts/Settings'",SOURCE),self.ns)
  exec(translate('HandleActivation','opener,identity,dwemer,boss=False',source),self.ns)
 def run(self,chest='chest'):self.ns['HandleActivation']('player',chest,False)

class PoolBehavior(unittest.TestCase):
 def test_every_eligibility_subset_uses_category_indices(self):
  for mask in range(1,16):
   eligible=[i for i in range(4) if mask&(1<<i)]
   for index,expected in enumerate(eligible):
    h=Harness(mask,index=index);h.run();self.assertEqual(h.selected,[expected],(mask,index))
 def test_failed_roll_consumes_chest(self):
  h=Harness(roll=100);h.run();h.now+=31;h.run();self.assertEqual(h.selected,[]);self.assertEqual(h.rolls,1)
 def test_execution_failure_does_not_fall_through_or_consume(self):
  h=Harness(success=False);h.run();self.assertEqual(h.selected,[0]);self.assertEqual(h.store.GetIntValue('chest','MMEExtensions.ChestPool.Resolved'),0)
 def test_success_once_and_shared_cooldown(self):
  h=Harness();h.run();h.now+=31;h.run('other');self.assertEqual(h.selected,[0]);self.assertEqual(h.store.GetIntValue('other','MMEExtensions.ChestPool.Resolved'),0)
 def test_disabled_preserves_opportunity(self):
  h=Harness();h.settings['enableChestEventPool']=0;h.run();self.assertEqual(h.rolls,0);self.assertEqual(h.store.values,{})
 def test_no_candidates_preserves_opportunity(self):
  h=Harness(0);h.run();self.assertEqual(h.rolls,0);self.assertEqual(h.store.GetIntValue('chest','MMEExtensions.ChestPool.Resolved'),0)
 def test_pending_blocks_a_different_chest(self):
  h=Harness();h.store.SetFloatValue(None,'MMEExtensions.ChestPool.Pending',h.now);h.run();self.assertEqual(h.selected,[]);self.assertEqual(h.rolls,0)
 def test_active_prop_blocks_even_with_zero_cooldown(self):
  h=Harness();h.settings['chestArmorTrapCooldownHours']=0;h.store.SetFloatValue(None,'MMEExtensions.DungeonSurprise.Active','prop');h.run();self.assertEqual(h.rolls,0)
 def test_full_registry_excludes_curse(self):
  h=Harness(mask=2);h.ns['HasCapacity']=lambda _:False;h.run();self.assertEqual(h.selected,[]);self.assertEqual(h.rolls,0)
 def test_first_bonus_bypasses_chance_once(self):
  h=Harness(roll=100,index=3);h.settings['enableChestPoolFirstBonus']=1;h.run();self.assertEqual(h.selected,[3]);self.assertEqual(h.store.GetIntValue('player','MMEExtensions.ChestPool.FirstUsed'),1)
 def test_failed_bonus_not_consumed(self):
  h=Harness(roll=100,success=False);h.settings['enableChestPoolFirstBonus']=1;h.run();self.assertEqual(h.store.GetIntValue('player','MMEExtensions.ChestPool.FirstUsed'),0)
 def test_legacy_resolved_preserved(self):
  h=Harness();h.store.SetIntValue(None,'MMEExtensions.DungeonChest.Resolved.chest',1);h.run();self.assertEqual(h.rolls,0);self.assertEqual(h.store.GetIntValue('chest','MMEExtensions.ChestPool.Resolved'),1)
 def test_eligibility_changed_before_handoff(self):
  h=Harness(mask=2);h.ns['MMEChestTrapTargets'].IsEligible=lambda *a:False;h.run();self.assertEqual(h.selected,[])
 def test_stale_owner_cannot_commit_or_clear_new_reservation(self):
  h=Harness()
  def replace_owner(*args):
   h.store.AdjustIntValue(None,'MMEExtensions.ChestPool.Token',1)
   return 1
  h.ns['MMEArmorTrapPool'].DispatchPrepared=replace_owner
  h.run();self.assertEqual(h.store.GetIntValue('chest','MMEExtensions.ChestPool.Resolved'),0);self.assertEqual(h.store.GetFloatValue(None,'MMEExtensions.ChestPool.Pending'),h.now)
 def test_boss_extras_share_target_and_stop_after_success(self):
  for first, passes, safe, expected, expected_rolls in [
    (3, {3,4}, True, 3, [3]), (4, {3,4}, True, 4, [4]),
    (3, {4}, True, 4, [3,4]), (3, {3,4}, False, 4, [4]),
    (4, set(), True, None, [4,3])]:
   h=Harness(); calls=[]; rolls=[]
   h.ns.update(BossChance=lambda category: 10, WormChestAllowed=lambda chest:safe,
               PapyrusUtil=NS(ClampFloat=lambda x,low,high:max(low,min(high,x))))
   h.ns["Utility"].RandomInt=lambda low,high:first
   def roll(chance,actor,route,chest):
    self.assertEqual(actor,"ally"); category=3 if route=="boss worm" else 4
    rolls.append(category);return category in passes
   h.ns["MMETrapChance"].Roll=roll
   h.ns["StartCreature"]=lambda chest,actor,kind:calls.append((3,actor)) or True
   h.ns["MMEArmorTrapPool"].DispatchPrepared=lambda center,chest,region,prepared:calls.append((4,prepared[0])) or True
   source=SOURCE.replace("ObjectReference chest", "Actor chest").replace("Actor[] prepared\n", "Actor[] prepared = None\n")
   exec(translate("TryBossExtras","opener,identity,dwemer,results",source),h.ns)
   results=["not reached"]*5
   self.assertEqual(h.ns["TryBossExtras"]("player","chest",False,results),expected is not None)
   self.assertEqual(rolls,expected_rolls)
   self.assertEqual(calls,[] if expected is None else [(expected,"ally")])
   self.assertFalse(h.ns["TryBossExtras"]("player","chest",False,results))
   self.assertEqual(rolls,expected_rolls)

 def test_boss_uses_shared_mix_even_with_normal_disabled(self):
  h=Harness(mask=2);h.settings.update(enableNormalChestTraps=0,enableBossChestTraps=1)
  h.ns['HandleActivation']('player','boss',True,True)
  self.assertEqual(h.selected,[1]);self.assertEqual(h.rolls,1)
  controller=(ROOT/'Source/Scripts/MMEAlertsController.psc').read_text().split('Event OnDungeonBossChestActivated(',1)[1].split('EndEvent',1)[0]
  self.assertIn('HandleActivation(targetActor, chestIdentity, inDwemerRuin, True)',controller)
  self.assertIn('ReportBossCandidates',controller)
 def test_paired_trap_keeps_inventory_and_original_container_untouched(self):
  s=(ROOT/'Source/Scripts/MMEDungeonSurprise.psc').read_text()
  self.assertNotRegex(s,r'(?i)DamageActor|Kill\(|RemoveItem|Unequip|ClearPackageOverride')
  self.assertIn('Deadline = HoldStarted + 10.0',s)
  self.assertIn('UnregisterForKey(EscapeKey)',s)
  self.assertIn('MMEAnimationSafety.Release(Subject, Owner)',s)

class WeightedMix(unittest.TestCase):
 def test_all_five_shares_dispatch_exactly_once(self):
  counts=[0]*5
  for ticket in range(100):
   h=Harness(index=ticket)
   h.ns['MixWeights']=lambda:[10,20,15,25,30]
   armor=h.ns['MMEArmorTrapPool']
   armor.Prepare=lambda center,dwemer,bonus,first,end:[first]
   armor.PreparedActor=lambda prepared:'ally'
   armor.DispatchPrepared=lambda center,identity,dwemer,p:h.selected.append(p[0]) or True
   h.run()
   self.assertEqual(h.rolls,1)
   counts[h.selected[0]]+=1
  self.assertEqual(counts,[10,20,15,25,30])

 def test_disabled_category_keeps_preference(self):
  weights=[10,20,15,25,30]
  ns={'MixWeights':lambda:weights,'JsonUtil':NS(IntListCopy=lambda *a:True,Save=lambda *a:True)}
  code=translate('SetMixShare','category,value,enabled',SOURCE.replace('Int next\n','Int next = 0\n'))
  exec(code.replace(' / ',' // '),ns)
  show=translate('DisplayMix','weights,enabled',SOURCE).replace(' / ',' // ')
  exec(show,ns)
  enabled=[False,True,True,True,True]
  ns['SetMixShare'](3,60,enabled)
  self.assertEqual(weights[0],10)
  display=ns['DisplayMix'](weights,enabled)
  self.assertEqual((display[0],display[3],sum(display)),(0,60,100))
  ns['SetMixShare'](2,0,enabled)
  ns['SetMixShare'](3,50,enabled)
  self.assertEqual(weights[2],0)

class Identity(unittest.TestCase):
 def test_runtime_id_parsing(self):
  ns={'StringUtil':NS(Find=lambda a,b:a.find(b),GetLength=len,GetNthChar=lambda s,i:s[i]),'Math':NS(LeftShift=lambda v,n:ctypes.c_int32(v<<n).value,RightShift=lambda v,n:(v&0xffffffff)>>n),'Game':NS(GetFormEx=lambda v:v&0xffffffff)}
  source=SOURCE.replace('ObjectReference','Actor')
  exec(translate('ResolveChest','identity',source),ns)
  f=ns['ResolveChest']
  for text,value in [('Skyrim.esm:000C89C5',0xc89c5),('Skyrim.esm:000c89c5',0xc89c5),('Other.esp:FE123ABC',0xfe123abc)]:self.assertEqual(f(text),value)
  for text in ['bad','Skyrim.esm:123','Skyrim.esm:ZZZZZZZZ','Skyrim.esm:FF123456']:self.assertIsNone(f(text))

if __name__=='__main__':unittest.main()
