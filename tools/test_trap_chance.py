"""Execute actual Papyrus chance, logging, preparation and admission paths.
No Skyrim runtime claim: engine calls are explicit test doubles.
"""
from pathlib import Path
from types import SimpleNamespace as NS
import ast, itertools, re, subprocess, unittest
from test_tentacle_tiers import translate, Memory
ROOT=Path(__file__).resolve().parents[1]
CHANCE=(ROOT/'Source/Scripts/MMETrapChance.psc').read_text()
ARMOR=(ROOT/'Source/Scripts/MMEArmorTrapPool.psc').read_text()
LOG=(ROOT/'Source/Scripts/MMELog.psc').read_text()

def papyrus_add(a,b):
    return str(a)+str(b) if isinstance(a,str) or isinstance(b,str) else a+b
class Adds(ast.NodeTransformer):
    def visit_BinOp(self,node):
        self.generic_visit(node)
        if isinstance(node.op,ast.Add):
            return ast.copy_location(ast.Call(ast.Name('papyrus_add',ast.Load()),[node.left,node.right],[]),node)
        return node

def load(ns,name,args,source):
    source=re.sub(r'new (?:Actor|Armor)\[(\d+)\]',r'[None] * \1',source)
    source=re.sub(r'(?m)^(\s*)Armor(\[\])? ',r'\1Actor\2 ',source)
    tree=Adds().visit(ast.parse(translate(name,args,source)))
    ns['papyrus_add']=papyrus_add
    exec(compile(ast.fix_missing_locations(tree),'<production '+name+'>','exec'),ns)

class ChanceHarness:
    def __init__(self,maid=True,current=5.,maximum=10.,strength=100,draw=14.,master=1):
        self.settings={'trapMilkFullnessBonusPercent':strength,'enablePapyrusTrace':master}
        self.store=Memory();self.logs=[];self.draws=[];self.repairs=[];self.maid=maid
        if current is not None:self.store.SetFloatValue('victim','MME.MilkMaid.MilkCount',current)
        if maximum is not None:self.store.SetFloatValue('victim','MME.MilkMaid.MilkMaximum',maximum)
        self.store.HasFloatValue=lambda a,k:(a,k) in self.store.values
        self.store.UnsetIntValue=self.store.UnsetFloatValue
        def repair(a):self.repairs.append(a);return 10.
        def random(a,b):self.draws.append((a,b));return draw
        self.ns={'JsonUtil':NS(GetIntValue=lambda f,k,d=0:self.settings.get(k,d)),
            'StorageUtil':self.store,'Quest':NS(GetQuest=lambda _:object()),
            'MMEArmorScript':NS(IsValidMilkMaid=lambda a,q:self.maid),
            'MME_Storage':NS(getMilkMaximum=repair),'Utility':NS(RandomFloat=random),
            'Debug':NS(Trace=lambda msg,severity=0:self.logs.append((msg,severity)))}
        for name,args in [('GetSettingsFile',''),('MasterDiagnostic','reportText,severity=0'),('Alarm','reportText,severity=2')]:load(self.ns,name,args,LOG)
        self.ns['MMELog']=NS(MasterDiagnostic=self.ns['MasterDiagnostic'],Alarm=self.ns['Alarm'])
        for name,args in [('Scale','baseChance,current,maximum,strength'),('Roll','baseChance,victim,route,chest,bypass=False')]:load(self.ns,name,args,CHANCE)
    def roll(self,base=10.,victim='victim',bypass=False):return self.ns['Roll'](base,victim,'test route','test chest',bypass)

