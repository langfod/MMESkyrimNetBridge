"""Create a fresh, flat MO2 test overlay without settings or native DLLs."""
from pathlib import Path
import hashlib,json,shutil,uuid,zipfile

ROOT=Path(__file__).resolve().parents[1]
NAMES=['MMEAlertsController','MMEAlertsMCM','MMEChestArmorTrap','MMEChestMilkTrap','MMEDungeonChestConversion','MMEChestEventPool','MMEMimicPlacement','MMEDungeonSurprise','MMETrapMilking','MMEDungeonTrapText','MMEAlertsPlayerEffect','MMEAlertsSkyrimNet','MMEDevQuickStart']

def main():
 diag=ROOT/'build/diagnostics/dungeon-surprises'
 stage=diag/('overlay-'+uuid.uuid4().hex);stage.mkdir(parents=True)
 def copy(source,relative):
  dest=stage/relative;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,dest)
 for name in NAMES:
  copy(ROOT/'Scripts'/(name+'.pex'),Path('Scripts')/(name+'.pex'))
  copy(ROOT/'Source/Scripts'/(name+'.psc'),Path('Source/Scripts')/(name+'.psc'))
 choice=ROOT/'fomod/choices/dungeon-surprises'
 for path in choice.rglob('*'):
  if path.is_file() and path.name!='.gitignore':copy(path,path.relative_to(choice))
 copy(diag/'plugin/MME Pinemoon Mimic Test.esp',Path('MME Pinemoon Mimic Test.esp'))
 copy(ROOT/'SKSE/Plugins/StorageUtilData/MMEAlerts/DungeonTraps.json',Path('SKSE/Plugins/StorageUtilData/MMEAlerts/DungeonTraps.json'))
 copy(ROOT/'docs/Dungeon-Surprises.md',Path('Docs/Dungeon-Surprises.md'))
 for lang,folder in [('ru','russian'),('zh-CN','chinese')]:
  relative=Path('SKSE/Plugins/StorageUtilData/MMEAlerts/Localization')/(lang+'.json')
  copy(ROOT/'fomod/choices'/folder/'core'/relative,relative)
 manifest={p.relative_to(stage).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in stage.rglob('*') if p.is_file()}
 (stage/'DungeonSurprises-TestManifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
 archive=diag/'MME Extensions - Dungeon Surprises Test.zip'
 with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED) as z:
  for path in stage.rglob('*'):
   if path.is_file():z.write(path,path.relative_to(stage).as_posix())
 with zipfile.ZipFile(archive) as z:
  assert z.testzip() is None
  for name,digest in manifest.items():assert hashlib.sha256(z.read(name)).hexdigest()==digest
 assert not any(k.lower().endswith('.dll') or k.lower().endswith('settings.json') for k in manifest)
 (diag/'install-manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
 print('PASS:',len(manifest),'verified payload files; flat MO2 overlay:',archive)

if __name__=='__main__':main()
