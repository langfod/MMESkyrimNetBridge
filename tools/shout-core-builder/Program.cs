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
mod.ModHeader.Stats.NextFormID=Math.Max(mod.ModHeader.Stats.NextFormID,0x9E2u);
Directory.CreateDirectory(Path.GetDirectoryName(output)!);
mod.WriteToBinary(output,new BinaryWriteParameters {MastersListContent=MastersListContentOption.NoCheck,MastersListOrdering=MastersListOrderingOption.NoCheck});
var check=SkyrimMod.CreateFromBinary(output,SkyrimRelease.SkyrimSE);
var actual=check.EnumerateMajorRecords().ToDictionary(x=>x.FormKey);
foreach(var (key,record) in original)
 if(key!=effectKey && key!=powerKey && (!actual.ContainsKey(key)||!record.Equals(actual[key]))) throw new Exception("Unrelated record changed: "+key);
if(actual.Count!=original.Count+new[]{effectKey,powerKey}.Count(x=>!original.ContainsKey(x))) throw new Exception("Unexpected added records");
if(!mod.ModHeader.MasterReferences.Select(x=>x.Master).SequenceEqual(check.ModHeader.MasterReferences.Select(x=>x.Master))) throw new Exception("Masters changed");
var verified=check.Spells.Single(x=>x.FormKey==powerKey);
if(verified.Flags.HasFlag(SpellDataFlag.PCStartSpell)||verified.Type!=SpellType.LesserPower||verified.TargetType!=TargetType.TargetActor) throw new Exception("Power acquisition/targeting changed");
if(check.EnumerateFormLinks().Any(x=>x.FormKey.ModKey.FileName.String.Equals("suckbreasts_shout.esp",StringComparison.OrdinalIgnoreCase))) throw new Exception("External shout reference");
Console.WriteLine("PASS: owned MGEF 0009E0 and voice power 0009E1; never granted at startup; no Shadowman links/masters; existing records preserved.");
