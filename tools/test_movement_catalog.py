"""Catalog additions, retired IDs, malformed data, allocation and source record isolation."""
import copy,json,struct,tempfile,unittest,wave,array,math
from pathlib import Path
from movement_sound_catalog import load,validate,reserve,runtime,routes,ROOT
from add_movement_sound_family import add
from prepare_movement_slap import records
from prepare_movement_routes import build
class Catalog(unittest.TestCase):
 def setUp(self):self.doc=load()
 def test_existing_six_identities_are_unchanged(self):
  expected=[(1,0x8D3,0x8D4),(2,0x8D5,0x8D6),(3,0x8D7,0x8D8),(4,0x8C4,0x8C5),(5,0x9E2,0x9E3),(6,0x9E4,0x9E5)]
  self.assertEqual(expected,[(e['id'],int(e['descriptor'],16),int(e['marker'],16)) for e in sorted(self.doc['sounds'],key=lambda e:e['id']) if e['id']<=6])
 def test_add_family_uses_only_catalog_and_prepared_wavs(self):
  # No changes to Papyrus/native code are required to build three more records.
  family=dict(key='test_family',label='Test family',slow='test slow.wav',fast='test fast.wav',faster='test faster.wav')
  first=max(e['id'] for e in self.doc['sounds'])+1;count=len(runtime(self.doc)['sounds'])
  doc=add(self.doc,family);original=(ROOT/'MMEAlert.esp').read_bytes();reserve(doc,original)
  self.assertEqual(list(range(first,first+3)),[e['id'] for e in doc['sounds'][-3:]])
  self.assertEqual(count+3,len(runtime(doc)['sounds']))
  from unittest.mock import patch
  with patch('prepare_movement_routes.ROUTES',routes(doc)):
   after=build(original);self.assertEqual(build(after),after)
  before={r[12:16]:r for r in records(original) if r[:4]!=b'TES4'}
  actual={r[12:16]:r for r in records(after) if r[:4]!=b'TES4'}
  for key,value in before.items():self.assertEqual(value,actual[key])
  self.assertEqual(6,len(actual)-len(before))
 def test_plop_pitch_variance_is_zero_without_changing_old_sounds(self):
  local={struct.unpack_from('<I',r,12)[0]&0xffffff:r for r in records((ROOT/'MMEAlert.esp').read_bytes())}
  from prepare_movement_slap import subrecords
  for e in self.doc['sounds']:
   if e['id']>=10:
    self.assertEqual(e['pitchVariance'],0)
    self.assertEqual(dict(subrecords(local[int(e['descriptor'],16)][24:]))[b'BNAM'][1],0)
  self.assertEqual(dict(subrecords(local[0x8C4][24:]))[b'BNAM'][1],12)
 def test_bad_pitch_variance_is_rejected(self):
  for value in (-1,101,True,0.5):
   doc=copy.deepcopy(self.doc);doc['sounds'][0]['pitchVariance']=value
   with self.subTest(value=value),self.assertRaises(ValueError):validate(doc)
 def test_reorder_does_not_change_id_to_form_mapping(self):
  a={e['id']:e['form'] for e in runtime(self.doc)['sounds']};self.doc['sounds'].reverse()
  self.assertEqual(a,{e['id']:e['form'] for e in runtime(self.doc)['sounds']})
 def test_retired_id_is_reserved_and_omitted_from_menu(self):
  oldmax=max(e['id'] for e in self.doc['sounds']);retired=self.doc['sounds'][-1]['id']
  self.doc['sounds'][-1]['retired']=True
  self.assertNotIn(retired,[e['id'] for e in runtime(self.doc)['sounds']])
  add(self.doc,dict(key='new_family',label='New family',slow='a.wav',fast='b.wav',faster='c.wav'))
  self.assertEqual(oldmax+1,self.doc['sounds'][-3]['id'])
 def test_duplicate_ids_and_keys_and_form_collisions_rejected(self):
  for field in ('id','key','descriptor'):
   doc=copy.deepcopy(self.doc);doc['sounds'][1][field]=doc['sounds'][0][field]
   with self.subTest(field=field),self.assertRaises(ValueError):validate(doc)
 def test_reserved_menu_labels_rejected(self):
  for label in ('','None','NONE',' none ','Off'):
   self.doc['sounds'][0]['label']=label
   with self.subTest(label=label),self.assertRaises(ValueError):validate(self.doc)
 def test_unknown_schema_bad_ids_and_paths_rejected(self):
  for field,value in [('id',True),('id',-1),('id',1.2),('file','../bad.wav')]:
   doc=copy.deepcopy(self.doc);doc['sounds'][0][field]=value
   with self.subTest(field=field,value=value),self.assertRaises(ValueError):validate(doc)
  self.doc['schemaVersion']=99
  with self.assertRaises(ValueError):validate(self.doc)
 def test_audio_files_and_runtime_catalog_match_authoring(self):
  validate(self.doc,ROOT/'assets/sounds/Movement Loops')
  self.assertEqual(runtime(self.doc),json.loads((ROOT/'SKSE/Plugins/MMEExtensions/MovementSounds.json').read_text()))
 def test_invalid_audio_and_silent_sources_rejected(self):
  doc={'schemaVersion':1,'sounds':[copy.deepcopy(self.doc['sounds'][0])]}
  with tempfile.TemporaryDirectory() as temp:
   path=Path(temp)/doc['sounds'][0]['file']
   with self.assertRaises(FileNotFoundError):validate(doc,temp)
   for rate,channels,silent in [(48000,1,False),(44100,2,False),(44100,1,True)]:
    with wave.open(str(path),'wb') as w:
     w.setparams((channels,2,rate,0,'NONE','not compressed'));w.writeframes(array.array('h',([0]*1000 if silent else [int(1000*math.sin(i*.1)) for i in range(1000)]*channels)).tobytes())
    with self.assertRaises(ValueError):validate(doc,temp)