class Calculation(unittest.TestCase):
    def test_production_matrix(self):
        f=ChanceHarness().ns['Scale']
        for base,full,strength in itertools.product([0,10,60,100],[0,.25,.5,1,1.5],[0,5,50,100]):
            self.assertAlmostEqual(f(base,full*10,10,strength),min(100,base*(1+min(full,1)*strength/100)))
    def test_slider_extremes_and_invalid_data_keep_bounded_base(self):
        f=ChanceHarness().ns['Scale']
        for cur,maxi in [(-1,10),(1,0),(1,-1)]:self.assertEqual(f(10,cur,maxi,100),10)
        self.assertEqual(f(-10,5,10,100),0);self.assertEqual(f(200,5,10,100),100)
        self.assertEqual(f(10,5,10,-1),10);self.assertEqual(f(10,5,10,200),15)
    def test_fullness_and_strength_have_real_probability_effect(self):
        for current,strength,want in [(0,100,False),(5,100,True),(10,100,True),(10,0,False),(10,50,True)]:
            self.assertEqual(ChanceHarness(current=current,strength=strength).roll(),want)
    def test_fractional_chance_not_rounded(self):
        h=ChanceHarness(current=5,strength=5,draw=10.2)
        self.assertTrue(h.roll());self.assertIn('final=10.25',h.logs[0][0])
    def test_nonmaid_never_gets_bonus_or_alarm(self):
        h=ChanceHarness(maid=False,current=10);self.assertFalse(h.roll());self.assertFalse(h.repairs)
        self.assertEqual(len(h.logs),1);self.assertIn('maid=False',h.logs[0][0])
    def test_missing_victim_keeps_base(self):
        h=ChanceHarness();self.assertFalse(h.roll(victim=None));self.assertFalse(h.repairs)
    def test_zero_and_guarantee_endpoints_need_no_random_draw(self):
        for base,want in [(0,False),(100,True)]:
            h=ChanceHarness(draw=100);self.assertEqual(h.roll(base),want);self.assertEqual(h.draws,[])
        h=ChanceHarness(draw=100);self.assertTrue(h.roll(0,bypass=True));self.assertEqual(h.draws,[])
    def test_missing_capacity_repaired_only_for_maids_when_enabled(self):
        h=ChanceHarness(maximum=None);self.assertTrue(h.roll());self.assertEqual(h.repairs,['victim'])
        h=ChanceHarness(maximum=None,strength=0);self.assertFalse(h.roll());self.assertEqual(h.repairs,[])
    def test_invalid_capacity_alarms_once_even_master_off_and_recovers(self):
        h=ChanceHarness(maximum=0,master=0)
        for _ in range(3):self.assertFalse(h.roll())
        self.assertEqual(len(h.logs),1);self.assertEqual(h.logs[0][1],2);self.assertIn('using base chance',h.logs[0][0])
        h.store.SetFloatValue('victim','MME.MilkMaid.MilkMaximum',10);self.assertTrue(h.roll());self.assertEqual(len(h.logs),1)
        h.store.SetFloatValue('victim','MME.MilkMaid.MilkMaximum',0);h.roll();self.assertEqual(len(h.logs),2)
    def test_master_logging_controls_all_normal_footprints_without_verbose(self):
        h=ChanceHarness(master=0);self.assertTrue(h.roll());self.assertEqual(h.logs,[])
        h.settings['enablePapyrusTrace']=1;self.assertTrue(h.roll());self.assertEqual(len(h.logs),1)
        text=h.logs[0][0]
        for bit in ['actor=victim','route=test route','chest=test chest','milk=5.0/10.0','strength=100','base=10.0','final=15.0','roll=14.0','result=True']:self.assertIn(bit,text)
        h.settings['enablePapyrusTrace']=0;h.roll();self.assertEqual(len(h.logs),1)
    def test_no_background_updates_or_raw_debug_traces(self):
        self.assertNotRegex(CHANCE,r'Debug\.Trace|RegisterFor|Utility\.Wait|GetNumRefs')

