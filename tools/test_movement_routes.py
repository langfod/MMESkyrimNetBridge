"""Behavioral settings/route checks plus binary record and loop-asset isolation."""
import array,json,struct,subprocess,unittest,wave
from pathlib import Path
from types import SimpleNamespace as NS
from test_tentacle_tiers import translate
from prepare_movement_routes import build,ROUTES
from prepare_movement_slap import records,subrecords
ROOT=Path(__file__).resolve().parents[1]
SOURCE=(ROOT/'Source/Scripts/MMEMovementSounds.psc').read_text()
class MovementRoutes(unittest.TestCase):
 def test_menu_labels_survive_skyui_end_of_list_markers(self):
  # SkyUI ConfigPanel.setMenuDialogOptions stops at empty or literal "none".
  # Exercise the production Name function, not a second copy of our captions.
  def visible(labels):
   result=[]
   for label in labels:
    if not label or label.lower()=='none':break
    result.append(label)
   return result
  self.assertEqual(visible(['None','Slow slaps']),[])
  self.assertEqual(visible(['NONE','Slow slaps']),[])
  self.assertEqual(visible(['','Slow slaps']),[])
  catalog=json.loads((ROOT/'SKSE/Plugins/MMEExtensions/MovementSounds.json').read_text())['sounds']
  labels_by_id={0:'Off',**{e['id']:e['label'] for e in catalog}}
  for language in ('English','ru','zh-CN'):
   table={} if language=='English' else json.loads((ROOT/f'tools/localization/manual_{language}.json').read_text(encoding='utf-8'))
   ns={'MMELocalization':NS(Text=lambda text:table.get(text,text)), 'MMEExtensionsNative':NS(GetMovementSoundName=lambda i:labels_by_id.get(i,'Unavailable sound'))}
   exec(translate('Name','choice',SOURCE),ns)
   labels=[ns['Name'](choice) for choice in labels_by_id]
   with self.subTest(language=language):
    self.assertEqual(len(visible(labels)),len(labels_by_id))
    self.assertEqual(labels[0],table.get('Off','Off'))
    self.assertEqual(len(set(labels)),len(labels_by_id))
 def setUp(self):
  self.settings={};self.ns={'JsonUtil':NS(GetFloatValue=lambda f,k,d:self.settings.get(k,d),GetIntValue=lambda f,k,d:self.settings.get(k,d))}
  src=SOURCE.replace('+ route +','+ str(route) +')
  for name,args in [('Key','route,suffix'),('Threshold',''),('BaseRoute','current,maximum'),('DefaultSelection','route'),('Route','player,current,maximum'),('Selection','route'),('GainForActor','route,sneaking,npc'),('Gain','route,sneaking')]:exec(translate(name,args,src),self.ns)
 def test_fullness_and_motion_matrix(self):
  for milk,base in [(0,0),(49.99,0),(50,2),(100,6),(110,6)]:
   for run,sprint,sneak,offset in [(False,False,False,0),(True,False,False,4),(False,True,False,1),(True,True,True,0)]:
    actor=NS(IsSneaking=lambda:sneak,IsRunning=lambda:run,IsSprinting=lambda:sprint)
    expected = (6 if sneak else 8 if sprint else 7 if run else 6) if base==6 else ((4 if base==0 else 5) if offset==4 else base+offset)
    self.assertEqual(self.ns['Route'](actor,milk,100),expected)
 def test_threshold_boundaries_and_saved_customization(self):
  for threshold in (0,5,50,95,100):
   self.settings['movementSoundFlopThreshold']=threshold
   self.assertEqual(self.ns['BaseRoute'](threshold,100),6 if threshold==100 else 2)
   if threshold>0:self.assertEqual(self.ns['BaseRoute'](threshold-.01,100),0)
  self.settings['movementSoundFlopThreshold']=-5;self.assertEqual(self.ns['Threshold'](),0)
  self.settings['movementSoundFlopThreshold']=500;self.assertEqual(self.ns['Threshold'](),100)
  self.assertEqual(self.ns['BaseRoute'](10,0),0)
  self.settings.update(movementSound1Selection=2,movementSound3Selection=0,movementSound1Volume=0)
  self.assertEqual(self.ns['Selection'](1),2)
  self.assertEqual(self.ns['Selection'](3),0)
  self.assertEqual(self.ns['Gain'](1,False),0)
 def test_six_option_ids_and_reset_do_not_capture_unrelated_controls(self):
  source=(ROOT/'Source/Scripts/MMEAlertsMCM.psc').read_text()
  self.assertIn('While movementReset < 9',source)
  ns={'movementSoundMenus':[-1]*9,'movementSoundVolumes':[-1]*9}
  # Papyrus array casts only test presence; replace that boundary with Python's None check.
  source=source.replace('!(options as Bool)','options == None')
  exec(translate('MovementOptionRoute','option,menu',source),ns)
  self.assertEqual(ns['MovementOptionRoute'](0,True),-1)
  ns['movementSoundMenus']=[100+i for i in range(9)]
  for i in range(9):self.assertEqual(ns['MovementOptionRoute'](100+i,True),i)
 def test_player_and_npc_share_threshold_without_changing_notifications(self):
  player=(ROOT/'Source/Scripts/MMEAlertsController.psc').read_text()
  npc=(ROOT/'Source/Scripts/MMEMovementSoundPlayback.psc').read_text()
  self.assertIn('MMEMovementSounds.BaseRoute(currentMilk, maximumMilk)',player)
  self.assertIn('MMEMovementSounds.BaseRoute(current, maximum)',npc)
  self.assertIn('current <= maximum * 0.5',npc)
  self.assertIn('choices.Length != 9',SOURCE)
  native=(ROOT/'src/MovementSoundPlayback.cpp').read_text()
  self.assertIn('count != 6 && count != 9',native)
  self.assertIn('LookupSound(choice)',native)
 def test_selections_defaults_none_and_corruption(self):
  for route in range(9):
   self.assertEqual(self.ns['Selection'](route),[3,6,1,5,4,2,10,11,12][route])
   for choice in range(13):self.settings[f'movementSound{route}Selection']=choice;self.assertEqual(self.ns['Selection'](route),choice)
   self.settings[f'movementSound{route}Selection']=99;self.assertEqual(self.ns['Selection'](route),99)
 def test_volume_migration_sneak_and_combined_cap(self):
  self.assertEqual(self.ns['Gain'](0,False),.5);self.assertEqual(self.ns['Gain'](0,True),.25)
  self.settings['movementSlapVolume']=60;self.assertEqual(self.ns['Gain'](3,False),.3)
  self.settings['movementSound3Volume']=200;self.settings['movementSoundSneakVolume']=200
  self.assertEqual(self.ns['Gain'](3,True),1)
  self.settings['reactionSoundVolume']=0;self.assertEqual(self.ns['Gain'](3,False),0)
  self.settings['reactionSoundVolume']=100;self.settings['movementSound3Volume']=-10;self.assertEqual(self.ns['Gain'](3,False),0)
 def test_records_repeatable_and_isolated(self):
  old=subprocess.check_output(['git','show','HEAD:MMEAlert.esp'],cwd=ROOT);now=(ROOT/'MMEAlert.esp').read_bytes();self.assertEqual(build(now),now)
  expected={r[12:16]:r for r in records(build(old)) if r[:4]!=b'TES4'}
  current_expected={r[12:16]:r for r in records(now) if r[:4]!=b'TES4' and (struct.unpack('<I',r[12:16])[0]&0xffffff) not in (0x9E0,0x9E1,0xB16,0xB01,0xB02,0xB03,0xB17,0xB18,0xB19,0xB00,0xB04,0xB07)}
  self.assertEqual(current_expected,{k:v for k,v in expected.items() if (struct.unpack('<I',k)[0]&0xffffff) not in (0x9E0,0x9E1,0xB16,0xB01,0xB02,0xB03,0xB17,0xB18,0xB19,0xB00,0xB04,0xB07)})
  baseline={r[12:16]:r for r in records(old) if r[:4]!=b'TES4'};current={r[12:16]:r for r in records(now) if r[:4]!=b'TES4'}
  added=sum(1 for desc,mark,_,_ in ROUTES for identifier in (desc,mark) if not any((struct.unpack("<I",key)[0]&0xffffff)==identifier for key in baseline))
  core_added=sum(not any((struct.unpack('<I',key)[0]&0xffffff)==identifier for key in baseline) for identifier in (0x9E0,0x9E1,0xB16,0xB01,0xB02,0xB03,0xB17,0xB18,0xB19))
  self.assertEqual(len(current),len(baseline)+added+core_added)
  for identifier,signature in [(0x9E0,b'MGEF'),(0x9E1,b'SPEL')]:
   self.assertEqual(next(value for key,value in current.items() if (struct.unpack('<I',key)[0]&0xffffff)==identifier)[:4],signature)
  for key,value in baseline.items():
   if struct.unpack('<I',key)[0]&0xffffff not in (0x8C4,0xB00,0xB01,0xB02,0xB03,0xB04,0xB07):self.assertEqual(current[key],value)
  collision=now.replace(b'MMEAlerts_SNDR_SlowSlaps',b'MMEAlerts_SNDR_WrongName');self.assertEqual(len(collision),len(now))
  with self.assertRaisesRegex(AssertionError,'collision'):build(collision)
 def test_npc_multiplier_before_final_cap(self):
  self.settings['movementSoundNPCVolume']=50
  self.assertEqual(self.ns['GainForActor'](0,False,True),.25)
  self.assertEqual(self.ns['Gain'](0,False),.5)
  self.settings.update(movementSound0Volume=200,reactionSoundVolume=200)
  self.assertEqual(self.ns['GainForActor'](0,False,True),1)
  self.settings['movementSoundNPCVolume']=0
  self.assertEqual(self.ns['GainForActor'](0,False,True),0)
  self.settings['movementSoundNPCVolume']=200
  self.assertEqual(self.ns['GainForActor'](0,True,True),1)
 def test_four_assets_and_marker_links(self):
  local={struct.unpack_from('<I',r,12)[0]&0xffffff:r for r in records((ROOT/'MMEAlert.esp').read_bytes())}
  for descriptor,marker,label,filename in ROUTES:
   d=dict(subrecords(local[descriptor][24:]));m=dict(subrecords(local[marker][24:]));self.assertEqual(m[b'SDSC'],local[descriptor][12:16]);self.assertEqual(d[b'LNAM'][1]&0x38,8)
   path=d[b'ANAM'].rstrip(b'\0').decode().replace('\\','/');self.assertEqual(path,'fx/MMESkyrimNetBridge/Movement Loops/'+filename)
   with wave.open(str(ROOT/'assets/sounds/Movement Loops'/filename),'rb') as w:
    self.assertEqual((w.getnchannels(),w.getsampwidth(),w.getframerate()),(1,2,44100));self.assertTrue(0<w.getnframes()/w.getframerate()<=60);a=array.array('h',w.readframes(w.getnframes()));self.assertLessEqual(abs(a[0]-a[-1]),max(abs(a[i]-a[i-1]) for i in range(1,len(a))));self.assertLess(max(abs(v) for v in a),32767)
 def test_resolver_matches_authored_markers(self):
  catalog=json.loads((ROOT/'assets/sounds/Movement Loops/catalog.json').read_text())['sounds']
  self.ns['MMEExtensionsNative']=NS(GetMovementSoundForm=lambda i:next(((int(e['marker'],16),'MMEAlert.esp') for e in catalog if e['id']==i),None))
  exec(translate('Resolve','choice',SOURCE.replace(' as Sound','')),self.ns)
  self.assertIsNone(self.ns['Resolve'](0))
  for entry in catalog:
   if not entry.get('retired',False):self.assertEqual(self.ns['Resolve'](entry['id']),(int(entry['marker'],16),'MMEAlert.esp'))
 def test_unrelated_record_groups_are_byte_identical(self):
  def groups(data):
   pos=24+struct.unpack_from('<I',data,4)[0];result={}
   while pos<len(data):
    self.assertEqual(data[pos:pos+4],b'GRUP');size=struct.unpack_from('<I',data,pos+4)[0];result[data[pos+8:pos+12]]=data[pos:pos+size];pos+=size
   return result
  old=groups(subprocess.check_output(['git','show','HEAD:MMEAlert.esp'],cwd=ROOT));now=groups((ROOT/'MMEAlert.esp').read_bytes())
  self.assertEqual(set(old),set(now))
  for signature in set(old)-{b'SNDR',b'SOUN'}:self.assertEqual(now[signature],old[signature],signature)
 def test_existing_guards_and_notifications_remain(self):
  s=(ROOT/'Source/Scripts/MMEAlertsController.psc').read_text();self.assertIn('MMEMovementSounds.Configure(MovementSlapPlayer, baseRoute, False)',s);self.assertIn('GetMovementAudioInstance',s)
  for guard in ['IsDhlpSuspended','IsMMEMilking','IsActorActive','IsActorInScene','MovementSlapGeneration','MovementSlapSession']:self.assertIn(guard,s)
  notification=s.split('Function TryMovementSlapNotification()')[1];self.assertIn('<= milkMaximum * 0.5',notification)
  m=(ROOT/'Source/Scripts/MMEAlertsMCM.psc').read_text();self.assertIn('SetSliderDialogInterval(5.0)',m);self.assertIn('Event OnOptionMenuAccept(Int option, Int index)',m);self.assertIn('index >= soundIDs.Length',m)
if __name__=='__main__':unittest.main()
