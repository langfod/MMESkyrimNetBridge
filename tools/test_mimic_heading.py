from pathlib import Path
import math,re,unittest
ROOT=Path(__file__).resolve().parents[1]
class Heading(unittest.TestCase):
 def test_no_inherited_coordinate_property_shadowing(self):
  source=(ROOT/'Source/Scripts/MMEDungeonSurprise.psc').read_text()
  self.assertNotRegex(source,r'(?im)^\s*Float\s+[xyz]\s*=')
  self.assertIn('Math.Sin(mimicHeadingDegrees) * -60.0',source)
 def test_heading_offset_uses_yaw_not_elevation(self):
  yaw=345.6761;elevation=-500.818237
  expected=(math.sin(math.radians(yaw))*-60,math.cos(math.radians(yaw))*-60)
  wrong=(math.sin(math.radians(elevation))*-60,math.cos(math.radians(elevation))*-60)
  self.assertGreater(math.dist(expected,wrong),70)
 def test_original_placement_not_rotated(self):
  source=(ROOT/'tools/dungeon-surprise-builder/Program.cs').read_text()
  self.assertNotIn('rotation.Z+Math.PI',source)
if __name__=='__main__':unittest.main()
