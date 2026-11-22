using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Records;
using Mutagen.Bethesda.Skyrim;
using Mutagen.Bethesda.Plugins.Binary.Parameters;

if(args.Length!=2) throw new ArgumentException("shout-core-builder <MMEAlert.esp> <separate verified output MMEAlert.esp>");
var input=Path.GetFullPath(args[0]);var output=Path.GetFullPath(args[1]);
if(input==output || Path.GetFileName(input)!="MMEAlert.esp" || Path.GetFileName(output)!="MMEAlert.esp") throw new Exception("Separate MMEAlert output required");
var mod=SkyrimMod.CreateFromBinary(input,SkyrimRelease.SkyrimSE);
var original=mod.EnumerateMajorRecords().ToDictionary(x=>x.FormKey);
var effectKey=new FormKey(mod.ModKey,0x9E0);var powerKey=new FormKey(mod.ModKey,0x9E1);
foreach(var (key,id) in new[]{(effectKey,"MMEExt_BreastfeedingShoutEffect"),(powerKey,"MMEExt_BreastfeedingShout")})
 if(original.TryGetValue(key,out var occupied) && occupied.EditorID!=id) throw new Exception("Occupied reserved ID: "+key);
var effect=mod.MagicEffects.SingleOrDefault(x=>x.FormKey==effectKey);
if(effect==null){effect=new MagicEffect(effectKey,SkyrimRelease.SkyrimSE);mod.MagicEffects.Add(effect);}
effect.EditorID="MMEExt_BreastfeedingShoutEffect";effect.Name="Breastfeeding Shout";
effect.CastType=CastType.FireAndForget;effect.TargetType=TargetType.TargetActor;
effect.Archetype=new MagicEffectArchetype {Type=MagicEffectArchetype.TypeEnum.Script,ActorValue=ActorValue.None};
effect.MagicSkill=ActorValue.None;effect.ResistValue=ActorValue.None;
effect.BaseCost=0;effect.Flags=MagicEffect.Flag.NoMagnitude|MagicEffect.Flag.NoArea;
// Vanilla voice targeting only; no external animation or asset reference.
effect.Projectile.SetTo(FormKey.Factory("07331D:Skyrim.esm"));
effect.VirtualMachineAdapter=new VirtualMachineAdapter {Version=5,ObjectFormat=2};
effect.VirtualMachineAdapter.Scripts.Add(new ScriptEntry {Name="MMEBreastfeedingShoutEffect"});
var spell=mod.Spells.SingleOrDefault(x=>x.FormKey==powerKey);
if(spell==null){spell=new Spell(powerKey,SkyrimRelease.SkyrimSE);mod.Spells.Add(spell);}
spell.EditorID="MMEExt_BreastfeedingShout";spell.Name="Breastfeeding Shout";
spell.Description="Begin breastfeeding with your voice. Stand to drink; sneak to offer. Learn by drinking milk.";
spell.Type=SpellType.LesserPower;spell.CastType=CastType.FireAndForget;spell.TargetType=TargetType.TargetActor;
spell.EquipmentType=new FormLinkNullable<IEquipTypeGetter>(FormKey.Factory("025BEE:Skyrim.esm"));
spell.BaseCost=0;spell.ChargeTime=0;spell.CastDuration=0;
spell.Flags=SpellDataFlag.ManualCostCalc; // Never PCStartSpell: drinking owns learning.
spell.Effects.Clear();spell.Effects.Add(new Effect {BaseEffect=new FormLinkNullable<IMagicEffectGetter>(effectKey),Data=new EffectData {Area=0,Duration=1,Magnitude=0}});
// Distinct custom words have no vanilla Fus/Ro/Dah dialogue or sound links.
// The existing legacy lesser power remains an upgrade relay, never a startup grant.
FormKey Key(uint id) => new(mod.ModKey, id);
void Check(uint id, string editorID) {
 if(original.TryGetValue(Key(id),out var found) && found.EditorID!=editorID) throw new Exception("Occupied group-shout ID: "+Key(id));
}
for(int i=0;i<3;i++) {
 uint wordID=(uint)(0xB01+i), spellID=(uint)(0xB04+i), effectID=(uint)(0xB07+i);
 Check(wordID,"MMEExt_ShoutWord"+(i+1)); Check(spellID,"MMEExt_GroupShoutTier"+(i+1)); Check(effectID,"MMEExt_GroupShoutEffect"+(i+1));
 var word=mod.WordsOfPower.SingleOrDefault(x=>x.FormKey==Key(wordID));
 if(word==null){word=new WordOfPower(Key(wordID),SkyrimRelease.SkyrimSE);mod.WordsOfPower.Add(word);}
 word.EditorID="MMEExt_ShoutWord"+(i+1); word.Name=new[]{"Fus","Ro","Ahhh"}[i];word.Translation=new[]{"Fus","Ro","Ahhh"}[i];
 var fx=mod.MagicEffects.SingleOrDefault(x=>x.FormKey==Key(effectID));
 if(fx==null){fx=new MagicEffect(Key(effectID),SkyrimRelease.SkyrimSE);mod.MagicEffects.Add(fx);}
 fx.EditorID="MMEExt_GroupShoutEffect"+(i+1); fx.Name="Milk Chorus";
 fx.CastType=CastType.FireAndForget;fx.TargetType=i==0?TargetType.TargetActor:TargetType.Self;
 fx.Archetype=new MagicEffectArchetype{Type=MagicEffectArchetype.TypeEnum.Script,ActorValue=ActorValue.None};
 fx.MagicSkill=ActorValue.None;fx.ResistValue=ActorValue.None;fx.BaseCost=0;fx.Flags=MagicEffect.Flag.NoMagnitude|MagicEffect.Flag.NoArea;
 if(i==0)fx.Projectile.SetTo(FormKey.Factory("07331D:Skyrim.esm"));else fx.Projectile.Clear();
 fx.VirtualMachineAdapter=new VirtualMachineAdapter{Version=5,ObjectFormat=2};
 var script=new ScriptEntry{Name="MMEBreastfeedingShoutEffect"};script.Properties.Add(new ScriptIntProperty{Name="Tier",Flags=ScriptProperty.Flag.Edited,Data=i+1});script.Properties.Add(new ScriptBoolProperty{Name="CoreVoice",Flags=ScriptProperty.Flag.Edited,Data=i!=0});fx.VirtualMachineAdapter.Scripts.Add(script);
 var voice=mod.Spells.SingleOrDefault(x=>x.FormKey==Key(spellID));
 if(voice==null){voice=new Spell(Key(spellID),SkyrimRelease.SkyrimSE);mod.Spells.Add(voice);}
 voice.EditorID="MMEExt_GroupShoutTier"+(i+1);voice.Name="Milk Chorus";voice.Type=SpellType.Voice;
 voice.CastType=CastType.FireAndForget;voice.TargetType=fx.TargetType;voice.EquipmentType=new FormLinkNullable<IEquipTypeGetter>(FormKey.Factory("013F44:Skyrim.esm"));
 voice.BaseCost=0;voice.ChargeTime=0;voice.CastDuration=0;voice.Flags=SpellDataFlag.ManualCostCalc;
 voice.Effects.Clear();voice.Effects.Add(new Effect{BaseEffect=new FormLinkNullable<IMagicEffectGetter>(fx.FormKey),Data=new EffectData{Area=0,Duration=1,Magnitude=0}});
}
Check(0xB00,"MMEExt_MilkChorus");
var shout=mod.Shouts.SingleOrDefault(x=>x.FormKey==Key(0xB00));
if(shout==null){shout=new Shout(Key(0xB00),SkyrimRelease.SkyrimSE);mod.Shouts.Add(shout);}
shout.EditorID="MMEExt_MilkChorus";shout.Name="Milk Chorus";
shout.Description="Release a little invitation for your target, a chorus for two pairs, or a forward invitation for four pairs. Stand to drink; sneak to offer.";
shout.WordsOfPower.Clear();
for(int i=0;i<3;i++)shout.WordsOfPower.Add(new ShoutWord{Word=new FormLink<IWordOfPowerGetter>(Key((uint)(0xB01+i))),Spell=new FormLink<ISpellGetter>(Key((uint)(0xB04+i))),RecoveryTime=new[]{5f,10f,15f}[i]});
for(int i=-1;i<5;i++) {
 uint id=i<0?0xB10u:(uint)(0xB11+i);string editor=i<0?"MMEExt_GroupShoutController":"MMEExt_BreastfeedingSession"+(i+1);
 Check(id,editor);var quest=mod.Quests.SingleOrDefault(x=>x.FormKey==Key(id));
 if(quest==null){quest=new Quest(Key(id),SkyrimRelease.SkyrimSE);mod.Quests.Add(quest);}
 quest.EditorID=editor;quest.Name=editor;quest.Flags=Quest.Flag.StartGameEnabled;quest.Priority=10;
 quest.VirtualMachineAdapter=new QuestAdapter{Version=5,ObjectFormat=2,ExtraBindDataVersion=2};
 var script=new ScriptEntry{Name=i<0?"MMEGroupShoutController":"MMEBreastfeedingSession"};
 if(i>=0)script.Properties.Add(new ScriptIntProperty{Name="Slot",Flags=ScriptProperty.Flag.Edited,Data=i+1});
 quest.VirtualMachineAdapter.Scripts.Add(script);
}
// Own the temporary AI hold: vanilla HoldPosition, current location, no weapon
// drawing, no sandbox/furniture and combat still interrupts. Never depend on SL.
Check(0xB16,"MMEExt_ShoutPreparationHold");
if(!mod.Packages.Any(x=>x.FormKey==Key(0xB16))) {
 using var vanilla=SkyrimMod.CreateFromBinaryOverlay(@"E:\Steam\steamapps\common\Skyrim Special Edition\Data\Skyrim.esm",SkyrimRelease.SkyrimSE);
 var hold=vanilla.Packages.Single(x=>x.FormKey.ID==0xA6854).Duplicate(Key(0xB16));
 hold.EditorID="MMEExt_ShoutPreparationHold";hold.Flags=0;
 mod.Packages.Add(hold);
}
// Shared calming wind is independent of scene selection.
// Retain vanilla cone mesh and wind sound, without vanilla damage or knockback.
// Private descriptors retain the original randomization, mixer and volume settings.
foreach(var (descriptor, marker, newDescriptor, newMarker) in new[]{
 (0x851u,0x856u,0xFADu,0xFAFu),(0x898u,0x89Bu,0xFAEu,0xFB0u)}) {
 string suffix=marker==0x856u?"Female":"Male";
 string poolID="MMEExt_ChorusFinishPool"+suffix, markerID="MMEExt_ChorusFinish"+suffix;
 Check(newDescriptor,poolID);Check(newMarker,markerID);
 var pool=mod.SoundDescriptors.Single(x=>x.FormKey==Key(descriptor)).Duplicate(Key(newDescriptor));
 pool.EditorID=poolID;
 var files=pool.SoundFiles.Select(f=>Path.GetFileName(f.GivenPath)).ToArray();
 pool.SoundFiles.Clear();
 foreach(var file in files)pool.SoundFiles.Add(new Mutagen.Bethesda.Plugins.Assets.AssetLink<Mutagen.Bethesda.Skyrim.Assets.SkyrimSoundAssetType>(@"fx\MMESkyrimNetBridge\Chorus Finish\"+suffix+@"\"+file));
 var sound=mod.SoundMarkers.Single(x=>x.FormKey==Key(marker)).Duplicate(Key(newMarker));
 sound.EditorID=markerID;sound.SoundDescriptor.SetTo(pool.FormKey);
 mod.SoundDescriptors.Remove(pool.FormKey);mod.SoundDescriptors.Add(pool);
 mod.SoundMarkers.Remove(sound.FormKey);mod.SoundMarkers.Add(sound);
}
Check(0xB17,"MMEExt_ShoutWindProjectile");
Check(0xB18,"MMEExt_ShoutWindEffect");
Check(0xB19,"MMEExt_ShoutWindSpell");
using (var vanilla=SkyrimMod.CreateFromBinaryOverlay(@"E:\Steam\steamapps\common\Skyrim Special Edition\Data\Skyrim.esm",SkyrimRelease.SkyrimSE)) {
 // Reuse Skyrim's four voice-power delivery slots and shipped voice recordings.
 // The long ending borrows the two-word release ("Ro"), leaving the last beat for MME.
 uint[] topics={0x13E01,0x13E00,0x13DFF,0x13DFE};
 uint[] lines={0x13E03,0x13E04,0x13E05,0x13E05};
 for(int i=0;i<topics.Length;i++){
  uint topicId=(uint)(0xFA5+i), infoId=(uint)(0xFA9+i);
  string editor="MMEExt_ShoutVoice"+i;
  Check(topicId,editor);
  var template=vanilla.DialogTopics.Single(t=>t.FormKey.ID==topics[i]);
  var topic=template.Duplicate(Key(topicId));
  topic.EditorID=editor;
  topic.Name=null;
  topic.Responses.Clear();
  var oldInfo=mod.DialogTopics.SingleOrDefault(t=>t.FormKey==Key(topicId))?.Responses.SingleOrDefault();
  if(original.ContainsKey(Key(infoId)) && oldInfo?.FormKey!=Key(infoId))throw new Exception("Occupied shout INFO "+Key(infoId));
  var info=new DialogResponses(Key(infoId),SkyrimRelease.SkyrimSE);
  info.ResponseData.SetTo(new FormKey(vanilla.ModKey,lines[i]));
  info.Topic.SetTo(topic.FormKey);
  var equipped=new GetEquippedShoutConditionData();
  equipped.Shout.Link.SetTo(Key(0xB00));
  info.Conditions.Add(new ConditionFloat{ComparisonValue=1,Data=equipped});
  topic.Responses.Add(info);
  mod.DialogTopics.Remove(topic.FormKey);mod.DialogTopics.Add(topic);
 }
 Check(0xFA4,"MMEExt_SelectedPairPink");
 var cue=vanilla.EffectShaders.Single(x=>x.FormKey.ID==0xFE68C).Duplicate(Key(0xFA4));
 cue.EditorID="MMEExt_SelectedPairPink";
 var pink=System.Drawing.Color.FromArgb(255,255,112,178);
 cue.EdgeColor=cue.EdgeEffectColor=pink;
 cue.FillColorKey1=cue.FillColorKey2=cue.FillColorKey3=pink;
 cue.ColorKey1=cue.ColorKey2=cue.ColorKey3=pink;
 mod.EffectShaders.Remove(cue.FormKey);
 mod.EffectShaders.Add(cue);
 var wind=vanilla.Projectiles.Single(x=>x.FormKey.ID==0x14000).Duplicate(Key(0xB17));
 wind.EditorID="MMEExt_ShoutWindProjectile";wind.ImpactForce=0;wind.Range=2000;wind.ConeSpread=15;wind.Explosion.Clear();
 mod.Projectiles.Remove(Key(0xB17));mod.Projectiles.Add(wind);
 var fx=new MagicEffect(Key(0xB18),SkyrimRelease.SkyrimSE) {
  EditorID="MMEExt_ShoutWindEffect",Name="Ceremonial Wind",CastType=CastType.FireAndForget,TargetType=TargetType.Aimed,
  Archetype=new MagicEffectArchetype {Type=MagicEffectArchetype.TypeEnum.Calm,ActorValue=ActorValue.Aggression},
  MagicSkill=ActorValue.None,ResistValue=ActorValue.None,BaseCost=0,
  Flags=MagicEffect.Flag.NoHitEvent|MagicEffect.Flag.NoArea|MagicEffect.Flag.HideInUI
 };
 fx.Projectile.SetTo(wind.FormKey);
 fx.Sounds = new();
 foreach(var sound in vanilla.MagicEffects.Single(x=>x.FormKey.ID==0x7F82F).Sounds ?? throw new Exception("Vanilla Fus wind sound missing"))fx.Sounds.Add(sound.DeepCopy());
 mod.MagicEffects.Remove(Key(0xB18));mod.MagicEffects.Add(fx);
 var visual=new Spell(Key(0xB19),SkyrimRelease.SkyrimSE) {EditorID="MMEExt_ShoutWindSpell",Name="Ceremonial Wind",Type=SpellType.Spell,CastType=CastType.FireAndForget,TargetType=TargetType.Aimed,BaseCost=0,Flags=SpellDataFlag.ManualCostCalc};
 visual.Effects.Add(new Effect {BaseEffect=new FormLinkNullable<IMagicEffectGetter>(fx.FormKey),Data=new EffectData {Area=0,Duration=60,Magnitude=65535}});
 mod.Spells.Remove(Key(0xB19));mod.Spells.Add(visual);
}
mod.ModHeader.Stats.NextFormID=Math.Max(mod.ModHeader.Stats.NextFormID,0xFB1u);
Directory.CreateDirectory(Path.GetDirectoryName(output)!);
mod.WriteToBinary(output,new BinaryWriteParameters {MastersListContent=MastersListContentOption.NoCheck,MastersListOrdering=MastersListOrderingOption.NoCheck});
var check=SkyrimMod.CreateFromBinary(output,SkyrimRelease.SkyrimSE);
var actual=check.EnumerateMajorRecords().ToDictionary(x=>x.FormKey);
bool Owned(FormKey key) => key.ModKey==mod.ModKey && ((key.ID>=0xFA4&&key.ID<=0xFB0)||key==effectKey||key==powerKey||(key.ID>=0xB00&&key.ID<=0xB09)||(key.ID>=0xB10&&key.ID<=0xB19));
foreach(var (key,record) in original)
 if(!Owned(key) && (!actual.ContainsKey(key)||!record.Equals(actual[key])))throw new Exception("Unrelated record changed: "+key);
if(!mod.ModHeader.MasterReferences.Select(x=>x.Master).SequenceEqual(check.ModHeader.MasterReferences.Select(x=>x.Master))) throw new Exception("Masters changed");
var verifiedWind=check.Projectiles.Single(x=>x.FormKey==Key(0xB17));
var verifiedWindEffect=check.MagicEffects.Single(x=>x.FormKey==Key(0xB18));
if(verifiedWind.ImpactForce!=0 || !verifiedWind.Explosion.IsNull || verifiedWindEffect.Flags.HasFlag(MagicEffect.Flag.Hostile) || verifiedWindEffect.Flags.HasFlag(MagicEffect.Flag.Detrimental) || (verifiedWindEffect.Archetype as MagicEffectArchetype)?.Type!=MagicEffectArchetype.TypeEnum.Calm)throw new Exception("Invalid calming wind");
if(check.Shouts.Single(x=>x.FormKey==Key(0xB00)).WordsOfPower.Count!=3)throw new Exception("Missing charge tier");
for(int i=0;i<3;i++) {
 var fx=check.MagicEffects.Single(x=>x.FormKey==Key((uint)(0xB07+i)));
 var properties=fx.VirtualMachineAdapter!.Scripts.Single().Properties;
 if(properties.OfType<ScriptIntProperty>().Single(x=>x.Name=="Tier").Data!=i+1 || properties.OfType<ScriptBoolProperty>().Single(x=>x.Name=="CoreVoice").Data!=(i!=0) || properties.Any(x=>!x.Flags.HasFlag(ScriptProperty.Flag.Edited)))throw new Exception("Tier VMAD initialization mismatch");
}
for(int i=0;i<5;i++) {
 var slot=check.Quests.Single(x=>x.FormKey==Key((uint)(0xB11+i))).VirtualMachineAdapter!.Scripts.Single().Properties.OfType<ScriptIntProperty>().Single();
 if(slot.Data!=i+1 || !slot.Flags.HasFlag(ScriptProperty.Flag.Edited))throw new Exception("Worker slot initialization mismatch");
}
foreach(var voice in check.Spells.Where(x=>x.FormKey.ModKey==mod.ModKey&&x.FormKey.ID>=0xB04&&x.FormKey.ID<=0xB06))
 if(voice.Effects.Count!=1||voice.Effects[0].BaseEffect.FormKey.ModKey!=mod.ModKey)throw new Exception("Vanilla effect leaked into shout");
if(check.EnumerateFormLinks().Any(x=>x.FormKey.ModKey.FileName.String.Equals("suckbreasts_shout.esp",StringComparison.OrdinalIgnoreCase)))throw new Exception("External shout reference");
Console.WriteLine("PASS: three-word owned shout; three script-only effects; five isolated workers; legacy power retained; unrelated records/masters preserved.");
