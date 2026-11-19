"""Exercise the production saved-route migration, preserving Off and zero."""
from pathlib import Path
from types import SimpleNamespace as NS
import unittest
from test_tentacle_tiers import translate
SOURCE=(Path(__file__).resolve().parents[1]/'Source/Scripts/MMEMovementSounds.psc').read_text()
class Migration(unittest.TestCase):
 def run_case(self,values):
  self.values=values;self.saved=0;self.invalidated=0
  def save(_):self.saved+=1
  def invalidate():self.invalidated+=1
  def has(f,k):return k in values
  def get(f,k,d=0):return values.get(k,d)
  def put(f,k,v):values[k]=v
  defaults={2:1,5:2,3:5,6:7,7:8,8:9}
  ns={'JsonUtil':NS(GetIntValue=get,GetFloatValue=get,HasIntValue=has,HasFloatValue=has,SetIntValue=put,SetFloatValue=put,Save=save),
      'Key':lambda r,s:'movementSound'+str(r)+s,'DefaultSelection':lambda r:defaults[r],
      'Invalidate':invalidate,'MMELog':NS(MasterDiagnostic=lambda _:None)}
  # Only logging string concatenation is elided; all migration branches execute.
  source='\n'.join(x for x in SOURCE.splitlines() if 'MMELog.MasterDiagnostic' not in x)
  exec(translate('MigrateFullRoutes','',source),ns)
  ns['MigrateFullRoutes']();return ns['MigrateFullRoutes']
 def test_old_off_and_zero_for_every_pace(self):
  v={}
  for old in (2,5,3):v['movementSound'+str(old)+'Selection']=0;v['movementSound'+str(old)+'Volume']=0.
  again=self.run_case(v)
  for full in (6,7,8):self.assertEqual(v['movementSound'+str(full)+'Selection'],0);self.assertEqual(v['movementSound'+str(full)+'Volume'],0.)
  again();self.assertEqual(self.saved,1);self.assertEqual(self.invalidated,1)
 def test_explicit_new_values_win(self):
  v={'movementSound2Selection':0,'movementSound6Selection':9,'movementSound2Volume':0.,'movementSound6Volume':42.}
  self.run_case(v);self.assertEqual(v['movementSound6Selection'],9);self.assertEqual(v['movementSound6Volume'],42.)
 def test_fresh_and_untouched_defaults_keep_new_family(self):
  for v in ({},{'movementSound2Selection':1,'movementSound5Selection':2,'movementSound3Selection':5}):
   self.run_case(v)
   for full in (6,7,8):self.assertNotIn('movementSound'+str(full)+'Selection',v)
 def test_custom_id_preserved(self):
  v={'movementSound5Selection':42};self.run_case(v);self.assertEqual(v['movementSound7Selection'],42)
if __name__=='__main__':unittest.main()
