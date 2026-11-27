using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Binary.Parameters;
using Mutagen.Bethesda.Skyrim;

const string openingPrompt = "Could you help me or my followers with a rather embarrassing armor accident?";
const string selfPrompt = "Mine. I'd like to slip into something that lets me slip back out.";
const string groupPrompt = "My followers'. Could you get them out of those clingy things?";
var release = SkyrimRelease.SkyrimSE;
var mod = SkyrimMod.CreateFromBinary(args[0], release);
var self = mod.DialogTopics.Single(t => t.EditorID == "MMEExt_TrapArmorRemovalTopic");
var group = mod.DialogTopics.Single(t => t.EditorID == "MMEExt_FollowerArmorRescueTopic");
var openingKey = FormKey.Factory("06544B:MilkModNEW.esp");
var opening = mod.DialogTopics.SelectMany(t => t.Responses).Single(i => i.FormKey == openingKey);
var enabledKey = new FormKey(mod.ModKey, 0xFDE);
var priorSwitch = mod.Globals.SingleOrDefault(g => g.FormKey == enabledKey);
if (priorSwitch == null)
{
    if (mod.EnumerateMajorRecords().Any(r => r.FormKey == enabledKey))
        throw new InvalidDataException("Vendor master switch FormID is occupied");
    mod.Globals.Add(new GlobalFloat(enabledKey, release) { EditorID = "MMEExt_VendorRescueEnabled", Data = 1 });
}
else if (priorSwitch.EditorID != "MMEExt_VendorRescueEnabled")
    throw new InvalidDataException("Vendor master switch FormID is occupied");
var parent = mod.DialogTopics.SingleOrDefault(t => t.EditorID == "MMEExt_VendorArmorHelp") ?? mod.DialogTopics.AddNew();
parent.EditorID = "MMEExt_VendorArmorHelp";
parent.Name = openingPrompt;
parent.Quest = self.Quest;
parent.Branch = self.Branch;
parent.Category = self.Category;
parent.Subtype = self.Subtype;
parent.SubtypeName = self.SubtypeName;
parent.Priority = self.Priority;
var question = parent.Responses.SingleOrDefault();
if (question == null)
{
    question = new DialogResponses(mod.GetNextFormKey(), release);
    parent.Responses.Add(question);
}
question.Prompt = openingPrompt;
question.Conditions.Clear();
question.LinkTo.Clear();
question.Responses.Clear();
question.Topic.SetTo(parent.FormKey);
question.Responses.Add(self.Responses.Single().Responses[0].DeepCopy());
question.Responses[0].Text = "Whose armor has gotten a little too attached?";
var master = new GetGlobalValueConditionData();
master.Global.Link.SetTo(enabledKey);
question.Conditions.Add(new ConditionFloat { ComparisonValue = 1, Data = master });
uint[] factions = [0x051596, 0x05091D, 0x05091C, 0x05091E];
foreach (var faction in factions)
{
    var check = new GetInFactionConditionData();
    check.Faction.Link.SetTo(new FormKey(ModKey.FromFileName("Skyrim.esm"), faction));
    question.Conditions.Add(new ConditionFloat {
        ComparisonValue = 1, Data = check,
        Flags = faction == factions[1] || faction == factions[2] ? Condition.Flag.OR : 0
    });
}
foreach (var (topic, prompt) in new[] { (self, selfPrompt), (group, groupPrompt) })
{
    var info = topic.Responses.Single();
    topic.Name = prompt;
    info.Prompt = prompt;
    info.Conditions.Clear();
    if (topic == group)
        info.Responses[0].Text = "Gladly. Send them over and I'll see about a few discreet little breakups.";
    opening.LinkTo.RemoveAll(link => link.FormKey == topic.FormKey);
    question.LinkTo.Add(topic.FormKey);
}
if (!opening.LinkTo.Any(link => link.FormKey == parent.FormKey)) opening.LinkTo.Add(parent.FormKey);
mod.WriteToBinary(args[1], new BinaryWriteParameters {
    MastersListContent = MastersListContentOption.NoCheck, MastersListOrdering = MastersListOrderingOption.NoCheck
});
var output = SkyrimMod.CreateFromBinary(args[1], release);
var entry = output.DialogTopics.SelectMany(t => t.Responses).Single(i => i.FormKey == openingKey);
var menu = output.DialogTopics.Single(t => t.FormKey == parent.FormKey).Responses.Single();
if (entry.LinkTo.Count(l => l.FormKey == parent.FormKey) != 1 ||
    entry.LinkTo.Any(l => l.FormKey == self.FormKey || l.FormKey == group.FormKey) ||
    !menu.LinkTo.Select(l => l.FormKey).SequenceEqual(new[] { self.FormKey, group.FormKey }) ||
    menu.Conditions.Count != 5 || menu.VirtualMachineAdapter != null ||
    !menu.Conditions.SequenceEqual(question.Conditions))
    throw new InvalidDataException("Vendor rescue dialogue graph failed readback");
foreach (var topic in new[] { self, group })
{
    var child = output.DialogTopics.Single(t => t.FormKey == topic.FormKey).Responses.Single();
    if (child.Conditions.Count != 0 || child.VirtualMachineAdapter?.ScriptFragments?.OnBegin == null)
        throw new InvalidDataException("Vendor rescue action missing or gated");
}
Console.WriteLine("PASS: one vendor entry, master and profession conditions, two independent action children");
