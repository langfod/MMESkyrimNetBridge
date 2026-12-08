"""Check effective installer winners, compiled pairs and preservation of MME."""
from pathlib import Path
import hashlib
import json
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
CHOICE = ROOT / 'fomod/choices/estrus-unified'


class EstrusTests(unittest.TestCase):
    def test_installer_matrix(self):
        xml = ET.parse(ROOT / 'fomod/ModuleConfig.xml').getroot()
        choice = xml.find(".//plugin[@name='Estrus Unified pregnancy support']")
        self.assertIsNotNone(choice)
        self.assertEqual(choice.find('.//fileDependency').attrib,
                         {'file': 'EstrusUnified.esp', 'state': 'Active'})
        for backend in ('standard', 'pplus', 'ostim-only'):
            for enabled in (False, True):
                flags = {'mmeNoSexLab': str(backend == 'ostim-only').lower(),
                         'mmeEstrusUnified': 'true' if enabled else None}
                files = []
                for pattern in xml.findall('./conditionalFileInstalls/patterns/pattern'):
                    deps = pattern.findall('./dependencies/flagDependency')
                    if all(flags.get(d.get('flag')) == d.get('value') for d in deps):
                        files += pattern.findall('./files/file')
                with self.subTest(backend=backend, enabled=enabled):
                    self.assertEqual(len(files), 2 if enabled else 0)
                    for file in files:
                        self.assertTrue((ROOT / file.get('source')).is_file())
                        self.assertGreater(int(file.get('priority')), 40)
                        variant = 'ostim-only' if backend == 'ostim-only' else 'standard'
                        self.assertIn('/' + variant + '/', file.get('source'))
                    if enabled:
                        self.assertEqual({f.get('destination') for f in files},
                                         {'Scripts/MilkQUEST.pex', 'Source/Scripts/MilkQUEST.psc'})

    def test_player_trigger_isolation_and_contract(self):
        xml = ET.parse(ROOT / 'fomod/ModuleConfig.xml').getroot()
        option = xml.find(".//plugin[@name='Estrus Unified pregnancy support']")
        files = option.findall('./files/file')
        for suffix in ('Scripts/MMEEstrusPregnancyTest.pex',
                       'Source/Scripts/MMEEstrusPregnancyTest.psc'):
            entry = next(f for f in files if f.get('destination') == suffix)
            self.assertEqual(entry.get('priority'), '60')
            self.assertTrue((ROOT / entry.get('source')).is_file())
        base = (ROOT / 'Scripts/MMEEstrusPregnancyTest.pex').read_bytes().lower()
        self.assertNotIn(b'estrusunifiedapi', base)
        optional = (CHOICE / 'Scripts/MMEEstrusPregnancyTest.pex').read_bytes().lower()
        self.assertIn(b'estrusunifiedapi', optional)
        self.assertNotIn(b'sexlabframework', optional)
        manifest = json.loads((CHOICE / 'BuildManifest.json').read_text(encoding='utf-8-sig'))
        for field, path in [('sourceSHA256', 'Source/Scripts/MMEEstrusPregnancyTest.psc'),
                            ('compiledSHA256', 'Scripts/MMEEstrusPregnancyTest.pex')]:
            self.assertEqual(hashlib.sha256((CHOICE / path).read_bytes()).hexdigest(),
                             manifest['playerTestFacade'][field].lower())

        source = (CHOICE / 'Source/Scripts/MMEEstrusPregnancyTest.psc').read_text()
        for name in ('ECStartAnimation', 'ESStartAnimation', 'EDStartAnimation'):
            self.assertIn(name, source)
        self.assertIn('Actor target = Game.GetPlayer()', source)
        self.assertIn('actual == kind + 1', source)
        self.assertNotIn('Debug.Trace(', source)
        self.assertNotIn('RegisterForUpdate', source)
        self.assertNotIn('TrackPregnancy', source)
        self.assertNotIn('AddSpell', source)
        self.assertIn('MMELog.MasterDiagnostic', source)
        pushes = [line.strip() for line in source.splitlines() if line.strip().startswith('ModEvent.Push')]
        self.assertEqual(pushes, [
            'ModEvent.PushForm(handle, target)', 'ModEvent.PushForm(handle, target)',
            'ModEvent.PushInt(handle, -1)', 'ModEvent.PushBool(handle, False)',
            'ModEvent.PushInt(handle, 0)', 'ModEvent.PushBool(handle, False)'])

    def test_preserved_behavior_and_bytecode(self):
        for variant, original in (
            ('standard', ROOT / 'Source/MMECompatibilityOverrides/MilkQUEST.psc'),
            ('ostim-only', ROOT / 'fomod/choices/ostim-only/Source/Scripts/MilkQUEST.psc'),
        ):
            base = original.read_text()
            patched = (CHOICE / variant / 'Source/Scripts/MilkQUEST.psc').read_text()
            entry = '\nbool Function isPregnant(Actor akActor)'
            self.assertNotIn('EstrusUnified', base)
            self.assertEqual(patched[:patched.index('; Estrus Unified compatibility,')],
                             base[:base.index(entry) + 1])
            marker = ';SL Procreation\n\tif SLP.IsPregnant(akActor) == true'
            self.assertEqual(patched[patched.index(marker, patched.index(entry)):],
                             base[base.index(marker, base.index(entry)):])
            for call in ['EstrusUnifiedAPI.GetPregnancyType(akActor)',
                         'EstrusUnifiedAPI.IsReady()', 'SKSE.GetPluginVersion("EstrusUnified")']:
                self.assertIn(call, patched)
            pex = (CHOICE / variant / 'Scripts/MilkQUEST.pex').read_bytes().lower()
            self.assertIn(b'estrusunifiedapi', pex)
            self.assertNotIn(b'mmeestrusunified', pex)
            if variant == 'ostim-only':
                self.assertNotIn(b'sexlabframework', pex)
            default = ROOT / ('Scripts/MilkQUEST.pex' if variant == 'standard' else
                              'fomod/choices/ostim-only/Scripts/MilkQUEST.pex')
            data = default.read_bytes().lower()
            self.assertNotIn(b'estrusunifiedapi', data)
            self.assertNotIn(b'mmeestrusunified', data)

    def test_pairs_and_retirement(self):
        manifest = json.loads((CHOICE / 'BuildManifest.json').read_text(encoding='utf-8-sig'))
        self.assertEqual({p['backend'] for p in manifest['pairs']}, {'standard', 'ostim-only'})
        for pair in manifest['pairs']:
            for key, suffix in [('sourceSHA256', 'Source/Scripts/MilkQUEST.psc'),
                                ('compiledSHA256', 'Scripts/MilkQUEST.pex')]:
                digest = hashlib.sha256((CHOICE / pair['backend'] / suffix).read_bytes()).hexdigest()
                self.assertEqual(digest, pair[key].lower())
        for file in ['src/' + path.name for path in sorted((ROOT / 'src').glob('*.cpp'))] + ['Source/Scripts/MMEExtensionsNative.psc',
                     'build-package.ps1', 'tools/Build-OStimOnly.ps1']:
            text = (ROOT / file).read_text()
            self.assertNotIn('MMEEstrusUnified', text)
            self.assertNotIn('GetEstrusUnifiedPregnancyType', text)


if __name__ == '__main__':
    unittest.main()