class MenuPersistence(unittest.TestCase):
 def test_reordered_menu_stores_stable_id_and_rejects_bad_indexes(self):
  from types import SimpleNamespace as NS
  from test_tentacle_tiers import translate
  from localization_contract import unlocalize
  import re
  source=unlocalize((ROOT/'Source/Scripts/MMEAlertsMCM.psc').read_text())
  start=source.index('Event OnOptionMenuAccept(Int option, Int index)')
  fragment=source[start:source.index('EndEvent',start)].replace('Event OnOptionMenuAccept(', 'Function OnOptionMenuAccept(')+'EndFunction'
  fragment=re.sub(r'(?m)^([ \t]*)MMELog\.[^\n]+',r'\1Noop()',fragment)
  class IDs(list):
   def Find(self,value):return self.index(value) if value in self else -1
  saved=[];labels=[]
  ns=dict(femaleVoiceOption=2,FemaleVoiceChoices=lambda:['English','Anime'],MovementOptionRoute=lambda *a:6,MMEExtensionsNative=NS(GetMovementSoundIDsForPace=lambda pace:IDs([0,9,7,8,1])),JsonUtil=NS(SetIntValue=lambda *a:saved.append(a),Save=lambda *a:None),SettingsFile='settings',MMEMovementSounds=NS(RoutePace=lambda route:0,Key=lambda *a:'movementSound6Selection',Name=lambda i:str(i)),SetMenuOptionValue=lambda *a:labels.append(a),RefreshMovementSlapSettings=lambda:None,Noop=lambda:None)
  exec(translate('OnOptionMenuAccept','option,index',fragment),ns)
  ns['OnOptionMenuAccept'](1,1)
  self.assertEqual(saved[0][-1],9);self.assertEqual(labels,[(1,'9')])
  ns['OnOptionMenuAccept'](1,-1);ns['OnOptionMenuAccept'](1,99);self.assertEqual(len(saved),1)
  ns['OnOptionMenuAccept'](2,1)
  self.assertEqual(saved[-1],('settings','femaleReactionVoice',1))
  self.assertEqual(labels[-1],(2,'Anime'))
  ns['OnOptionMenuAccept'](2,2)
  self.assertEqual(len(saved),2)
if __name__=='__main__':unittest.main()

