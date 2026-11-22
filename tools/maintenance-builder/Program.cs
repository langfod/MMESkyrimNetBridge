using Mutagen.Bethesda.Plugins.Binary.Parameters;
using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Records;
using Mutagen.Bethesda.Skyrim;
if(args.Length != 3) throw new ArgumentException("Usage: maintenance-builder MMEAlert.esp MilkModNEW.esp output/MMEAlert.esp");
var mod=SkyrimMod.CreateFromBinary(args[0], SkyrimRelease.SkyrimSE);
var original=SkyrimMod.CreateFromBinary(args[1], SkyrimRelease.SkyrimSE);
var topicKey=new FormKey(original.ModKey,0x062E95);
var infoKey=new FormKey(original.ModKey,0x05FE0F);
var source=original.DialogTopics.Single(x=>x.FormKey==topicKey).Responses.Single(x=>x.FormKey==infoKey);
if(source.Prompt?.String != "Would you like to become Milkmaid?") throw new Exception("Unexpected original prompt");
var before=mod.EnumerateMajorRecords().ToDictionary(x=>x.FormKey,x=>x.DeepCopy());
var topic=mod.DialogTopics.Single(x=>x.FormKey==topicKey);
var info=topic.Responses.SingleOrDefault(x=>x.FormKey==infoKey);
if(info==null){info=source.DeepCopy();topic.Responses.Add(info);}
info.Prompt="Would you like to become a Milk Maid?";
var probe=info.DeepCopy();probe.Prompt=source.Prompt;
if(!probe.Equals(source)) throw new Exception("Unrelated INFO behavior changed");
Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(args[2]))!);
mod.WriteToBinary(args[2],new BinaryWriteParameters { MastersListContent=MastersListContentOption.NoCheck, MastersListOrdering=MastersListOrderingOption.NoCheck });
var check=SkyrimMod.CreateFromBinary(args[2],SkyrimRelease.SkyrimSE);
foreach(var item in check.EnumerateMajorRecords()) {
 if(item.FormKey==topicKey || item.FormKey==infoKey) continue;
 if(!before.TryGetValue(item.FormKey,out var prior) || !prior.Equals(item)) throw new Exception("Unrelated record changed: "+item.FormKey);
}
var result=check.DialogTopics.Single(x=>x.FormKey==topicKey).Responses.Single(x=>x.FormKey==infoKey);
if(result.Prompt?.String!="Would you like to become a Milk Maid?") throw new Exception("Prompt failed readback");
Console.WriteLine("PASS: original INFO prompt corrected; conditions, responses and fragment data preserved");
