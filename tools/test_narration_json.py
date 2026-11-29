"""Narration data/transport regression checks; live Papyrus acceptance is separate."""
import hashlib,json,re,unittest
from pathlib import Path
import generate_narration_defaults as defaults
ROOT=Path(__file__).resolve().parents[1]
DATA=ROOT/'SKSE/Plugins/StorageUtilData/MMEAlerts/Narration'

def render(template, values):
    # Test oracle: replacement values are never parsed as new placeholders.
    return re.sub(r'\{([^{}]+)\}',lambda m:values.get('actor' if m[1] in ('ACTOR','ActorName') else m[1],'<MISSING>'),template)

class NarrationContracts(unittest.TestCase):
    def setUp(self):
        self.source=(ROOT/'Source/Scripts/MMEAlertsSkyrimNet.psc').read_text(encoding='utf-8-sig')
        self.helper=(ROOT/'Source/Scripts/MMENarrationText.psc').read_text(encoding='utf-8-sig')
        self.schema=json.loads((ROOT/'tools/narration-schema.json').read_text(encoding='utf-8-sig'))
        self.data={p.stem:json.loads(p.read_text(encoding='utf-8-sig')) for p in DATA.glob('*.json')}
    def test_baseline_prose_and_supplied_values(self):
        fixture=json.loads((ROOT/'tools/narration-baseline-contracts.json').read_text(encoding='utf-8-sig'))
        for row in fixture['extracted']:
            text=self.data[row['file']]['routes'][row['key']]['template']
            self.assertEqual(hashlib.sha256(text.encode()).hexdigest(),row['sha256'],row['key'])
            call=f'MMENarrationText.Text("{row["file"]}", "{row["key"]}"'
            for token,var in row['args']:call+=f', "{token}", {var}'
            if row['key'] not in ('send_capacity_milestone_1','send_capacity_milestone_2','narrate_tentacle_effect_1','narrate_dwemer_effect_1'):
                self.assertIn(call+')',self.source)
            elif row['key'] in ('send_capacity_milestone_1','send_capacity_milestone_2'):
                # Saved custom text remains preserved, but retired state events cannot publish it.
                retired=self.source.split('Function SendCapacityMilestone(',1)[1].split('EndFunction',1)[0]
                self.assertNotIn('RegisterShortLivedEvent',retired)
        for row in fixture['promptAndSummary']:
            text=self.data[row['file']]['routes'][row['key']]['template']
            self.assertEqual(hashlib.sha256(text.encode()).hexdigest(),row['sha256'],row['key'])
        baseline_source=re.sub(r'(?s)Function NarrateMilkMaidCurse\(.*?\nEndFunction','',self.source)
        for name in ['VoicePatronClosingLine','NarrateShoutBreastfeeding','QueueShoutPlayerLine','PlayShoutPlayerLine','RequestShoutFeederReaction','NarrateDungeonTrap']:
            baseline_source=re.sub(r'(?s)(?:(?:Bool|Int) )?Function '+name+r'\(.*?\nEndFunction','',baseline_source)
        for name,calls in fixture['nativeCalls'].items():
            if name == 'RegisterShortLivedEvent':
                # Retire only milestone and polled milk/armor state, retaining drink/milking events.
                self.assertEqual(len(calls),5)
                calls=calls[3:]
            expected=re.findall(r'SkyrimNetApi\.'+name+r'\([^\n]*',baseline_source)
            if name=='RegisterShortLivedEvent':
                expected=[call for call in expected if '"mme_hidden_armor_"' not in call]
                calls=[call for call in calls if '"mme_hidden_armor_"' not in call]
            self.assertEqual(expected,calls,name)
    def test_patron_closing_line_voices_the_visible_text(self):
        body=self.source.split('Function VoicePatronClosingLine(',1)[1].split('EndFunction',1)[0]
        self.assertIn('IsAvailable() && IsExtensionsEnabled()',body)
        self.assertEqual(body.count('SkyrimNetApi.TriggerPlayerTTS(line)'),1)
        patron=(ROOT/'Source/Scripts/MMEPatronEncounterController.psc').read_text()
        self.assertIn('MMEAlertsSkyrimNet.VoicePatronClosingLine(line)',patron)

    def test_private_new_maid_generation_and_npc_routing(self):
        body = self.source.split('Function NarrateMilkmaidCreated(', 1)[1].split('EndFunction', 1)[0]
        player, npc = body.split('Actor listener = Game.GetPlayer()', 1)
        self.assertLess(player.index('If milkMaid == Game.GetPlayer()'), player.index('StorageUtil.GetStringValue(milkMaid, "MME.NewMaid.LastLine"'))
        self.assertIn('MMENarrationText.Text("MilkMaidCreation", "narrate_milkmaid_created_1"', player)
        self.assertIn('MMENarrationText.Text("Common", "player_instructions"', player)
        self.assertIn('Utility.RandomInt(0, 2)', player)
        self.assertEqual(3, len(set(re.findall(r'direction = "([^"]+)"', player))))
        self.assertIn('Speak to yourself in one short line.', player)
        self.assertIn('If previousLine != ""', player)
        self.assertEqual(1, player.count('SkyrimNetApi.SendCustomPromptToLLM'))
        self.assertNotIn('previousLine', npc)
        self.assertIn('SkyrimNetApi.DirectNarration(content, milkMaid, listener)', npc)
        for name in ('MMEAlertsSkyrimNet', 'MMEPostMilking', 'MMEChestCurseNarration'):
            text = (ROOT/'Source/Scripts'/(name + '.psc')).read_text()
            variants = re.findall(r'SendCustomPromptToLLM\("mme_wearer_self_comment", "([^"]*)"', text)
            self.assertTrue(variants, name)
            self.assertEqual({''}, set(variants), name)

    def test_legacy_mappings_and_defaults(self):
        for row in json.loads((ROOT/'tools/narration-legacy-map.json').read_text(encoding='utf-8-sig')):
            old=json.loads((DATA.parent/(row['legacyFile']+'.json')).read_text(encoding='utf-8-sig'))
            self.assertEqual(self.data[row['file']]['routes'][row['key']]['template'],old[row['legacyKey']])
        for file,routes in self.schema.items():
            self.assertEqual(set(routes),set(self.data[file]['routes']))
            for route,meta in routes.items():
                value=self.data[file]['routes'][route]['template']
                for text in value if isinstance(value,list) else [value]:
                    self.assertEqual(defaults.tokens(text),set(meta['tokens']))
                    self.assertFalse(re.search(r'[{}]',re.sub(r'\{[^{}]+\}','',text)))
                    self.assertTrue(text.strip())
    def test_read_only_normal_path_and_single_pass(self):
        normal=self.helper.split('String Function ImportLegacy()',1)[0]
        self.assertNotRegex(normal,r'JsonUtil\.(Save|Set\w+)\(')
        self.assertIn('JsonUtil.Unload(FilePath(fileKey), False, False)',normal)
        self.assertNotRegex(normal,r'Utility\.Wait|RegisterForUpdate|SkyrimNetApi\.|Debug\.Notification')
        self.assertIn('position = closeIndex + 1',normal)
        self.assertIn('output += replacement',normal)
        self.assertIn('If delimiter > position',normal)
        defaults.validate_document({'schemaVersion':1,'routes':{'route':{'template':'Plain instructions.'}}},{'route':{'tokens':[]}},'Fixture')
        self.assertIn('While valid && item < entries.Length',normal)
        self.assertIn('While routeIndex < MMENarrationDefaults.RouteCount(fileKey)',normal)
        for alias in ('actor','ACTOR','ActorName'):
            self.assertEqual(render('{'+alias+'} / {'+alias+'}',{'actor':'A {item} "é›ª"'}),'A {item} "é›ª" / A {item} "é›ª"')
        self.assertEqual(json.loads(json.dumps({'text':render('{actor}\n{item}',{'actor':'é›ª','item':'a "cup"\\'})}))['text'],'é›ª\na "cup"\\')
    def test_prompt_adapters_and_file_packaging(self):
        self.assertNotIn('SkyrimNetApi.RegisterDecorator(',self.source)
        prompts=[p.read_text(encoding='utf-8-sig') for p in (ROOT/'SkyrimNetPrompts').glob('*.prompt')]
        self.assertTrue(any('{{ playerInstructions }}' in p for p in prompts))
        self.assertTrue(any('"MME.Prompt.Lore"' in p for p in prompts))
        self.assertTrue(any('"MME.Prompt.Guidance"' in p for p in prompts))
        build=(ROOT/'build-package.ps1').read_text(encoding='utf-8-sig')
        self.assertIn('MMEAlerts\\Narration',build)
        for helper in ('MMENarrationText','MMENarrationDefaults'):self.assertIn('"'+helper+'"',build)
        self.assertTrue((DATA/'EditingGuide.txt').is_file())
    def test_invalid_templates_are_rejected(self):
        schema={'route':{'tokens':['actor']}}
        for value in ('', '   ', [], 12, None, ['{actor}', 1], '{unknown}', 'hello', '{{actor}}', '{actor}}', '{actor} {unclosed'):
            with self.subTest(value=value),self.assertRaises(ValueError):
                defaults.validate_document({'schemaVersion':1,'routes':{'route':{'template':value}}},schema,'Fixture')
        for value in ('{actor} / {actor}', '{ACTOR}', '{ActorName}', ['{actor} says "?"\\']):
            defaults.validate_document({'schemaVersion':1,'routes':{'route':{'template':value}}},schema,'Fixture')
        with self.assertRaises(ValueError):defaults.validate_document({'schemaVersion':2,'routes':{}},schema,'Fixture')
        with self.assertRaises(json.JSONDecodeError):json.loads('{"routes":')
        self.assertIn('!SameText(values[index]',self.helper)
        self.assertIn('Bool saved = JsonUtil.Save',self.helper)
        self.assertIn('If verified',self.helper)
    def test_duplicate_keys_rejected(self):
        with self.assertRaises(ValueError):json.loads('{"x":1,"x":2}',object_pairs_hook=defaults.unique)

if __name__=='__main__':unittest.main()
