from pathlib import Path
import unittest
R=Path(__file__).resolve().parents[1]
S=(R/'Source/MMECompatibilityOverrides/MilkLactacidScr.psc').read_text()
class Contracts(unittest.TestCase):
 def test_conversion_and_reaction_order(self):
  ostim=(R/'fomod/choices/ostim-only/Source/Scripts/MilkLactacidScr.psc').read_text()
  for source in (S,ostim):
   with self.subTest(backend=source is ostim):
    sequence = [
     '(MilkQ.MakeMilkMaid).Show()', 'If ButtonPressed != 0',
     'StorageUtil.AdjustIntValue(akTarget, "MME.Lactacid.Declines", 1)',
     'if akTarget == PlayerREF || ButtonPressed == 0', 'MilkQ.AssignSlotMaid(akTarget)',
     'MME_Storage.changeLactacidCurrent(akTarget, 1)', 'If MilkQ.MilkMaid.Find(akTarget) < 0',
     'Return', 'MMEActorPreparation.BeginSocial', 'Debug.SendAnimationEvent(akTarget,"ZaZAPCHorFd")',
     'Debug.SendAnimationEvent(akTarget,"IdleForceDefaultState")', 'akTarget.Setunconscious(false)',
    ]
    offset=0
    for token in sequence:
     offset=source.index(token,offset)+len(token)
 def test_safe_voice_cleanup_and_events(self):
  helper=S.split('Function MMEExtPlayVoiceSafe(',1)[1].split('EndFunction',1)[0]
  self.assertRegex(helper,r'If voice == None\s+MMEExtPlayVoiceFallback[^\n]+\s+Return\s+EndIf')
  self.assertLess(helper.index('If voice == None'),helper.index('voice.Moan('))
  for token in ['StorageUtil.UnsetIntValue','StorageUtil.GetIntValue','MMELog.Alarm(','akTarget.Setunconscious(false)','Game.EnablePlayerControls()']:self.assertIn(token,S)
  for event in ['PlayerOrgasmStart','PlayerOrgasmEnd']:self.assertIn('MilkQ.SendModEvent("'+event+'")',S)
 def test_ostim_has_no_sexlab_calls(self):
  s=(R/'fomod/choices/ostim-only/Source/Scripts/MilkLactacidScr.psc').read_text()
  self.assertNotRegex(s,r'sslBaseVoice|\.SexLab\.')
  self.assertIn('MMEExtPlayVoiceFallback(akTarget, "OStim-only presentation")',s)
  self.assertEqual(s.count('MilkQ.SendModEvent('),2)
if __name__=='__main__':unittest.main()
