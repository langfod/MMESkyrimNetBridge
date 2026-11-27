using Mutagen.Bethesda.Plugins.Binary.Parameters;
using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Records;
using Mutagen.Bethesda.Skyrim;
if(args.Length == 3 && args[0] == "--patch-dialogue") { PatchPatronDialogue(args[1],args[2]); return; }
if(args.Length != 1) throw new ArgumentException("Output plugin required");
var mod=new SkyrimMod(ModKey.FromNameAndExtension(Path.GetFileName(args[0])),SkyrimRelease.SkyrimSE);
mod.ModHeader.Flags |= SkyrimModHeader.HeaderFlag.Small;
mod.ModHeader.Author="s709";
mod.ModHeader.Description="Independent consensual NPC patron encounters; no Elsie or SkyrimNet master.";
BuildEncounter(false);
BuildEncounter(true);
void BuildEncounter(bool second)
{
var existing=mod.EnumerateMajorRecords().Select(r=>r.FormKey).ToHashSet();
var q=new Quest(mod.GetNextFormKey(),SkyrimRelease.SkyrimSE){EditorID="MMEExt_PatronEncounter",Name="Milk Maid Patron Encounters",Flags=Quest.Flag.StartGameEnabled,Priority=100,NextAliasID=3,QuestFormVersion=255,VirtualMachineAdapter=new QuestAdapter{Version=5,ObjectFormat=2,ExtraBindDataVersion=2}};
mod.Quests.Add(q);
var ctrl=new ScriptEntry{Name="MMEPatronEncounterController"};q.VirtualMachineAdapter.Scripts.Add(ctrl);
if(!second) q.VirtualMachineAdapter.Scripts.Add(new ScriptEntry{Name="MMEPatronDialogue"});
var core=FormKey.Factory("000800:MMEAlert.esp");
// Explicit core dependency without linking to optional frameworks.
ctrl.Properties.Add(new ScriptObjectProperty{Name="ExtensionsController",Flags=ScriptProperty.Flag.Edited,Object=new FormLink<ISkyrimMajorRecordGetter>(core),Alias=-1});
q.Aliases.Add(new QuestAlias{ID=0,Name="Player",Type=QuestAlias.TypeEnum.Reference,ForcedReference=new FormLinkNullable<IPlacedGetter>(FormKey.Factory("000014:Skyrim.esm"))});
for(uint i=1;i<=2;i++)q.Aliases.Add(new QuestAlias{ID=i,Name=i==1?"Maid":"Patron",Type=QuestAlias.TypeEnum.Reference,VoiceTypes=new FormLinkNullable<IAliasVoiceTypeGetter>(),Flags=QuestAlias.Flag.Optional | QuestAlias.Flag.AllowReuseInQuest});
var load=new QuestFragmentAlias{Version=5,ObjectFormat=2,Property=new ScriptObjectProperty{Object=new FormLink<ISkyrimMajorRecordGetter>(q.FormKey),Alias=0}};
load.Scripts.Add(new ScriptEntry{Name="MMEPatronEncounterPlayerAlias"});q.VirtualMachineAdapter.Aliases.Add(load);
foreach(var pair in new[]{("MaidAlias",1), ("PatronAlias",2)})ctrl.Properties.Add(new ScriptObjectProperty{Name=pair.Item1,Flags=ScriptProperty.Flag.Edited,Object=new FormLink<ISkyrimMajorRecordGetter>(q.FormKey),Alias=(short)pair.Item2});
var gate=new GlobalFloat(mod.GetNextFormKey(),SkyrimRelease.SkyrimSE){EditorID="MMEExt_PatronApproachGate",Data=0};mod.Globals.Add(gate);
ctrl.Properties.Add(new ScriptObjectProperty{Name="ApproachGate",Flags=ScriptProperty.Flag.Edited,Object=new FormLink<ISkyrimMajorRecordGetter>(gate.FormKey),Alias=-1});
var travel=new Package(mod.GetNextFormKey(),SkyrimRelease.SkyrimSE){EditorID="MMEExt_PatronApproach",OwnerQuest=new FormLinkNullable<IQuestGetter>(q.FormKey),DataInputVersion=3,Type=Package.Types.Package,Flags=Package.Flag.PreferredSpeed,PreferredSpeed=Package.Speed.Run,ScheduleHour=-1,ScheduleMinute=-1,ScheduleMonth=-1,ScheduleDate=0,ScheduleDayOfWeek=Package.DayOfWeek.Any};
var gateCondition=new GetGlobalValueConditionData();gateCondition.Global.Link.SetTo(gate.FormKey);travel.Conditions.Add(new ConditionFloat{ComparisonValue=1,CompareOperator=CompareOperator.EqualTo,Data=gateCondition});
travel.Data.Add(0,new PackageDataLocation{Name="Patron",Flags=APackageData.Flag.Public,Location=new LocationTargetRadius{Radius=120,Target=new LocationFallback{Type=LocationTargetRadius.LocationType.AliasForReference,Data=2}}});
travel.Data.Add(2,new PackageDataBool{Name="No horse",Flags=APackageData.Flag.Public,Data=false});
travel.ProcedureTree.Add(new PackageBranch{BranchType="Sequence",Root=new PackageRoot{BranchCount=1}});
var proc=new PackageBranch{BranchType="Procedure",ProcedureType="Travel",Flags=PackageBranch.Flag.SuccessCompletesPackage};proc.DataInputIndices.AddRange(new byte[]{0,2,2});travel.ProcedureTree.Add(proc);mod.Packages.Add(travel);
var approach=new Scene(mod.GetNextFormKey(),SkyrimRelease.SkyrimSE){EditorID="MMEExt_PatronApproachScene",Quest=new FormLinkNullable<IQuestGetter>(q.FormKey)};
foreach(uint alias in new uint[]{1,2})approach.Actors.Add(new SceneActor{ID=alias,Flags=0,BehaviorFlags=SceneActor.BehaviorFlag.DeathEnd | SceneActor.BehaviorFlag.CombatEnd | SceneActor.BehaviorFlag.DialoguePause});
approach.Phases.Add(new ScenePhase{Name="Approach patron",EditorWidth=200,Unused2=new ScenePhaseUnusedData()});
var approachAction=new SceneAction{Type=SceneAction.TypeEnum.Package,ActorID=1,Index=1,StartPhase=0,EndPhase=0,Name="Walk to patron"};approachAction.Packages.Add(new FormLink<IPackageGetter>(travel.FormKey));approach.Actions.Add(approachAction);approach.LastActionIndex=1;mod.Scenes.Add(approach);
ctrl.Properties.Add(new ScriptObjectProperty{Name="ApproachScene",Flags=ScriptProperty.Flag.Edited,Object=new FormLink<ISkyrimMajorRecordGetter>(approach.FormKey),Alias=-1});
string[] lines=
{
 "Are you thirsty? How about a sip from my juicy melons?",
 "I'm positively parched! I could drink every drop of your sweet nectar!",
 "Then drink deep, darling! These girls have plenty to share!",
 "Now that is what I call a refreshing milk break!",
 "Another satisfied customer. Mind you leave some room for next time!"
};
for(int section=0;section<2;section++){
 var scene=new Scene(mod.GetNextFormKey(),SkyrimRelease.SkyrimSE){EditorID=section==0?"MMEExt_PatronOffer":"MMEExt_PatronAfter",Quest=new FormLinkNullable<IQuestGetter>(q.FormKey),Flags=(Scene.Flag)4};
 foreach(uint alias in new uint[]{1,2})scene.Actors.Add(new SceneActor{ID=alias,Flags=0,BehaviorFlags=SceneActor.BehaviorFlag.DeathEnd | SceneActor.BehaviorFlag.CombatEnd | SceneActor.BehaviorFlag.DialoguePause});
 int first=section==0?0:3;int last=section==0?3:5;
 for(int turn=first;turn<last;turn++){
  uint phase=(uint)(turn-first);
  var topic=new DialogTopic(mod.GetNextFormKey(),SkyrimRelease.SkyrimSE){EditorID="MMEExt_PatronLine"+turn,Quest=new FormLinkNullable<IQuestGetter>(q.FormKey),Category=DialogTopic.CategoryEnum.Scene,Subtype=DialogTopic.SubtypeEnum.Scene,SubtypeName=new RecordType("SCEN"),Priority=50};
  var info=new DialogResponses(mod.GetNextFormKey(),SkyrimRelease.SkyrimSE){PreviousDialog=new FormLinkNullable<IDialogResponsesGetter>(),FavorLevel=FavorLevel.None,Flags=new DialogResponseFlags{Flags=DialogResponses.Flag.ForceSubtitle},VirtualMachineAdapter=new DialogResponsesAdapter{Version=5,ObjectFormat=2,ScriptFragments=new ScriptFragments{FileName="MMEPatronEncounterLine",ExtraBindDataVersion=2,OnBegin=new ScriptFragment{ScriptName="MMEPatronEncounterLine",FragmentName="Fragment_0",ExtraBindDataVersion=1},OnEnd=new ScriptFragment{ScriptName="MMEPatronEncounterLine",FragmentName="Fragment_1",ExtraBindDataVersion=1}}}};
  info.Responses.Add(new DialogResponse{Text=lines[turn],ResponseNumber=1,Flags=turn==1?0:DialogResponse.Flag.UseEmotionAnimation,Emotion=Emotion.Happy,EmotionValue=25});
  if(turn==1) info.Responses[0].SpeakerIdleAnimation.SetTo(FormKey.Factory("075C5F:Skyrim.esm"));
  var script=new ScriptEntry{Name="MMEPatronEncounterLine"};script.Properties.Add(new ScriptIntProperty{Name="Turn",Data=turn,Flags=ScriptProperty.Flag.Edited});info.VirtualMachineAdapter.Scripts.Add(script);
  topic.Responses.Add(info);mod.DialogTopics.Add(topic);
  scene.Phases.Add(new ScenePhase{Name="Turn"+turn,EditorWidth=200,Unused2=new ScenePhaseUnusedData()});
  int speaker=turn==1||turn==3?2:1;
  scene.Actions.Add(new SceneAction{Type=SceneAction.TypeEnum.Dialog,Name="",ActorID=speaker,Index=phase+1,StartPhase=phase,EndPhase=phase,Flags=SceneAction.Flag.FaceTarget,HeadtrackActorID=speaker==1?2:1,Topic=new FormLinkNullable<IDialogTopicGetter>(topic.FormKey),LoopingMin=1,LoopingMax=1,Emotion=Emotion.Happy,EmotionValue=25});
 }
 scene.LastActionIndex=(uint)(last-first);mod.Scenes.Add(scene);
 ctrl.Properties.Add(new ScriptObjectProperty{Name=section==0?"OfferScene":"AfterScene",Flags=ScriptProperty.Flag.Edited,Object=new FormLink<ISkyrimMajorRecordGetter>(scene.FormKey),Alias=-1});
}
var voiceList=new FormList(mod.GetNextFormKey(),SkyrimRelease.SkyrimSE){EditorID="MMEExt_PatronVoices"};
using var vanilla=SkyrimMod.CreateFromBinaryOverlay(@"E:\Steam\steamapps\common\Skyrim Special Edition\Data\Skyrim.esm",SkyrimRelease.SkyrimSE);
foreach(var voice in vanilla.VoiceTypes)voiceList.Items.Add(new FormLink<ISkyrimMajorRecordGetter>(voice.FormKey));mod.FormLists.Add(voiceList);
foreach(var alias in q.Aliases.Where(x=>x.ID==1||x.ID==2))alias.VoiceTypes=new FormLinkNullable<IAliasVoiceTypeGetter>(voiceList.FormKey);
var voiceCondition=new GetIsVoiceTypeConditionData();voiceCondition.VoiceTypeOrList.Link.SetTo(voiceList.FormKey);q.DialogConditions.Add(new ConditionFloat{ComparisonValue=1,CompareOperator=CompareOperator.EqualTo,Data=voiceCondition});
ctrl.Properties.Add(new ScriptObjectProperty{Name="DialogVoices",Flags=ScriptProperty.Flag.Edited,Object=new FormLink<ISkyrimMajorRecordGetter>(voiceList.FormKey),Alias=-1});
// Append player records so existing encounter FormIDs remain stable.
var playerTravel=new Package(mod.GetNextFormKey(),SkyrimRelease.SkyrimSE)
{
 EditorID="MMEExt_PlayerPatronTravel",OwnerQuest=new FormLinkNullable<IQuestGetter>(q.FormKey),
 DataInputVersion=3,Type=Package.Types.Package,Flags=Package.Flag.PreferredSpeed,PreferredSpeed=Package.Speed.Run,
 ScheduleHour=-1,ScheduleMinute=-1,ScheduleDate=0,ScheduleDayOfWeek=Package.DayOfWeek.Any
};
playerTravel.Conditions.Add(new ConditionFloat{ComparisonValue=1,CompareOperator=CompareOperator.EqualTo,Data=gateCondition});
playerTravel.Data.Add(0,new PackageDataLocation{Name="Player",Flags=APackageData.Flag.Public,Location=new LocationTargetRadius{Radius=120,Target=new LocationFallback{Type=LocationTargetRadius.LocationType.AliasForReference,Data=0}}});
playerTravel.Data.Add(2,new PackageDataBool{Name="No horse",Flags=APackageData.Flag.Public,Data=false});
playerTravel.ProcedureTree.Add(new PackageBranch{BranchType="Sequence",Root=new PackageRoot{BranchCount=1}});
var playerTravelProcedure=new PackageBranch{BranchType="Procedure",ProcedureType="Travel",Flags=PackageBranch.Flag.SuccessCompletesPackage};
playerTravelProcedure.DataInputIndices.AddRange(new byte[]{0,2,2});
playerTravel.ProcedureTree.Add(playerTravelProcedure);
mod.Packages.Add(playerTravel);
var playerApproachAction=new SceneAction{Type=SceneAction.TypeEnum.Package,ActorID=2,Index=1,StartPhase=0,EndPhase=0,Name="Walk to player"};
playerApproachAction.Packages.Add(new FormLink<IPackageGetter>(playerTravel.FormKey));
AddPlayerScene("MMEExt_PlayerPatronApproach","PlayerApproachScene",playerApproachAction);
var npcOffer = mod.Scenes.Single(scene => scene.Quest.FormKey == q.FormKey && scene.EditorID == "MMEExt_PatronOffer");
AddPlayerScene("MMEExt_PlayerPatronOffer", "PlayerOfferScene", npcOffer.Actions[1].DeepCopy());
var playerOfferScene = mod.Scenes.Last();
playerOfferScene.Phases.Clear();
playerOfferScene.Phases.AddRange(npcOffer.Phases.Select(phase => phase.DeepCopy()));
playerOfferScene.Actions.Clear();
playerOfferScene.Actions.AddRange(npcOffer.Actions.Select(action => action.DeepCopy()));
playerOfferScene.LastActionIndex = npcOffer.LastActionIndex;

var receiveScene=new Scene(mod.GetNextFormKey(),SkyrimRelease.SkyrimSE)
{
 EditorID="MMEExt_PlayerPatronReceive",Quest=new FormLinkNullable<IQuestGetter>(q.FormKey),Flags=(Scene.Flag)4,LastActionIndex=1
};
foreach(uint id in new uint[]{1,2})receiveScene.Actors.Add(new SceneActor{ID=id,Flags=0,BehaviorFlags=SceneActor.BehaviorFlag.DeathEnd | SceneActor.BehaviorFlag.CombatEnd});
receiveScene.Phases.Add(new ScenePhase{Name="Offer milk to player",EditorWidth=200,Unused2=new ScenePhaseUnusedData()});
var openingTopic=mod.DialogTopics.Single(topic=>topic.Quest.FormKey==q.FormKey && topic.EditorID=="MMEExt_PatronLine0");
receiveScene.Actions.Add(new SceneAction{Type=SceneAction.TypeEnum.Dialog,ActorID=1,Index=1,StartPhase=0,EndPhase=0,Flags=SceneAction.Flag.FaceTarget,HeadtrackActorID=2,Topic=new FormLinkNullable<IDialogTopicGetter>(openingTopic.FormKey),LoopingMin=1,LoopingMax=1});
mod.Scenes.Add(receiveScene);
ctrl.Properties.Add(new ScriptObjectProperty{Name="PlayerReceiveScene",Flags=ScriptProperty.Flag.Edited,Object=new FormLink<ISkyrimMajorRecordGetter>(receiveScene.FormKey),Alias=-1});

void AddPlayerScene(string editorID, string property, SceneAction action)
{
 var scene=new Scene(mod.GetNextFormKey(),SkyrimRelease.SkyrimSE)
 {
  EditorID=editorID,Quest=new FormLinkNullable<IQuestGetter>(q.FormKey),Flags=action.Type==SceneAction.TypeEnum.Dialog?(Scene.Flag)4:0,LastActionIndex=1
 };
 scene.Actors.Add(new SceneActor{ID=2,Flags=0,BehaviorFlags=SceneActor.BehaviorFlag.DeathEnd | SceneActor.BehaviorFlag.CombatEnd | SceneActor.BehaviorFlag.DialoguePause});
 if(action.Type==SceneAction.TypeEnum.Dialog) scene.Actors.Add(new SceneActor{ID=1,Flags=0,BehaviorFlags=SceneActor.BehaviorFlag.DeathEnd | SceneActor.BehaviorFlag.CombatEnd});
 scene.Phases.Add(new ScenePhase{Name=action.Name,EditorWidth=200,Unused2=new ScenePhaseUnusedData()});
 scene.Actions.Add(action);
 mod.Scenes.Add(scene);
 ctrl.Properties.Add(new ScriptObjectProperty{Name=property,Flags=ScriptProperty.Flag.Edited,Object=new FormLink<ISkyrimMajorRecordGetter>(scene.FormKey),Alias=-1});
}
ctrl.Properties.Add(new ScriptObjectProperty{Name="NPCTravel",Flags=ScriptProperty.Flag.Edited,Object=new FormLink<ISkyrimMajorRecordGetter>(travel.FormKey),Alias=-1});
ctrl.Properties.Add(new ScriptObjectProperty{Name="PlayerTravel",Flags=ScriptProperty.Flag.Edited,Object=new FormLink<ISkyrimMajorRecordGetter>(playerTravel.FormKey),Alias=-1});
if(second)
{
 foreach(var record in mod.EnumerateMajorRecords().Where(r=>!existing.Contains(r.FormKey) && r.EditorID!=null)) record.EditorID+="Second";
 var backend=new Quest(mod.GetNextFormKey(),SkyrimRelease.SkyrimSE){EditorID="MMEExt_PatronFeedingWorker",Flags=Quest.Flag.StartGameEnabled,Priority=30,QuestFormVersion=255,VirtualMachineAdapter=new QuestAdapter{Version=5,ObjectFormat=2,ExtraBindDataVersion=2}};
 backend.VirtualMachineAdapter.Scripts.Add(new ScriptEntry{Name="MMEPatronFeedingSession"});
 mod.Quests.Add(backend);
 ctrl.Properties.Add(new ScriptObjectProperty{Name="PrivateBackend",Flags=ScriptProperty.Flag.Edited,Object=new FormLink<ISkyrimMajorRecordGetter>(backend.FormKey),Alias=-1});
}
}
foreach (var scene in mod.Scenes.Where(scene => scene.EditorID!.StartsWith("MMEExt_PlayerPatronOffer")))
{
 var opening = mod.DialogTopics.Single(topic => topic.FormKey == scene.Actions[0].Topic.FormKey);
 var playerOpening = mod.DialogTopics.AddNew();
 playerOpening.EditorID = scene.EditorID + "Opening";
 playerOpening.Quest = opening.Quest;
 playerOpening.Category = opening.Category;
 playerOpening.Subtype = opening.Subtype;
 playerOpening.SubtypeName = opening.SubtypeName;
 playerOpening.Priority = opening.Priority;
 var original = opening.Responses.Single();
 var info = new DialogResponses(mod.GetNextFormKey(), SkyrimRelease.SkyrimSE)
 {
  Flags = original.Flags.DeepCopy(),
  VirtualMachineAdapter = original.VirtualMachineAdapter!.DeepCopy()
 };
 var line = original.Responses.Single().DeepCopy();
 line.Text = "Are you thirsty? How about a sip from my juicy melons?";
 info.Responses.Add(line);
 playerOpening.Responses.Add(info);
 // Retain the existing topic ID for saves. The menu click supplies turn zero.
 scene.Actions.RemoveAt(0);
 scene.Actions.RemoveAt(0);
 scene.Phases.RemoveAt(0);
 scene.Phases.RemoveAt(0);
 foreach (var action in scene.Actions) { action.StartPhase-=2; action.EndPhase-=2; }
}
Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(args[0]))!);mod.WriteToBinary(args[0]);
var check=SkyrimMod.CreateFromBinary(args[0],SkyrimRelease.SkyrimSE);
var masters=check.ModHeader.MasterReferences.Select(x=>x.Master.FileName.String).ToHashSet(StringComparer.OrdinalIgnoreCase);
if(!masters.SetEquals(new[]{"Skyrim.esm","MMEAlert.esp"})||check.Scenes.Count!=12||check.DialogTopics.Count!=12||check.Quests.Count!=3||check.EnumerateMajorRecords().Any(x=>x.FormKey.ID>0xFFF))throw new InvalidDataException("Encounter structure/master validation failed");
var seq=Path.Combine(Path.GetDirectoryName(args[0])!,"SEQ",Path.GetFileNameWithoutExtension(args[0])+".seq");Directory.CreateDirectory(Path.GetDirectoryName(seq)!);File.WriteAllBytes(seq,check.Quests.SelectMany(quest=>BitConverter.GetBytes(((uint)check.ModHeader.MasterReferences.Count << 24) | quest.FormKey.ID)).ToArray());
if(check.Scenes.Any(scene=>scene.Phases.Any(phase=>phase.Unused2==null)||scene.Actors.Any(actor=>actor.Flags==null)))throw new InvalidDataException("Missing CK phase delimiter or actor flags");
var playerOffer=check.Scenes.Single(scene=>scene.EditorID=="MMEExt_PlayerPatronOffer");
var playerReply=playerOffer.Actions[0];
if(playerOffer.Actions.Count!=1 || playerOffer.Actions[0].ActorID!=1) throw new InvalidDataException("Clicked offer must contain only the closing maid invitation");
if(!playerOffer.Actors.Any(actor=>actor.ID==1)||playerReply.ActorID!=1||playerReply.HeadtrackActorID!=2||playerReply.Flags!=SceneAction.Flag.FaceTarget)
 throw new InvalidDataException("Player reply must target the listener alias");
