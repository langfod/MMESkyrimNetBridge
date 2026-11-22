"""Run the production learning/migration functions against retained player state."""
from pathlib import Path
from types import SimpleNamespace as NS
import re,unittest
from test_tentacle_tiers import translate
ROOT=Path(__file__).resolve().parents[1]
SOURCE=(ROOT/'Source/Scripts/MMEShoutBreastfeedingBridge.psc').read_text()
class Harness:
 def __init__(self,owned=(),unlocked=(),enabled=True,learning=True,source=SOURCE):
  self.owned=set(owned);self.unlocked=set(unlocked);self.calls=[];self.messages=[];self.enabled=enabled;self.learning=learning
  player=NS(HasSpell=lambda f:f in self.owned,AddShout=lambda f:self.add(f),RemoveSpell=lambda f:self.owned.discard(f));self.player=player
  forms={0x9E1:'legacy',0xB00:'voice',0xB01:'one',0xB02:'two',0xB03:'three'}
  ns={'Game':NS(GetPlayer=lambda:player,GetFormFromFile=lambda i,*_:forms.get(i),IsWordUnlocked=lambda w:w in self.unlocked,TeachWord=lambda w:self.calls.append(('teach',w)),UnlockWord=lambda w:self.unlock(w)),
      'IsEnabled':lambda:self.enabled,'Alarm':lambda *a:self.calls.append(('alarm',a[-1])),
      'JsonUtil':NS(GetIntValue=lambda p,k,d=1:int(self.learning) if k=='enableShoutBreastfeedingLearning' else d),
      'MMETextPool':NS(Pick=lambda *a:'learned'),'Debug':NS(Notification=lambda text:self.messages.append(text))}
  ns["MMELocalization"]=NS(Text=lambda text:text)
  self.level=0;self.flags={}
  ns.update(MME_Storage=NS(getMaidLevel=lambda a:self.level),StorageUtil=NS(SetIntValue=lambda a,k,v:self.flags.update({k:v}),GetIntValue=lambda a,k,d:self.flags.get(k,d)))
  source=source.replace('(i + 1) +', 'str(i + 1) +')
  source=re.sub(r'(?m)^([ \t]*)MMELog\.[^\n]+',r'\1pass',source)
  source=source.replace('If repairedWords > 0 || !alreadyOwned\n    EndIf','')
  for kind in ['Spell','Shout','WordOfPower']:
   source=re.sub(r'(?m)^(\s*)'+kind+r' (\w+) =',r'\1Actor \2 =',source).replace(' as '+kind,'')
  for name,args in [('GrantShout','count=3,notifyPlayer=False'),('SyncLearnedWords',''),('MigrateLearnedShout',''),('LearnFromMilkDrink','drinker,drinkKind')]:exec(translate(name,args,source),ns)
  self.ns=ns
 def add(self,f):self.calls.append(('add',f));self.owned.add(f)
 def unlock(self,w):self.calls.append(('unlock',w));self.unlocked.add(w)
 def migrate(self):self.ns['MigrateLearnedShout']()
class LearningReload(unittest.TestCase):
 def test_two_loads_of_learned_shout_are_silent(self):
  h=Harness(['voice'],['one','two','three']);h.migrate();h.migrate();self.assertEqual(h.calls,[]);self.assertEqual(h.messages,[])
 def test_load_preserves_already_earned_words(self):
  h=Harness(['voice'],['one','three']);h.migrate();h.migrate();self.assertEqual(h.calls,[])
 def test_first_drink_grants_once_and_later_load_is_silent(self):
  h=Harness();h.ns['LearnFromMilkDrink'](h.player,3);self.assertEqual(len(h.calls),7);self.assertEqual(h.messages,['learned']);h.calls.clear();h.migrate();h.ns['LearnFromMilkDrink'](h.player,1);self.assertEqual(h.calls,[]);self.assertEqual(h.messages,['learned'])
 def test_master_off_blocks_migration_and_direct_grant(self):
  h=Harness(['legacy'],enabled=False);h.migrate();self.assertFalse(h.ns['GrantShout']());self.assertEqual(h.calls,[]);self.assertEqual(h.owned,{'legacy'})
 def test_master_off_blocks_learning_until_reenabled(self):
  h=Harness(enabled=False);h.ns['LearnFromMilkDrink'](h.player,1);self.assertEqual(h.calls,[]);h.enabled=True;h.ns['LearnFromMilkDrink'](h.player,1);self.assertIn('voice',h.owned)
 def test_learning_toggle_prevents_drink_grant(self):
  h=Harness(learning=False);h.ns['LearnFromMilkDrink'](h.player,1);self.assertEqual(h.calls,[])
 def test_legacy_migration_preserves_known_words(self):
  h=Harness(['legacy'],['one','two','three']);h.migrate();h.migrate();self.assertEqual(h.calls,[('add','voice')]);self.assertEqual(h.owned,{'voice'})
 def test_level_ten_before_drink_and_no_reaward(self):
  h=Harness();h.level=10;h.migrate();self.assertEqual(h.unlocked,set())
  h.level=2;h.ns['LearnFromMilkDrink'](h.player,1);self.assertEqual(h.unlocked,{'one','two','three'})
  h.calls.clear();h.migrate();h.ns['LearnFromMilkDrink'](h.player,1);self.assertEqual(h.calls,[])
 def test_drink_then_level_five_then_ten(self):
  h=Harness();h.ns['LearnFromMilkDrink'](h.player,1)
  for level,count in [(4,3),(5,3),(9,3),(10,3)]:
   h.level=level;h.migrate();self.assertEqual(len(h.unlocked),count)
if __name__=='__main__':unittest.main()
