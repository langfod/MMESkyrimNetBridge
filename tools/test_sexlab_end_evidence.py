from pathlib import Path
import re,sys,unittest
from types import SimpleNamespace as NS
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
from test_tentacle_tiers import translate
S=(ROOT/'Source/Scripts/MMEDebug.psc').read_text()
class EndingEvidence(unittest.TestCase):
 def test_end_outcomes_preserve_cancellation_and_missing_evidence(self):
  source=S.replace('Event OnSexLabBreastfeedingEnd(', 'Function OnSexLabBreastfeedingEnd(').replace('MMEBreastfeedingSession worker =', 'Actor worker =').replace('WorkerForThread(threadIDText as Int)', 'WorkerForThread(int(threadIDText))')
  start=source.index('Function OnSexLabBreastfeedingEnd(')
  end=source.index('EndEvent',start)
  source=source[:end]+'EndFunction'+source[end+8:]
  for ending,cancelled,expected,reason in [(True,False,True,'SexLab scene ended'),(False,False,False,'SexLab ended without verified ending callback'),(True,True,False,'SexLab scene ended after cancellation')]:
   outcomes=[];traces=[]
   ns=dict(IsGroupSession=lambda:True,PendingSexLabBreastfeedingAnimationThreadID=-1,BFIsBusy=lambda:True,BFBackend='Standard SexLab',BFThread=0,BFEnding=ending,BFCancelled=cancelled,ActiveSexLabSemanticIntent='',ActiveSexLabIntentThreadID=-1,BFTraceSexLabBoundary=lambda *a:traces.append(a),BFTerminal=lambda *a:outcomes.append(a))
   exec(translate('OnSexLabBreastfeedingEnd','eventName, threadIDText, numArg, sender',source),ns)
   ns['OnSexLabBreastfeedingEnd']('AnimationEnd','0',0,None)
   self.assertEqual([(expected,reason)],outcomes)
   self.assertEqual([('end received',0)],traces)
if __name__=='__main__':unittest.main()