class ArmorPreparation(unittest.TestCase):
    def harness(self):
        applied=[];scans=[];eligible={'value':True};victims=['other','fullmaid'];selection=[1]
        ns={'PreparationAlarm':lambda *a:None,'Enabled':lambda i,*a:i in (4,6),'Target':lambda center,i:scans.append(i) or victims[0 if i==4 else 1],
            'Game':NS(GetPlayer=lambda:'player'),'Utility':NS(RandomInt=lambda a,b:selection[0]),
            'MMELog':NS(MasterDiagnostic=lambda *_:None,Alarm=lambda *_:None),
            'MMEChestTrapTargets':NS(IsEligible=lambda *a:eligible['value']),
            'MMEChestAttachmentTrap':NS(Apply=lambda actor,kind,chest:applied.append((actor,kind,chest)) or True)}
        for name,args in [('Prepare','center,dwemer,playerOnly=False,first=0,end=7'),('PreparedActor','prepared'),('DispatchPrepared','center,identity,dwemer,prepared')]:load(ns,name,args,ARMOR)
        return ns,applied,scans,eligible,victims,selection
    def test_selected_victim_retained_without_second_scan(self):
        n,applied,scans,e,v,sel=self.harness();prepared=n['Prepare']('opener',False)
        self.assertEqual(n['PreparedActor'](prepared),'fullmaid');self.assertEqual(scans,[4,6])
        v[1]='replacement';self.assertTrue(n['DispatchPrepared']('opener','chest',False,prepared))
        self.assertEqual(applied,[('fullmaid',4,'chest')]);self.assertEqual(scans,[4,6])
    def test_changed_eligibility_does_not_retarget(self):
        n,a,scans,e,*_=self.harness();p=n['Prepare']('opener',False);e['value']=False
        self.assertFalse(n['DispatchPrepared']('opener','chest',False,p));self.assertEqual(a,[])
    def test_malformed_or_multiple_prepared_targets_fail(self):
        n,a,*_=self.harness()
        for p in [[],[None]*7,['one','two']+[None]*5]:self.assertFalse(n['DispatchPrepared']('opener','chest',False,p))
        self.assertEqual(a,[])
    def test_broken_preparation_alarm_is_deduplicated_per_session(self):
        store=Memory();logs=[];epoch=[3]
        ns={'StorageUtil':store,'MMELog':NS(Alarm=logs.append),'MMEExtensionsNative':NS(GetMovementSlapSession=lambda:epoch[0])}
        load(ns,'PreparationAlarm','reason,identity',ARMOR)
        ns['PreparationAlarm']('broken','chest');ns['PreparationAlarm']('broken','chest')
        self.assertEqual(len(logs),1);epoch[0]=4;ns['PreparationAlarm']('broken','chest');self.assertEqual(len(logs),2)
    def test_first_bonus_stays_player_only(self):
        n,a,scans,*_=self.harness();p=n['Prepare']('opener',False,True)
        self.assertEqual(n['PreparedActor'](p),'player');self.assertEqual(scans,[])

