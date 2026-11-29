"""Verify the shipped independent encounter and actual compiled/UI payload."""
from pathlib import Path
import re, subprocess, sys, tempfile, zipfile
ROOT=Path(__file__).resolve().parents[1]
archive=Path(sys.argv[1])
paths=['MME Extensions - Patron Encounters.esp','SEQ/MME Extensions - Patron Encounters.seq']
for name in ['MMEPatronEncounterAPI','MMEPatronEncounterController','MMEPatronDialogue','MMEPatronEncounterCoordinator','MMEPatronFeedingSession','TIF_MMEExtPatronInvite','MMEPatronEncounterLine','MMEPatronEncounterPlayerAlias','MMEActorPreparation']:
 paths += [f'Scripts/{name}.pex',f'Source/Scripts/{name}.psc']
paths += ['fomod/choices/ostim-only/Scripts/MMEActorPreparation.pex','fomod/choices/ostim-only/Source/Scripts/MMEActorPreparation.psc']
paths += ['fomod/choices/maid-roster-ui/Scripts/MMEMaidRosterUI.pex','fomod/choices/maid-roster-ui/Magelight/mmeextensions/views/roster/index.html']
with zipfile.ZipFile(archive) as z:
 for name in paths:assert z.read(name)==(ROOT/name).read_bytes(),f'Stale encounter payload: {name}'
 assert b'BeginSocial' in z.read('fomod/choices/ostim-only/Scripts/MMEActorPreparation.pex'), 'OStim-only preparation API is stale'
 assert z.read(paths[1]) == bytes.fromhex('00080002150800022a080002'), 'SEQ must start both encounter quests and their independent feeding worker'
 # Old PEX callers encode argument counts. Verify the shipped binary, not Python defaults.
 assembler=Path(r'E:\Steam\steamapps\common\Skyrim Special Edition\Papyrus Compiler\PapyrusAssembler.exe')
 with tempfile.TemporaryDirectory() as temp:
  work=Path(temp)
  script='MMEPatronEncounterController'
  (work/(script+'.pex')).write_bytes(z.read('Scripts/'+script+'.pex'))
  subprocess.run([str(assembler),script,'-D','-Q'],cwd=work,check=True,stdout=subprocess.PIPE)
  assembly=(work/(script+'.disassemble.pas')).read_text(errors='replace')
  for function,expected in [('MilkRole',3),('Candidate',2),('CandidateInSearch',5)]:
   block=re.search(r'(?ims)^\s*\.function[ \t]+'+function+r'\b(.*?)^\s*\.endFunction\b',assembly)
   assert block and len(re.findall(r'(?im)^\s*\.param[ \t]+',block[1]))==expected, f'Incompatible compiled signature: {function}'
 assert z.testzip() is None,'CRC failure'
 config=z.read('fomod/ModuleConfig.xml').decode('utf-8-sig')
 assert 'source="MME Extensions - Patron Encounters.esp"' in config
 assert b'CP_Elsie.esp' not in z.read(paths[0]),'Unexpected Elsie master'
 assert not any(any(marker in name.lower() for marker in ['mmepatronliveprobe','mmepatrontest']) for name in z.namelist()),'Test helper leaked into archive'
print(f'PASS: {len(paths)} current encounter payloads, required installer plugin, no Elsie master/helper, full archive CRC')
