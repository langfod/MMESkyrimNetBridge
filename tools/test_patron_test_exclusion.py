"""Exercise the actual archive verifier with test helpers deliberately injected."""
from pathlib import Path
import tempfile,zipfile,subprocess,sys,unittest
ROOT=Path(__file__).resolve().parents[1]
class Exclusion(unittest.TestCase):
 def test_release_rejects_helper_source_and_bytecode(self):
  paths=['MME Extensions - Patron Encounters.esp','SEQ/MME Extensions - Patron Encounters.seq']
  for n in ['MMEPatronEncounterAPI','MMEPatronEncounterController','MMEPatronDialogue','MMEPatronEncounterCoordinator','MMEPatronFeedingSession','TIF_MMEExtPatronInvite','MMEPatronEncounterLine','MMEPatronEncounterPlayerAlias','MMEActorPreparation']:
   paths += [f'Scripts/{n}.pex',f'Source/Scripts/{n}.psc']
  paths += ['fomod/choices/ostim-only/Scripts/MMEActorPreparation.pex','fomod/choices/ostim-only/Source/Scripts/MMEActorPreparation.psc']
  paths += ['fomod/choices/maid-roster-ui/Scripts/MMEMaidRosterUI.pex','fomod/choices/maid-roster-ui/Magelight/mmeextensions/views/roster/index.html','fomod/ModuleConfig.xml']
  for helper in [None,'Scripts/MMEPatronTest.pex','Source/Scripts/MMEPatronTest.psc','Scripts/MMEPatronLiveProbe.pex']:
   with self.subTest(helper=helper),tempfile.TemporaryDirectory() as folder:
    archive=Path(folder)/'fixture.zip'
    with zipfile.ZipFile(archive,'w') as z:
     for n in paths:z.write(ROOT/n,n)
     if helper:z.writestr(helper,b'local test only')
    result=subprocess.run([sys.executable,'-B',str(ROOT/'tools/verify_patron_encounter_archive.py'),str(archive)],capture_output=True,text=True)
    if helper:
     self.assertNotEqual(0,result.returncode);self.assertIn('Test helper leaked',result.stderr)
    else:self.assertEqual(0,result.returncode,result.stderr)
if __name__=='__main__':unittest.main()
