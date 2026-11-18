using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Records;
using Mutagen.Bethesda.Plugins.Cache;
using Mutagen.Bethesda.Skyrim;

if(args.Length!=3) throw new ArgumentException("dungeon-surprise-builder <output directory> <TNTR.esp> <Skyrim.esm>");
var output=Path.GetFullPath(args[0]);Directory.CreateDirectory(output);
var mod=new SkyrimMod(ModKey.FromNameAndExtension("MME Dungeon Surprises.esp"),SkyrimRelease.SkyrimSE);
foreach(var (id,name,model) in new[]{(0x800u,"Dungeon Worm","MMETraps\\DeathWorm\\DeathWormVoreTrapNormal.nif"),(0x801u,"Mimic","MMETraps\\Mimic\\Mimic Skeleton.nif")}) {
 var item=new Mutagen.Bethesda.Skyrim.Activator(new FormKey(mod.ModKey,id),SkyrimRelease.SkyrimSE) {
  EditorID=id==0x800?"MMEDungeonSurpriseWorm":"MMEDungeonSurpriseMimic",
  Name=name,Model=new Model {File=model},
  VirtualMachineAdapter=new VirtualMachineAdapter {Version=5,ObjectFormat=2}
 };
 item.VirtualMachineAdapter.Scripts.Add(new ScriptEntry {Name="MMEDungeonSurprise"});
 mod.Activators.Add(item);
}
var source=SkyrimMod.CreateFromBinary(args[1],SkyrimRelease.SkyrimSE);
foreach(var (sourceId,id,eventName) in new[]{(0x841u,0x810u,"MMETrapWormStart"),(0x843u,0x811u,"MMETrapWormLoop"),(0x842u,0x812u,"MMETrapWormRelease"),(0x8E2u,0x813u,"MMETrapMimicStart"),(0x8E3u,0x814u,"MMETrapMimicLoop"),(0x8E4u,0x815u,"MMETrapMimicRelease")}) {
 var idle=source.IdleAnimations.Single(x=>x.FormKey.ID==sourceId).Duplicate(new FormKey(mod.ModKey,id));
 idle.EditorID=eventName;idle.AnimationEvent=eventName;
 if(idle.Conditions.Count!=0 || idle.RelatedIdles.Any(x=>!x.IsNull))throw new Exception("Unexpected idle dependencies");
 mod.IdleAnimations.Add(idle);
}
// Independent exhaustion records, no Defeat runtime dependency.
foreach(var (id,eventName) in new[]{(0x816u,"MMETrapExhaustedFront"),(0x817u,"MMETrapExhaustedBack")}) {
 var idle=mod.IdleAnimations.First().Duplicate(new FormKey(mod.ModKey,id));
 idle.EditorID=eventName;idle.AnimationEvent=eventName;
 mod.IdleAnimations.Add(idle);
}
// An actual container replacement keeps the original base loot and placed inventory.
var vanilla=SkyrimMod.CreateFromBinary(args[2],SkyrimRelease.SkyrimSE);
var original=vanilla.Containers.Single(x=>x.FormKey.ID==0x20664);
var mimicChest=original.Duplicate(new FormKey(mod.ModKey,0x803));
mimicChest.EditorID="MMEDeveloperMimicLootChest";
mimicChest.Name="Chest";
mimicChest.Model=new Model {File="MMETraps\\Mimic\\Mimic Skeleton.nif"};
mimicChest.VirtualMachineAdapter=new VirtualMachineAdapter {Version=5,ObjectFormat=2};
mimicChest.VirtualMachineAdapter.Scripts.Add(new ScriptEntry {Name="MMEDungeonSurprise"});
mod.Containers.Add(mimicChest);
var tests=new FormList(new FormKey(mod.ModKey,0x802),SkyrimRelease.SkyrimSE) {EditorID="MMEDungeonSurpriseTestChests"};
mod.FormLists.Add(tests);
var path=Path.Combine(output,mod.ModKey.FileName.String);mod.WriteToBinary(path);
var check=SkyrimMod.CreateFromBinary(path,SkyrimRelease.SkyrimSE);
if(check.Containers.Count!=1 || check.Containers.Single().Items.Count!=original.Items.Count || check.IdleAnimations.Count!=8 || check.Activators.Count!=2 || check.Activators.Any(x=>x.VirtualMachineAdapter!.Scripts.Count!=1) || check.FormLists.Single().Items.Count!=0)throw new Exception("Resource roundtrip failed");
if(check.EnumerateFormLinks().Any(x=>x.FormKey.ModKey.FileName.String.Equals("TNTR.esp",StringComparison.OrdinalIgnoreCase)))throw new Exception("Unexpected TNTR runtime master");
var test=new SkyrimMod(ModKey.FromNameAndExtension("MME Pinemoon Mimic Test.esp"),SkyrimRelease.SkyrimSE);
var list=new FormList(tests.FormKey,SkyrimRelease.SkyrimSE) {EditorID=tests.EditorID};
list.Items.Add(new FormLink<ISkyrimMajorRecordGetter>(FormKey.Factory("02B000:Skyrim.esm")));
list.Items.Add(new FormLink<ISkyrimMajorRecordGetter>(FormKey.Factory("0C89C5:Skyrim.esm")));
test.FormLists.Add(list);
var testPath=Path.Combine(output,test.ModKey.FileName.String);test.WriteToBinary(testPath);
var testCheck=SkyrimMod.CreateFromBinary(testPath,SkyrimRelease.SkyrimSE);
if(testCheck.FormLists.Single().Items.Count!=2 || testCheck.EnumerateMajorRecords().OfType<IPlacedObjectGetter>().Any())throw new Exception("Developer list must contain two references without overriding chests");
Console.WriteLine("PASS: paired resources, two Pinemoon developer references; original chests untouched by plugin.");
