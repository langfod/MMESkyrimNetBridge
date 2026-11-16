"""Validate addon composition and exercise production Papyrus publisher boundaries."""
from pathlib import Path
from types import SimpleNamespace as NS
import hashlib,json,re,sys,unittest,xml.etree.ElementTree as ET
from test_tentacle_tiers import translate
ROOT=Path(__file__).resolve().parents[1]
class FullnessAddon(unittest.TestCase):
 def test_only_selected_idle_assets(self):
  addon=ROOT/'fomod/choices/milk-fullness-idles'
  manifest=json.loads((ROOT/'tools/fullness-idle-assets.json').read_text())
  self.assertEqual(len(list(addon.rglob('*.hkx'))),4)
  self.assertFalse(list(addon.rglob('*.esp')))
  for item in manifest:
   path=addon/item['destination'];self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(),item['sha256'])
   self.assertIn(path.name,['mt_idle.hkx','sneakmtidle.hkx'])
 def test_priority_chance_and_no_modesty_dependency(self):
  configs=list((ROOT/'fomod/choices/milk-fullness-idles').rglob('config.json'))
  subs=[json.loads(p.read_text()) for p in configs if 'priority' in json.loads(p.read_text())]
  self.assertEqual(len(subs),4)
  self.assertEqual(len({c['priority'] for c in subs}),4)
  for c in subs:
   self.assertTrue(9001005<c['priority']<2123100913)
   self.assertTrue(c['interruptible']);self.assertTrue(c['replaceOnLoop'])
   rule=c['conditions'][-1];self.assertEqual(rule['condition'],'OR')
   self.assertEqual(rule['Conditions'][0]['condition'],'MMEFullMilkIdle')
   chance=rule['Conditions'][1]['Conditions'][1]
   self.assertEqual(chance['Numeric value']['value'],.5)
   self.assertFalse(chance['State']['shouldResetOnLoopOrEcho'])
   self.assertNotIn('Modesty_Keyword',json.dumps(c));self.assertNotIn('SexLabAroused',json.dumps(c))
 def test_normal_and_shield_guards_are_exclusive(self):
  root=ROOT/'fomod/choices/milk-fullness-idles/Meshes/actors/character/animations/OpenAnimationReplacer/MME_FullnessIdles'
  for folder in ['Standing','StandingShield','Sneaking','SneakingShield']:
   c=json.loads((root/folder/'config.json').read_text())['conditions']
   shield=next(x for x in c if x['condition']=='IsEquippedType')
   self.assertEqual(shield['Type']['value'],11)
   self.assertEqual(shield['negated'],not folder.endswith('Shield'))
   self.assertTrue(next(x for x in c if x['condition']=='IsWeaponDrawn')['negated'])
 def test_fomod_and_marker(self):
  root=ET.parse(ROOT/'fomod/ModuleConfig.xml').getroot()
  folder=next(x for x in root.iter('folder') if x.get('source')=='fomod/choices/milk-fullness-idles')
  self.assertEqual(folder.get('destination'),'')
  marker=ROOT/'fomod/choices/milk-fullness-idles/SKSE/Plugins/StorageUtilData/MMEAlerts/FullnessIdleAddon.json'
  self.assertTrue(json.loads(marker.read_text())['installed'])
 def test_publisher_never_reads_milk_for_nonmaids(self):
  source=(ROOT/'Source/Scripts/MMEFullnessState.psc').read_text()
  source=re.sub(r'\s*MMELog\.MasterDiagnostic\([^\n]*\)', '\n        Trace("log")',source)
  source=re.sub(r'\s*MMELog\.Alarm\([^\n]*\)', '\n                Alarm()',source)
  for maid,current,maximum in [(False,3.,4.),(True,3.,4.),(True,0.,4.),(True,4.,8.)]:
   calls=[];reads=[];alarms=[]
   actor=NS(Is3DLoaded=lambda:True)
   ns={'Quest':NS(GetQuest=lambda name:object()),'MilkQUEST':lambda x:x,'MMEExtensionsNative':NS(GetFullnessEpoch=lambda:5,PublishFullnessState=lambda *args:calls.append(args) or -2),'MMEAlertsController':NS(IsExtensionsEnabled=lambda:True),'MMEArmorScript':NS(IsValidMilkMaid=lambda *args:maid),'StorageUtil':NS(HasFloatValue=lambda *a:True,GetFloatValue=lambda a,k,d:reads.append(k) or (current if k.endswith('MilkCount') else maximum),UnsetIntValue=lambda *a:None),'MMEAnimationSafety':NS(GetStartBlockReason=lambda *a:''),'JsonUtil':NS(GetFloatValue=lambda *a:15.),'Alarm':lambda:alarms.append(True)}
   exec(translate('Refresh','target',source),ns);ns['Refresh'](actor)
   self.assertEqual(reads!=[],maid)
   self.assertEqual(calls[0][2:4],(current,maximum) if maid else (-1.,-1.))
   self.assertEqual(calls[0][-1],35.)
   self.assertFalse(alarms)
 def test_cache_hooks_and_api_do_not_depend_on_sound_toggle(self):
  source=(ROOT/'Source/Scripts/MMEFullnessState.psc').read_text()
  self.assertNotIn('enableMovement',source)
  controller=(ROOT/'Source/Scripts/MMEAlertsController.psc').read_text()
  self.assertIn('MMEFullnessState.Observe(nearbyActors)',controller)
  debug=(ROOT/'Source/Scripts/MMEDebug.psc').read_text()
  for actor in ['BFSource','BFDrinker']:
   self.assertIn('MMEFullnessState.Block('+actor+', "bf:" + BFRequest, True)',debug)
  for actor in ["fullnessSource","fullnessDrinker"]:
   self.assertIn("MMEFullnessState.Block("+actor+", fullnessOwner, False)",debug)
  terminal=debug.split("Function BFTerminal(",1)[1]
  self.assertLess(terminal.index("Actor fullnessSource = BFSource"),terminal.index("PublishBreastfeedingStage"))
  api=(ROOT/'Source/Scripts/MMEExtensionsAPI.psc').read_text()
  for name in ['GetMilkFullnessState','GetMilkFullnessPercent','IsMilkFullnessStateValid','GetMilkFullnessSnapshot','GetMilkFullnessAgeSeconds']:
   self.assertIn('Function '+name+'(',api)
if __name__=='__main__':unittest.main(testRunner=unittest.TextTestRunner(stream=sys.stdout))