class Wiring(unittest.TestCase):
    def test_pool_admission_uses_actual_prepared_actor_and_one_roll(self):
        from test_chest_event_pool import Harness
        for category in range(4):
            h=Harness(index=category);seen=[]
            h.ns['MMETrapChance'].Roll=lambda base,victim,route,chest,bonus:seen.append(victim) or True
            if category==0:
                h.ns['MMEArmorTrapPool'].PreparedActor=lambda _: 'actual wearer'
                h.ns['MMEArmorTrapPool'].DispatchPrepared=lambda *a:seen.append('dispatch') or True
            h.run();self.assertEqual(seen,['actual wearer','dispatch'] if category==0 else ['ally'])
    def test_real_pool_and_real_roll_use_victim_fullness(self):
        from test_chest_event_pool import Harness
        for maid,current,want in [(True,5,False),(True,10,True),(False,10,False)]:
            h=Harness();chance=ChanceHarness(maid=maid,current=current,draw=18)
            h.ns['MMEArmorTrapPool'].PreparedActor=lambda _: 'victim'
            h.ns['MMETrapChance'].Roll=chance.ns['Roll']
            h.run();self.assertEqual(h.selected,[0] if want else [])
            self.assertIn('actor=victim',chance.logs[0][0])
    def test_no_prepared_victim_does_not_consume_chest_or_roll(self):
        from test_chest_event_pool import Harness
        h=Harness(mask=1);h.ns['MMEArmorTrapPool'].PreparedActor=lambda _:None
        h.run();self.assertEqual(h.rolls,0);self.assertEqual(h.selected,[])
        self.assertEqual(h.store.GetIntValue('chest','MMEExtensions.ChestPool.Resolved'),0)
    def test_rejected_pool_roll_never_dispatches(self):
        from test_chest_event_pool import Harness
        h=Harness();h.ns['MMETrapChance'].Roll=lambda *a:False;h.run();self.assertEqual(h.selected,[])
        self.assertEqual(h.store.GetIntValue('chest','MMEExtensions.ChestPool.Resolved'),1)
    def test_boss_handoffs_skip_second_bonus(self):
        for filename,victim in [('MMEDungeonChestConversion','conversionTarget'),('MMEChestMilkTrap','drinker')]:
            s=(ROOT/f'Source/Scripts/{filename}.psc').read_text()
            self.assertRegex(s,r'If !poolSelected && !MMETrapChance.Roll\(chance, '+victim)
            self.assertLess(s.index('Actor '+victim+' ='),s.index('MMETrapChance.Roll('))
        s=(ROOT/'Source/Scripts/MMEChestArmorTrap.psc').read_text()
        self.assertEqual(s.count('MMETrapChance.Roll('),3)
        for prefix in ['mora','ruin','general']:self.assertIn('If !poolSelected\n            '+prefix+'Passed = MMETrapChance.Roll',s)
    def test_mimic_keeps_its_independent_roll(self):
        placement=(ROOT/'Source/Scripts/MMEMimicPlacement.psc').read_text()
        sequence=(ROOT/'Source/Scripts/MMEDungeonSurprise.psc').read_text()
        self.assertIn('"dungeonMimicChance", 50',placement)
        self.assertNotIn('MMETrapChance.Roll(',placement)
        self.assertNotIn('MMETrapChance.Roll(',sequence)
    def test_slider_accept_clamps_and_reset_is_explicit(self):
        mcm=(ROOT/'Source/Scripts/MMEAlertsMCM.psc').read_text()
        state=mcm.split('State TrapFullnessBonus\n')[1].split('EndState')[0]
        # Treat event bodies as functions; execute their actual storage/display calls.
        state=re.sub(r'Event (\w+)\(([^)]*)\)',r'Function \1(\2)',state).replace('EndEvent','EndFunction')
        saved={};display=[]
        ns={'SettingsFile':'settings','JsonUtil':NS(SetIntValue=lambda f,k,v:saved.update({k:v})),'SetSliderOptionValueST':lambda *a:display.append(a)}
        load(ns,'OnSliderAcceptST','value',state);load(ns,'OnDefaultST','',state)
        for value,want in [(-5,0),(0,0),(5,5),(50,50),(100,100),(105,100)]:
            ns['OnSliderAcceptST'](value);self.assertEqual(saved['trapMilkFullnessBonusPercent'],want)
        ns['OnDefaultST']();self.assertEqual(saved['trapMilkFullnessBonusPercent'],100)
    def test_slider_and_package_contract(self):
        s=(ROOT/'Source/Scripts/MMEAlertsMCM.psc').read_text();state=s.split('State TrapFullnessBonus\n')[1].split('EndState')[0]
        for part in ['SetSliderDialogDefaultValue(100.0)','SetSliderDialogRange(0.0, 100.0)','SetSliderDialogInterval(5.0)','Mimics are unchanged']:self.assertIn(part,state)
        self.assertIn('If !JsonUtil.HasIntValue(SettingsFile, "trapMilkFullnessBonusPercent")',s)
        self.assertIn('$scriptNames += "MMEChestEventPool", "MMETrapChance"',(ROOT/'build-package.ps1').read_text())

if __name__=='__main__':unittest.main()
