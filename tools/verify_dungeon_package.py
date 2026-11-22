"""Check the shipped trap payload against current source, bytecode and manifests."""
from pathlib import Path
import hashlib,json,sys,zipfile
ROOT=Path(__file__).resolve().parents[1]
archive=Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'dist/MME Extensions.zip'
core=['MMEMimicPlacement','MMEAlertsController','MMEAlertsMCM','MMEChestArmorTrap','MMEChestMilkTrap','MMEDungeonChestConversion','MMEChestEventPool','MMEDungeonSurprise','MMETrapMilking','MMEDungeonTrapText','MMEDungeonTrapReactions','MMEDungeonTrapEquipment','MMEArmorScript','MMEAlertsPlayerEffect','MMEAlertsSkyrimNet','MMEDevQuickStart']
with zipfile.ZipFile(archive) as z:
 assert z.testzip() is None
 for name in core:
  for folder,suffix in [('Scripts','.pex'),('Source/Scripts','.psc')]:
   rel=folder+'/'+name+suffix;assert z.read(rel)==(ROOT/rel).read_bytes(),rel
 config='SKSE/Plugins/StorageUtilData/MMEAlerts/DungeonTraps.json'
 assert z.read(config)==(ROOT/config).read_bytes()
 stories='SKSE/Plugins/StorageUtilData/MMEAlerts/DungeonTrapStories.json'
 assert z.read(stories)==(ROOT/stories).read_bytes()
 prompt='SKSE/Plugins/SkyrimNet/external/s709gaming.mme-extensions/prompts/submodules/system_head/0265_mme_reaction.prompt'
 assert z.read(prompt)==(ROOT/'SkyrimNetPrompts/0265_mme_reaction.prompt').read_bytes()
 scenePrompt='SKSE/Plugins/SkyrimNet/external/s709gaming.mme-extensions/prompts/submodules/user_final_instructions/0501_mme_dungeon_scene.prompt'
 assert z.read(scenePrompt)==(ROOT/'SkyrimNetPrompts/0501_mme_dungeon_scene.prompt').read_bytes()
 assert not any('MMETNTRSequence' in n or 'MMEDungeonLiveProbe' in n for n in z.namelist())
 assert 'MME Pinemoon Mimic Test.esp' not in z.namelist()
 devtest='fomod/choices/dev-quickstart/MME Pinemoon Mimic Test.esp'
 assert z.read(devtest)==(ROOT/devtest).read_bytes()
 base='fomod/choices/ostim-only/'
 manifest=json.loads(z.read(base+'BuildManifest.json').decode('utf-8-sig'))
 for row in manifest['pairs']:
  for folder,suffix,key in [('Scripts','.pex','compiledSHA256'),('Source/Scripts','.psc','sourceSHA256')]:
   rel=base+folder+'/'+row['script']+suffix;data=z.read(rel)
   assert data==(ROOT/rel).read_bytes(),rel
   assert hashlib.sha256(data).hexdigest().upper()==row[key].upper(),rel
 resources='fomod/choices/dungeon-surprises/'
 resource_manifest=json.loads(z.read(resources+'BuildManifest.json'))
 for row in resource_manifest['assets']:
  data=z.read(resources+row['path']);assert hashlib.sha256(data).hexdigest()==row['sha256'],row['path']
 module=resources+'MME Dungeon Surprises.esp';assert z.read(module)==(ROOT/module).read_bytes()
 report={'status':'build verified; runtime untested','corePairsVerified':len(core),'ostimPairsVerified':len(manifest['pairs']),'resourceFilesVerified':len(resource_manifest['assets']),'archive':str(archive.resolve()),'bytes':archive.stat().st_size,'sha256':hashlib.sha256(archive.read_bytes()).hexdigest(),'installed':False,'gameTested':False,'requiresBehaviorGeneration':True}
(ROOT/'build/diagnostics/dungeon-surprises/paired-verification.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
print('PASS:',len(core),'core source/PEX pairs;',len(manifest['pairs']),'OStim pairs;',len(resource_manifest['assets']),'resource files; editable JSON; test plugin isolated under Developer choice; CRC clean.')
