"""Build an optional, paired actor/creature resource module from locally installed TNTR assets."""
from pathlib import Path
import argparse,hashlib,json,re,shutil,subprocess
from prepare_trap_meshes import prepare_mesh

ROOT=Path(__file__).resolve().parents[1]
DEFAULT=Path.home()/'AppData/Local/ModOrganizer/VortexToMO2/mods/Trap Needs to be Real Trap'

def main():
 parser=argparse.ArgumentParser();parser.add_argument('--resources',type=Path,default=DEFAULT);parser.add_argument('--skyrim-master',type=Path,default=Path(r'E:/Steam/steamapps/common/Skyrim Special Edition/Data/Skyrim.esm'));args=parser.parse_args()
 target=ROOT/'fomod/choices/dungeon-surprises';target.mkdir(parents=True,exist_ok=True)
 subprocess.run(['dotnet','run','--project',str(ROOT/'tools/dungeon-surprise-builder'),'--',str(ROOT/'build/diagnostics/dungeon-surprises/plugin'),str(args.resources/'TNTR.esp'),str(args.skyrim_master)],check=True)
 shutil.copy2(ROOT/'build/diagnostics/dungeon-surprises/plugin/MME Dungeon Surprises.esp',target)
 assets=set();textures=set()
 for name in ['Mimic','DeathWorm']:
  folder=args.resources/'meshes/traps'/name
  if not folder.exists():raise RuntimeError('Missing local reference asset folder: '+str(folder))
  for path in folder.rglob('*'):
   if path.is_file() and path.suffix.lower() in ['.nif','.hkx']:
    assets.add(path.relative_to(args.resources))
    if path.suffix.lower()=='.nif':
     for match in re.finditer(rb'textures[\\/][\x20-\x7e]{1,240}?\.dds',path.read_bytes(),re.I):
      textures.add(Path(match[0].decode('ascii').replace('\\','/')))
 missing=[];aliases={}
 for path in textures:
  if (args.resources/path).is_file():assets.add(path)
  else:
   # TNTR meshes name these normals differently from the files it supplies.
   alternate=Path(str(path).replace('_T_n.dds','_N.dds'))
   if alternate!=path and (args.resources/alternate).is_file():aliases[path]=alternate
   else:missing.append(str(path))
 # Namespace actor events so an enabled TNTR installation cannot duplicate them.
 actor_dir=Path('meshes/actors/character/animations/MMETraps')
 actor_source=args.resources/'meshes/actors/character/animations/BakaTrap'
 lines=[]
 for original,event,flags in [('DeathWormVoreStart','MMETrapWormStart','-AVbHumanoidFootIKDisable,md'),('DeathWormVoreLoop','MMETrapWormLoop','-md'),('DeathWormVoreFail','MMETrapWormRelease','-a'),('MimicVoreStart','MMETrapMimicStart','-md'),('MimicVoreLoop','MMETrapMimicLoop','-md'),('MimicVoreEndFail','MMETrapMimicRelease','-a')]:
  dest=target/actor_dir/(event+'.hkx');dest.parent.mkdir(parents=True,exist_ok=True)
  shutil.copy2(actor_source/(original+'.hkx'),dest)
  lines.append('b '+flags+' '+event+' '+event+'.hkx')
 pose_source=Path(r'E:/Vortex Mods/skyrimvr/SL Defeat SSE.5.3.6 Bane 06082024/meshes/actors/character/animations/Defeat')
 for pose in ('Front','Back'):
  filename='DefeatEstrusExhausted'+pose+'.hkx'
  dest=target/actor_dir/filename
  shutil.copy2(pose_source/filename,dest)
  lines.append('b MMETrapExhausted'+pose+' '+filename)
 (target/actor_dir/'FNIS_MMETraps_List.txt').write_text('\n'.join(lines)+'\n',encoding='utf-8')
 behavior=target/'meshes/actors/character/behaviors/FNIS_MMETraps_Behavior.hkx'
 behavior.parent.mkdir(parents=True,exist_ok=True)
 shutil.copy2(ROOT/'assets/animations/FNIS_MMETraps_Behavior.hkx',behavior)
 expected=[line.split()[-2] for line in lines]
 if any(event.encode() not in behavior.read_bytes() for event in expected):
  raise RuntimeError('Authored MMETraps behavior is stale; regenerate its eight-entry FNIS module')
 rows=[{'path':p.relative_to(target).as_posix(),'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in (target/actor_dir).iterdir() if p.is_file()]
 rows.append({'path':behavior.relative_to(target).as_posix(),'sha256':hashlib.sha256(behavior.read_bytes()).hexdigest()})
 for relative in sorted(assets,key=str):
  source=args.resources/relative;dest=target/relative;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,dest)
  rows.append({'path':relative.as_posix(),'sha256':hashlib.sha256(dest.read_bytes()).hexdigest()})
 for relative,sourceRelative in aliases.items():
  dest=target/relative;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(args.resources/sourceRelative,dest)
  rows.append({'path':relative.as_posix(),'source':sourceRelative.as_posix(),'sha256':hashlib.sha256(dest.read_bytes()).hexdigest()})
 for sub,count in [('Mimic/Mimic Skeleton.nif',8),('DeathWorm/DeathWormVoreTrapNormal.nif',5)]:
  relative=Path('meshes/MMETraps')/sub
  digest=prepare_mesh(args.resources/'meshes/traps'/sub,target/relative,count)
  rows.append({'path':relative.as_posix(),'sha256':digest})
 # Namespaced, byte-identical TNTR collision-free capture model.
 relative=Path('meshes/MMETraps/DeathWorm/DeathWormVoreTrap.nif')
 source=args.resources/'meshes/traps/DeathWorm/DeathWormVoreTrap.nif'
 data=source.read_bytes()
 if b'bhkRigidBody' in data or b'bhkCollisionObject' in data:
  raise RuntimeError('Expected collision-free worm capture mesh')
 dest=target/relative;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,dest)
 assert dest.read_bytes()==data
 rows.append({'path':relative.as_posix(),'sha256':hashlib.sha256(data).hexdigest()})
 developer=ROOT/'fomod/choices/dev-quickstart/MME Pinemoon Mimic Test.esp'
 shutil.copy2(ROOT/'build/diagnostics/dungeon-surprises/plugin/MME Pinemoon Mimic Test.esp',developer)
 (target/'BuildManifest.json').write_text(json.dumps({'resource':'TNTR 0.74 by Bakafactory','source':'https://www.nexusmods.com/skyrimspecialedition/mods/107836','scope':'paired actor/creature worm/mimic meshes, behavior and referenced textures; six namespaced FNIS actor idles; no TNTR runtime scripts/master; behavior generation required','assets':rows,'externalTexturePaths':sorted(missing)},indent=2)+'\n')
 (target/'CREDITS.txt').write_text('Dungeon Surprises uses local TNTR 0.74 creature meshes, object behaviors and textures by Bakafactory and credited original creators.\nhttps://www.nexusmods.com/skyrimspecialedition/mods/107836\nReference placement research: Dang Its Mimic and O Skyrim Has Insane Traps by kuroishitam. Their scripts, plugins and OIF configurations are not included.\nSix actor clips are namespaced as MMETraps; regenerate actor behaviors before use. No TNTR runtime scripts or worldspace edits included.\n')
 print('PASS:',len(rows),'copied assets;',len(missing),'external texture paths:',missing)

if __name__=='__main__':main()