Console.WriteLine("PASS: twelve owned scenes, two independent pairs, aliases/load recovery, ESL range, Skyrim + MME only; SEQ written");
static void PatchPatronDialogue(string input,string output)
{
 var core=SkyrimMod.CreateFromBinary(input,SkyrimRelease.SkyrimSE);
 var opening=core.DialogTopics.SelectMany(t=>t.Responses).Single(i=>i.FormKey==FormKey.Factory("06544B:MilkModNEW.esp"));
 var donorTopic=core.DialogTopics.Single(t=>t.EditorID=="MMEExt_FollowerArmorRescueTopic");
 var donorInfo=donorTopic.Responses.Single();
 foreach(var (suffix,prompt,reply,receive) in new[]
 {
  ("Offer","Are you thirsty? How about a sip from my juicy melons?","I'm positively parched! I could drink every drop of your sweet nectar!",false),
  ("Receive","Could I have some of your milk?","Of course. Come closer.",true)
 })
 {
  var editorId="MMEExt_PatronDialogue"+suffix;
  var existing=core.DialogTopics.SingleOrDefault(t=>t.EditorID==editorId);
  if(existing!=null)
  {
   if(opening.LinkTo.Count(l=>l.FormKey==existing.FormKey)!=1) throw new InvalidDataException("Patron choice link missing or duplicated");
   existing.Name=prompt;
   var existingInfo=existing.Responses.Single();
   existingInfo.Prompt=prompt;
   if(!receive) existingInfo.Flags!.Flags |= DialogResponses.Flag.Goodbye;
   existingInfo.Responses.Single().Text=reply;
   continue;
  }
  var topic=core.DialogTopics.AddNew();
  topic.EditorID=editorId;topic.Name=prompt;topic.Quest=donorTopic.Quest;topic.Branch=donorTopic.Branch;
  topic.Subtype=donorTopic.Subtype;topic.SubtypeName=donorTopic.SubtypeName;topic.Category=donorTopic.Category;
  topic.Priority=donorTopic.Priority;topic.TopicFlags=donorTopic.TopicFlags;topic.FormVersion=donorTopic.FormVersion;
  var info=new DialogResponses(core.GetNextFormKey(),SkyrimRelease.SkyrimSE)
  {
   EditorID=editorId+"Info",Prompt=prompt,Flags=donorInfo.Flags?.DeepCopy(),FavorLevel=donorInfo.FavorLevel,FormVersion=donorInfo.FormVersion
  };
  if(!receive) info.Flags!.Flags |= DialogResponses.Flag.Goodbye;
  info.Topic.SetTo(topic.FormKey);topic.Responses.Add(info);
  var response=donorInfo.Responses[0].DeepCopy();response.Text=reply;response.Sound.Clear();response.SpeakerIdleAnimation.Clear();response.ListenerIdleAnimation.Clear();info.Responses.Add(response);
  var faction=new GetInFactionConditionData{RunOnType=receive?Condition.RunOnType.Subject:Condition.RunOnType.Reference};
  faction.Faction.Link.SetTo(FormKey.Factory("04D53B:MilkModNEW.esp"));
  if(!receive) faction.Reference.SetTo(FormKey.Factory("000014:Skyrim.esm"));
  info.Conditions.Add(new ConditionFloat{CompareOperator=CompareOperator.EqualTo,ComparisonValue=1,Data=faction});
  info.VirtualMachineAdapter=new DialogResponsesAdapter{Version=5,ObjectFormat=2,ScriptFragments=new ScriptFragments
  {
   FileName="TIF_MMEExtPatronInvite",ExtraBindDataVersion=2,OnBegin=new ScriptFragment
   {ScriptName="TIF_MMEExtPatronInvite",FragmentName="Fragment_"+suffix,ExtraBindDataVersion=1}
  }};
  info.VirtualMachineAdapter.Scripts.Add(new ScriptEntry{Name="TIF_MMEExtPatronInvite"});
  opening.LinkTo.Add(topic.FormKey);
 }
 var displayQuest=core.Quests.Single(quest=>quest.FormKey.ID==0x800 && quest.FormKey.ModKey==core.ModKey);
 for(int slot=0;slot<4;slot++)
 {
  uint aliasId=(uint)(100+slot);
  string aliasName="PatronCandidate"+slot;
  var alias=displayQuest.Aliases.SingleOrDefault(a=>a.ID==aliasId);
  if(alias==null)
   displayQuest.Aliases.Add(new QuestAlias{ID=aliasId,Name=aliasName,Type=QuestAlias.TypeEnum.Reference,Flags=QuestAlias.Flag.Optional|QuestAlias.Flag.StoresText|QuestAlias.Flag.AllowReuseInQuest});
  else if(alias.Name!=aliasName) throw new InvalidDataException("Candidate alias collision");
  displayQuest.NextAliasID=Math.Max(displayQuest.NextAliasID ?? 0u,aliasId+1);
  var key=new FormKey(core.ModKey,(uint)(0xBA0+slot));
  var visible=core.Globals.SingleOrDefault(g=>g.FormKey==key);
  if(visible==null)
  {
   if(core.EnumerateMajorRecords().Any(r=>r.FormKey==key)) throw new InvalidDataException("Candidate global collision");
   visible=new GlobalFloat(key,SkyrimRelease.SkyrimSE){EditorID="MMEExt_ShowPatronCandidate"+slot,Data=0};
   core.Globals.Add(visible);
  }
  if(visible.EditorID!="MMEExt_ShowPatronCandidate"+slot) throw new InvalidDataException("Candidate global collision");
  var editorId="MMEExt_PatronDialogueNamed"+slot;
  var previous=core.DialogTopics.SingleOrDefault(t=>t.EditorID==editorId);
  if(previous!=null)
  {
   previous.Quest=donorTopic.Quest;
   previous.Responses.Single().Prompt=null;
   previous.Responses.Single().Responses.Single().Text="...";
   continue;
  }
  var topic=core.DialogTopics.AddNew();
  topic.EditorID=editorId;topic.Quest=donorTopic.Quest;topic.Branch=donorTopic.Branch;
  topic.Subtype=donorTopic.Subtype;topic.SubtypeName=donorTopic.SubtypeName;topic.Category=donorTopic.Category;
  topic.Name=$"Thirsty? <Alias={aliasName}>'s got some wonderful melons. Shall I send her over?";
  var info=new DialogResponses(core.GetNextFormKey(),SkyrimRelease.SkyrimSE){Flags=new DialogResponseFlags{Flags=DialogResponses.Flag.Goodbye}};
  info.Topic.SetTo(topic.FormKey);topic.Responses.Add(info);
  info.Responses.Add(new DialogResponse{Text="...",ResponseNumber=1});
  var condition=new GetGlobalValueConditionData();condition.Global.Link.SetTo(key);
  info.Conditions.Add(new ConditionFloat{ComparisonValue=1,CompareOperator=CompareOperator.EqualTo,Data=condition});
  info.VirtualMachineAdapter=new DialogResponsesAdapter{Version=5,ObjectFormat=2,ScriptFragments=new ScriptFragments{FileName="TIF_MMEExtPatronInvite",ExtraBindDataVersion=2,OnBegin=new ScriptFragment{ScriptName="TIF_MMEExtPatronInvite",FragmentName="Fragment_Named",ExtraBindDataVersion=1}}};
  var script=new ScriptEntry{Name="TIF_MMEExtPatronInvite"};
  script.Properties.Add(new ScriptIntProperty{Name="CandidateSlot",Data=slot,Flags=ScriptProperty.Flag.Edited});
  info.VirtualMachineAdapter.Scripts.Add(script);opening.LinkTo.Add(topic.FormKey);
 }
 // Keep the patron offer reachable in the long original MME greeting.
 var offerKey=core.DialogTopics.Single(t=>t.EditorID=="MMEExt_PatronDialogueOffer").FormKey;
 var offer=core.DialogTopics.Single(t=>t.FormKey==offerKey);
 var giveMilk=core.DialogTopics.Single(t=>t.EditorID=="MMEExt_DialogueDrinkMilkTopic");
 offer.Branch=giveMilk.Branch;
 offer.Quest=giveMilk.Quest;
 var offerInfo=offer.Responses.Single();
 offerInfo.VirtualMachineAdapter!.ScriptFragments!.OnEnd=new ScriptFragment{ScriptName="TIF_MMEExtPatronInvite",FragmentName="Fragment_OfferEnd",ExtraBindDataVersion=1};
 offerInfo.Flags=new DialogResponseFlags{Flags=DialogResponses.Flag.Goodbye};
 // The player is the listener of this INFO. Skyrim owns this idle from the
 // menu selection through goodbye, even before Papyrus reserves the pair.
 offerInfo.Responses.Single().SpeakerIdleAnimation.SetTo(FormKey.Factory("075C5F:Skyrim.esm"));
 offerInfo.Responses.Single().Flags &= ~DialogResponse.Flag.UseEmotionAnimation;
 offerInfo.Responses.Single().ListenerIdleAnimation.SetTo(FormKey.Factory("0B240A:Skyrim.esm"));
 var offerFaction=(GetInFactionConditionData)offerInfo.Conditions.Single().Data;
 offerFaction.RunOnType=Condition.RunOnType.Target;
 offerFaction.Reference.Clear();
 var offerLink=opening.LinkTo.Single(link=>link.FormKey==offerKey);
 opening.LinkTo.Remove(offerLink);
 opening.LinkTo.Insert(0,offerLink);
 core.WriteToBinary(output,new BinaryWriteParameters {MastersListContent=MastersListContentOption.NoCheck,MastersListOrdering=MastersListOrderingOption.NoCheck});
 var verified=SkyrimMod.CreateFromBinary(output,SkyrimRelease.SkyrimSE);
 if(!core.ModHeader.MasterReferences.Select(m=>m.Master).SequenceEqual(verified.ModHeader.MasterReferences.Select(m=>m.Master))) throw new InvalidDataException("Core dialogue build changed plugin masters");
 var root=verified.DialogTopics.SelectMany(t=>t.Responses).Single(i=>i.FormKey==FormKey.Factory("06544B:MilkModNEW.esp"));
 foreach(var suffix in new[]{"Offer","Receive"})
 {
  var topic=verified.DialogTopics.Single(t=>t.EditorID=="MMEExt_PatronDialogue"+suffix);
  var info=topic.Responses.Single();
  if(suffix=="Offer" && (root.LinkTo[0].FormKey!=topic.FormKey || info.Responses.Single().ListenerIdleAnimation.FormKey!=FormKey.Factory("0B240A:Skyrim.esm"))) throw new InvalidDataException("Player opening must cue the listener pose from the menu");
  if(root.LinkTo.Count(l=>l.FormKey==topic.FormKey)!=1||info.Topic.FormKey!=topic.FormKey
      ||info.VirtualMachineAdapter?.ScriptFragments?.OnBegin?.FragmentName!="Fragment_"+suffix)
   throw new InvalidDataException("Patron dialogue choice failed validation: "+suffix);
 }
 for(int slot=0;slot<4;slot++)
 {
  var choice=verified.DialogTopics.Single(t=>t.EditorID=="MMEExt_PatronDialogueNamed"+slot);
  var info=choice.Responses.Single();
  var condition=info.Conditions.Single().Data as GetGlobalValueConditionData;
  var fragment=info.VirtualMachineAdapter?.Scripts.Single(s=>s.Name=="TIF_MMEExtPatronInvite");
  var index=fragment?.Properties.OfType<ScriptIntProperty>().SingleOrDefault(p=>p.Name=="CandidateSlot");
  if(choice.FormKey.ID!=0xB2A+2*slot || choice.Quest.FormKey!=donorTopic.Quest.FormKey ||
     choice.Branch.FormKey!=donorTopic.Branch.FormKey || root.LinkTo.Count(l=>l.FormKey==choice.FormKey)!=1 ||
     info.Prompt!=null || index?.Data!=slot || condition?.Global.Link.FormKey.ID!=0xBA0+slot ||
     info.VirtualMachineAdapter?.ScriptFragments?.OnBegin?.FragmentName!="Fragment_Named")
   throw new InvalidDataException("Unreachable or incorrectly bound named patron choice: "+slot);
 }
 Console.WriteLine("PASS: player offer, receive, four named choices, original branch ownership, actor slots and callbacks");
}
