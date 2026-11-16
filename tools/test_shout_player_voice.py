"""Execute production timing, correlation and duplicate-reply gates."""
from pathlib import Path
from types import SimpleNamespace as NS
import re,unittest
from test_tentacle_tiers import translate
R=Path(__file__).resolve().parents[1]
D=(R/'Source/Scripts/MMEDebug.psc').read_text(encoding='utf-8')
V=(R/'Source/Scripts/MMEAlertsSkyrimNet.psc').read_text(encoding='utf-8')
class Tests(unittest.TestCase):
 def setUp(self):
  self.now=10.;self.epoch=7;self.enabled=True;self.busy='';self.queued=[];self.spoken=[];self.alarms=[]
  self.player=NS(IsInCombat=lambda:False);self.npc=object()
  self.ns=dict(BFCaller='Shout',BFCancelled=False,BFEpoch=7,BFRequest=1000001,BFState='started',BFSource=self.player,BFDrinker=self.npc,
   BFPlayerReplyTag='',BFPlayerReplyState=0,BFPlayerReplyAfterScene=False,BFPlayerReplyExpiresAt=0.,
   Game=NS(GetPlayer=lambda:self.player),Quest=NS(GetQuest=lambda *a:'milk'),
   MMEExtensionsNative=NS(GetMovementSlapSession=lambda:self.epoch),Utility=NS(GetCurrentRealTime=lambda:self.now),
   StringUtil=NS(Find=lambda s,q:s.find(q),GetLength=len,Substring=lambda s,start:s[start:]),
   MMEShoutBreastfeedingBridge=NS(Safe=lambda a:True,Alarm=lambda *a:self.alarms.append(a)),
   MMEAnimationSafety=NS(GetStartBlockReason=lambda *a:self.busy),
   MMEAlertsSkyrimNet=NS(IsShoutPlayerVoiceEnabled=lambda:self.enabled,QueueShoutPlayerLine=lambda *a:self.queued.append(a) or True,PlayShoutPlayerLine=lambda *a:self.spoken.append(a) or True))
  source=re.sub(r'(?m)^\s*MMELog\.[^\n]+','',D).replace(' + BFEpoch + "_" + BFRequest',' + str(BFEpoch) + "_" + str(BFRequest)')
  globals_=', '.join(k for k in self.ns if k.startswith('BF'))
  for name,args in [('IsShoutPlayerReplyCurrent','afterScene'),('QueueShoutPlayerReaction','afterScene'),('HandleShoutPlayerLine','response, success')]:
   lines=translate(name,args,source).splitlines();lines.insert(1,'    global '+globals_);exec('\n'.join(lines),self.ns)
 def queue(self,after=False):self.ns['QueueShoutPlayerReaction'](after)
 def reply(self,text='A cheeky sip of trouble!'):
  self.ns['HandleShoutPlayerLine'](self.ns['BFPlayerReplyTag']+'|'+text,1)
 def test_offering_plays_only_once_and_strips_transport_tag(self):
  self.queue();self.reply();self.reply();self.assertEqual(1,len(self.spoken));self.assertEqual('A cheeky sip of trouble!',self.spoken[0][0]);self.assertEqual(2,self.ns['BFPlayerReplyState'])
 def test_player_drinker_waits_for_successful_completion(self):
  self.ns.update(BFSource=self.npc,BFDrinker=self.player)
  self.queue();self.queue(True);self.assertEqual([],self.queued)
  self.ns['BFState']='completed';self.queue(True);self.assertEqual('player_suckles_npc',self.queued[0][1]);self.reply();self.assertEqual(1,len(self.spoken))
 def test_old_reply_does_not_consume_new_request(self):
  self.queue();self.ns['HandleShoutPlayerLine']('MME_SHOUT_7_999999|old',1)
  self.assertEqual(1,self.ns['BFPlayerReplyState']);self.reply();self.assertEqual(1,len(self.spoken))
 def test_cancellation_and_load_and_toggle_suppress_pending(self):
  for key,value in [('BFCancelled',True),('BFState','aborted')]:
   self.setUp();self.queue();self.ns[key]=value;self.reply();self.assertEqual([],self.spoken)
  self.setUp();self.queue();self.epoch=8;self.reply();self.assertEqual([],self.spoken)
  self.setUp();self.queue();self.enabled=False;self.reply();self.assertEqual([],self.spoken)
 def test_expired_or_post_scene_start_reply_is_not_spoken(self):
  self.queue();self.now=101.;self.reply();self.assertEqual([],self.spoken)
  self.setUp();self.queue();self.ns['BFState']='completed';self.reply();self.assertEqual([],self.spoken)
 def test_malformed_packets_do_not_reach_tts(self):
  for line in ['', 'x'*241, 'first\nsecond', 'MME_SHOUT_bad']:
   self.setUp();self.queue();self.reply(line);self.assertEqual([],self.spoken)
 def test_new_animation_blocks_deferred_reply(self):
  self.ns.update(BFSource=self.npc,BFDrinker=self.player,BFState='completed');self.queue(True);self.busy='new external scene';self.reply();self.assertEqual([],self.spoken)
 def test_private_player_endpoints_and_no_npc_fallback(self):
  body=V.split('Bool Function QueueShoutPlayerLine(',1)[1].split('; Explicit source speaker:',1)[0]
  self.assertIn('OnShoutPlayerLine',body);self.assertIn('TriggerPlayerTTS(line)',body)
  self.assertNotIn('DirectNarration(',body);self.assertNotIn('TransformDialogue(',body)
  self.assertIn('IsPlayerTTSFinished()',body)
if __name__=='__main__':unittest.main()
