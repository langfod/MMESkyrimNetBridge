"""Verify shipped trap-chance consumers match their compiled source package."""
from pathlib import Path
import sys,zipfile
ROOT=Path(__file__).resolve().parents[1]
def verify(archive):
 with zipfile.ZipFile(archive) as z:
  assert z.testzip() is None,'ZIP CRC failure'
  names={n.replace('\\','/'):n for n in z.namelist()}
  consumers=['MMETrapChance','MMEArmorTrapPool','MMEChestEventPool','MMEChestArmorTrap','MMEChestMilkTrap','MMEDungeonChestConversion','MMEAlertsMCM']
  for name in consumers:
   for folder,suffix in [('Scripts','pex'),('Source/Scripts','psc')]:
    path=f'{folder}/{name}.{suffix}'
    assert path in names,f'Missing {path}'
    assert z.read(names[path])==(ROOT/path).read_bytes(),f'Stale {path}'
  for name in ['MMETrapChance','MMEChestEventPool','MMEChestArmorTrap','MMEChestMilkTrap','MMEDungeonChestConversion']:
   for folder,suffix in [('Scripts','pex'),('Source/Scripts','psc')]:
    path=f'fomod/choices/ostim-only/{folder}/{name}.{suffix}'
    assert path in names,f'Missing optional {path}'
    assert z.read(names[path])==(ROOT/path).read_bytes(),f'Stale optional {path}'
  pex=z.read(names['Scripts/MMETrapChance.pex'])
  for token in [b'trapMilkFullnessBonusPercent',b'MasterDiagnostic',b'[MME Trap Chance] roll',b'MilkCount',b'MilkMaximum']:
   assert token in pex,f'Compiled helper missing {token}'
  assert b'Milk Fullness Chance Bonus' in z.read(names['Scripts/MMEAlertsMCM.pex'])
 print('PASS: trap chance base/optional sources and PEXs, compiled footprint/master call, slider and ZIP CRC')
if __name__=='__main__':verify(Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'dist/MME Extensions.zip')
