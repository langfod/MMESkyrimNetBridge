"""Execute production name/region/selection logic with mocked engine boundaries."""
from pathlib import Path
from types import SimpleNamespace as NS
import json,re,unittest
from test_tentacle_tiers import translate,Memory
ROOT=Path(__file__).resolve().parents[1]
TRAP=(ROOT/'Source/Scripts/MMEChestArmorTrap.psc').read_text()
ARMOR=(ROOT/'Source/Scripts/MMEArmorNames.psc').read_text()

class MoraTests(unittest.TestCase):
    def test_exact_chests_and_accessory_rejection(self):
        ns={};exec(translate('IsMoraChestName','armorName',ARMOR),ns)
        for name in ["C5Kev's Herme Mora Cuirass Bikini", "C5Kev's Herme Mora Cuirass 1-Pc"]:
            self.assertTrue(ns['IsMoraChestName'](name))
        for name in ['',"C5Kev's Herme Mora Boob Cups","C5Kev's Herme Mora Nano-Kini Bra","C5Kev's Herme Mora Back Tentacles"]:
            self.assertFalse(ns['IsMoraChestName'](name))

    def test_root_child_exterior_and_mainland(self):
        child=object(); island=object()
        sol=NS(IsChild=lambda loc:loc is child);apoc=NS(IsChild=lambda loc:False)
        ns={'Game':NS(GetModByName=lambda _:4,GetFormFromFile=lambda local,_:{0x16e2a:sol,0x16e2b:apoc,0x800:island}[local])}
        source=re.sub(r'(?m)^(\s*)(Location|WorldSpace) ',r'\1',TRAP).replace(' as Location','').replace(' as WorldSpace','')
        exec(translate('IsMoraRegion','opener',source),ns)
        for loc,world,expected in [(sol,None,True),(apoc,None,True),(child,None,True),(None,island,True),(None,None,False),(object(),None,False)]:
            actor=NS(GetCurrentLocation=lambda:loc,GetWorldSpace=lambda:world)
            self.assertEqual(expected,ns['IsMoraRegion'](actor))

    def selection(self,region=True,dwemer=True,enabled=True,present=True,rolls=(1,0)):
        block=TRAP.split('    Armor selected = None',1)[1].split('    If selected == None\n        Trace("roll succeeded',1)[0]
        source='Int Function Pick()\n    selected = None'+block+'\n    Return selected\nEndFunction'
        draws=iter(rolls);calls=[]
        ns={'poolSelected':False,'target':'victim','chestIdentity':'chest','opener':'player','settings':'settings','inDwemerRuin':dwemer,
            'IsMoraRegion':lambda _:region,'ClampChance':lambda v:v,
            'GetMoraCatalog':lambda:'mora','GetC5Catalog':lambda:'c5','GetDwemerCatalog':lambda:'dwemer',
            'JsonUtil':NS(GetIntValue=lambda _,k,d: int(enabled) if k=='enableMoraArmorChestTrap' else d),
            'Utility':NS(RandomInt=lambda a,b:next(draws)),
            'MMETrapChance':NS(Roll=lambda chance,*_:next(draws)<=chance),
            'CountCandidates':lambda cat,_:int(present) if cat=='mora' else 1,
            'GetCandidate':lambda cat,*_:calls.append(cat) or cat,
            'SelectCandidate':lambda only,*_:calls.append('dwemer' if only else 'general') or ('dwemer' if only else 'general')}
        exec(translate('Pick','',source),ns)
        return ns['Pick'](),calls

    def test_mora_beats_dwemer(self):
        self.assertEqual(('mora',['mora']),self.selection())

    def test_absent_disabled_and_failed_roll_fall_back(self):
        for kwargs in [dict(present=False,rolls=(1,1)),dict(enabled=False,rolls=(1,)),dict(rolls=(100,1))]:
            self.assertEqual(('dwemer',['dwemer']),self.selection(**kwargs))

    def test_no_second_mora_roll_in_home_region(self):
        self.assertEqual(('general',['general']),self.selection(dwemer=False,rolls=(100,1)))

    def test_catalog_only_two_class2_cuirasses(self):
        data=json.loads((ROOT/'fomod/choices/timed-armor-mora/TimedArmor_Mora.json').read_text())
        self.assertEqual(data['trap_armor_forms'],data['timed_armor_forms'])
        self.assertEqual({0x54bf6,0x54bf7,0x810,0x811},{int(x.split('|')[1]) for x in data['trap_armor_forms']})
        self.assertTrue(all(x.split('|')[2]=='2' for x in data['trap_armor_forms']))

    def test_mora_editions_match_installer_and_select_two_styles(self):
        from itertools import combinations
        import xml.etree.ElementTree as ET
        menu = ET.parse(ROOT / 'fomod/ModuleConfig.xml')
        choice = menu.find(".//plugin[@name='Hermaeus Mora Armor Traps']")
        gate = choice.find('.//pattern/dependencies')
        self.assertEqual('Or', gate.get('operator'))
        providers = [node.get('file') for node in gate.findall('fileDependency')]
        self.assertEqual(3, len(set(providers)))
        data = json.loads((ROOT/'fomod/choices/timed-armor-mora/TimedArmor_Mora.json').read_text())
        for size in range(4):
            for active in combinations(providers, size):
                ns = {'Game': NS(IsPluginInstalled=lambda p: p in active)}
                exec(translate('MoraPlugin','',TRAP), ns)
                winner = ns['MoraPlugin']()
                self.assertEqual(bool(active), bool(winner))
                if active:
                    self.assertIn(winner, active)
                ids = [int(row.split('|')[1]) for row in data['trap_armor_forms'] if row.split('|')[0] == winner]
                expected = [0x810,0x811] if winner.endswith('.esl') else [0x54bf6,0x54bf7]
                self.assertEqual(expected if active else [], ids)

    def test_startup_flags_use_papyrusutil_typed_int_format(self):
        for folder,name in [('recommended-quickstart','QuickStart.json'),('dev-quickstart','DevQuickStart.json')]:
            data=json.loads((ROOT/'fomod/choices'/folder/name).read_text())
            self.assertEqual(1,data.get('int',{}).get('enabled',0))
            self.assertNotIn('enabled',data)

    def test_dev_grants_once_and_retries_missing_provider(self):
        source=(ROOT/'Source/Scripts/MMEDevQuickStart.psc').read_text()
        source=re.sub(r'(?m)^(\s*)Armor ',r'\1',source)
        store=Memory();store.UnsetIntValue=store.UnsetFloatValue
        mods=set();counts={};alarms=[]
        player=NS(GetItemCount=lambda form:counts.get(form,0),AddItem=lambda form,n,_:counts.update({form:counts.get(form,0)+n}))
        # Papyrus concatenates integer localID automatically; mirror that cast only.
        source=source.replace('+ localID','+ str(localID)').replace('+ target','+ str(target)')
        ns={'StorageUtil':store,'Game':NS(IsPluginInstalled=lambda p:p in mods,GetFormFromFile=lambda local,p:'armor'),
            'MMELog':NS(MasterDiagnostic=lambda *_:None,Alarm=alarms.append)}
        exec(translate('GrantItem','target, pluginName, localID',source),ns)
        grant=ns['GrantItem'];grant(player,'optional',42)
        self.assertFalse(store.values);self.assertFalse(counts)
        mods.add('optional');grant(player,'optional',42);grant(player,'optional',42)
        self.assertEqual({'armor':1},counts);self.assertFalse(alarms)

if __name__=='__main__':unittest.main()
