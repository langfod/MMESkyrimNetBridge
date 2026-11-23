#include "../src/NarrationStore.h"
#include <Windows.h>
#include <fstream>
#include <iostream>
#include <stdexcept>

using Json = nlohmann::json;
using MME::Narration::Store;
static void Check(bool value, const char* label) { if (!value) throw std::runtime_error(label); }
static void Write(const std::filesystem::path& path, const std::string& bytes)
{
    std::ofstream output(path, std::ios::binary | std::ios::trunc); output << bytes;
    if (!output) throw std::runtime_error("fixture write failed");
}
static Json Read(const std::filesystem::path& path)
{
    std::ifstream input(path, std::ios::binary); return Json::parse(input);
}
static Json Unpack(Store& store, Json reply, const std::string& client = "test")
{
    if (reply.value("transport", std::string{}) == "download") {
        std::string assembled;
        for (std::size_t index = 0; index < reply["total"].get<std::size_t>(); ++index) {
            const auto part = Json::parse(MME::Narration::Decode(store.Request(MME::Narration::Encode(Json{{"operation","download"},{"requestId",reply["requestId"]},{"index",index}}.dump()),client)));
            Check(part["ok"] == true && part["index"] == index, "ordered download");
            assembled += part["data"].get<std::string>();
        }
        return Json::parse(MME::Narration::Decode(assembled));
    }
    return reply;
}
static Json Call(Store& store, Json request)
{
    request["requestId"] = "1";
    return Unpack(store,Json::parse(MME::Narration::Decode(store.Request(MME::Narration::Encode(request.dump())))));
}
static Json Upload(Store& store, Json request)
{
    request["requestId"] = "42";
    const auto bytes = MME::Narration::Encode(request.dump());
    const auto count = (bytes.size() + 4095) / 4096;
    Json reply;
    for (std::size_t i = 0; i < count; ++i) {
        const auto frame = Json{{"operation","upload"},{"requestId","42"},{"index",i},{"total",count},{"data",bytes.substr(i*4096,4096)}};
        reply = Json::parse(MME::Narration::Decode(store.Request(MME::Narration::Encode(frame.dump()),"large")));
        if (i + 1 < count) Check(reply["transport"] == "ack", "upload chunk acknowledged");
    }
    return Unpack(store,reply,"large");
}
int main(int argc, char** argv)
{
    try {
        if (argc != 2) throw std::runtime_error("pass a new test fixture directory");
        const std::filesystem::path root(argv[1]);
        const auto presetName = "RoundTrip_" + root.filename().string();
        std::filesystem::create_directories(root);
        const auto defaults = root / "MMEAlerts/Narration/Lore.json";
        std::filesystem::create_directories(defaults.parent_path());
        Write(defaults, R"({"schemaVersion":1,"routes":{"milk_lore":{"template":"Default lore."}}})");
        // Review counts include personal entries outside the current visible list.
        Store countsStore(root / "counts/profile", defaults, "Compiled fallback.");
        auto countInitial = Call(countsStore, {{"operation","load"}});
        auto countSaved = Call(countsStore, {{"operation","saveBatch"},{"revision",countInitial["revision"]},
            {"changes",{{"Lore.milk_lore","Preset lore."},{"Lore.shared_guidance","Preset style."}}}});
        const auto countsName = "Counts_" + root.filename().string();
        Check(Call(countsStore, {{"operation","export"},{"revision",countSaved["revision"]},{"name",countsName}})["ok"] == true,"counts fixture export");
        auto countEdits = Call(countsStore, {{"operation","saveBatch"},{"revision",countSaved["revision"]},
            {"changes",{{"Lore.milk_lore","My lore."},{"Lore.shared_guidance",nullptr},{"Lore.milkmaid_lore","{actor} personal."}}}});
        Check(countEdits["ok"] == true,"counts fixture edits");
        auto countDocument = Read(root / "counts/profile/overrides.json");
        countDocument["overrides"]["Future.entry"]["template"] = "Keep me";
        Write(root / "counts/profile/overrides.json",countDocument.dump());
        Call(countsStore, {{"operation","load"}});
        const auto beforeReview = Read(root / "counts/profile/overrides.json");
        auto countPreview = Call(countsStore, {{"operation","importPreview"},{"name",countsName}});
        Check(countPreview["counts"]["merge"] == Json{{"added",1},{"kept",3},{"replaced",0},{"reset",0}},"merge preview counts");
        Check(countPreview["counts"]["replace"] == Json{{"added",1},{"kept",0},{"replaced",1},{"reset",2}},"replace counts include unseen entries");
        Check(Read(root / "counts/profile/overrides.json") == beforeReview,"review never applies preset");
        Store store(root / "profile", defaults, "Compiled fallback.");
        auto initial = Call(store, { { "operation", "load" } });
        Check(initial["ok"] == true && initial["text"] == "Default lore.", "initial base");
        Check(!std::filesystem::exists(root / "profile/overrides.json"), "read does not manufacture defaults on disk");
        Check(store.Override().empty(), "no implicit override");
        const std::string custom = "MiLk MAIDS \"snow\" \\ \n\xE9\x9B\xAA \xF0\x9F\x90\xAE";
        auto saved = Call(store, { { "operation", "save" }, { "entryId", "Lore.milk_lore" },
            { "revision", initial["revision"] }, { "text", custom } });
        Check(saved["ok"] == true && store.Override() == custom, "Unicode save/publish");
        Check(Read(root / "profile/overrides.json")["overrides"]["Lore.milk_lore"]["template"] == custom, "disk exact");
        Store restarted(root / "profile", defaults, "Compiled fallback.");
        Check(Call(restarted, { { "operation", "load" } })["ok"] == true, "worker startup reload");
        Check(restarted.Override() == custom, "restart persistence");
        auto conflict = Call(restarted, { { "operation", "save" }, { "entryId", "Lore.milk_lore" },
            { "revision", initial["revision"] }, { "text", "Stale writer" } });
        Check(conflict["kind"] == "conflict" && restarted.Override() == custom, "two-editor conflict");
        auto second = Call(store, { { "operation", "save" }, { "entryId", "Lore.milk_lore" },
            { "revision", saved["revision"] }, { "text", "milk MAIDS" } });
        auto third = Call(store, { { "operation", "save" }, { "entryId", "Lore.milk_lore" },
            { "revision", second["revision"] }, { "text", "MILK maids" } });
        Check(third["ok"] == true && store.Override() == "MILK maids", "case-only edit");
        Check(second["revision"] != third["revision"], "case-sensitive revision");
        Check(Read(root / "profile/overrides.previous.json")["overrides"]["Lore.milk_lore"]["template"] == "milk MAIDS", "backup");
        auto diskBeforeDraft = Read(root / "profile/overrides.json");
        for (const auto& invalid : { Json(""), Json("  "), Json("{unknown}"), Json::array(), Json(std::string(8193, 'x')) }) {
            const auto rejected = Call(store, { { "operation", "save" }, { "entryId", "Lore.milk_lore" },
                { "revision", third["revision"] }, { "text", invalid } });
            Check(rejected["ok"] == false && rejected["kind"] == "validation", "reject invalid user draft");
            Check(store.Failure().empty(), "ordinary validation is not smoke alarm");
            Check(store.Override() == "MILK maids", "validation leaves active unchanged");
            Check(Read(root / "profile/overrides.json") == diskBeforeDraft, "rejected draft never reaches disk");
        }
        // Unknown future dashboard entries must survive an edit to this one field.
        auto document = Read(root / "profile/overrides.json");
        document["overrides"]["Future.entry"]["template"] = "Keep me";
        Write(root / "profile/overrides.json", document.dump());
        auto refreshed = Call(store, { { "operation", "load" } });
        auto reset = Call(store, { { "operation", "reset" }, { "entryId", "Lore.milk_lore" }, { "revision", refreshed["revision"] } });
        Check(reset["ok"] == true && !reset["customized"].get<bool>() && store.Override().empty(), "reset removes override");
        Check(Read(root / "profile/overrides.json")["overrides"].contains("Future.entry"), "unknown entry retained");
        Write(defaults, R"({"schemaVersion":1,"routes":{"milk_lore":{"template":"Updated default."}}})");
        Check(Call(store, { { "operation", "load" } })["text"] == "Updated default.", "base updates apply after reset");
        const auto baseConflict = Call(store, { { "operation", "save" }, { "entryId", "Lore.milk_lore" },
            { "revision", reset["revision"] }, { "text", "Outdated base" } });
        Check(baseConflict["kind"] == "conflict", "default revision conflict");
        auto capture = Call(store,{{"operation","capture"}});
        Check(capture["changes"]["Lore.milk_lore"] == "Updated default.", "capture actual base customizations without writing originals");
        Write(root / "MMEAlerts/TentacleEffectNarration.json",R"({"arousal":["{actor} feels old magic."]})");
        auto legacy = Call(store,{{"operation","legacy"}});
        Check(legacy["changes"].contains("TentacleArmor.effects_arousal"), "explicit legacy capture preview");
        Write(root / "MMEAlerts/Narration/ActorStatus.json", R"({"schemaVersion":1,"routes":{"full":{"template":"Custom base full flavor."}}})");
        auto flavorStart=Call(store,{{"operation","load"}});
        Check(store.Values("actorStatus.Full")==std::vector<std::string>{"string","Custom base full flavor."},"base JSON path remains canonical despite VM casing");
        for(const auto* tier:{"empty","below_half","half_to_full","full"}) {
            const auto id=std::string("ActorStatus.")+tier;
            auto blank=Call(store,{{"operation","saveBatch"},{"revision",flavorStart["revision"]},{"changes",{{id,""}}}});
            Check(blank["ok"]==true,"optional status flavor accepts blank");
            auto values=store.Values(id);Check(values.size()==2 && values[1].empty(),"blank override retained as value, not reset");
            Call(store,{{"operation","load"}});values=store.Values(id);Check(values.size()==2 && values[1].empty(),"blank flavor survives reload");
            flavorStart=Call(store,{{"operation","saveBatch"},{"revision",Call(store,{{"operation","load"}})["revision"]},{"changes",{{id,nullptr}}}});
            auto restored=store.Values(id);Check(flavorStart["ok"]==true && restored.size()==2 && !restored[1].empty(),"reset restores base flavor");
            std::string mixed=id;std::transform(mixed.begin(),mixed.end(),mixed.begin(),[](unsigned char ch){return static_cast<char>(std::toupper(ch));});
            Check(store.Values(mixed)==restored,"Papyrus case folding resolves exact flavor entry");
        }
        const auto sorenessId = "Pools.SorenessNotifications.level_2";
        auto customSoreness = Call(store,{{"operation","saveBatch"},{"revision",flavorStart["revision"]},
            {"changes",Json{{sorenessId,Json::array({"{actor} feels a tingle."})}}}});
        Check(customSoreness["ok"] && store.Values("Pools.sorenessNotifications.level_2") == std::vector<std::string>{"pool","{actor} feels a tingle."},"soreness edit reaches mixed-case Papyrus caller");
        auto resetSoreness = Call(store,{{"operation","saveBatch"},{"revision",customSoreness["revision"]},{"changes",Json{{sorenessId,nullptr}}}});
        Check(resetSoreness["ok"] && store.Values(sorenessId).empty(),"reset returns soreness notifications to the packaged JSON pool");
        auto catalog = Call(store,{{"operation","catalog"}});
        Check(catalog["entries"].size() == 222, "complete catalog via bounded downloads");
        std::size_t aiEntries = 0, messageEntries = 0, internalEntries = 0;
        for (const auto& meta : catalog["entries"]) {
            Check(meta.value("allowEmpty",false) == (meta["id"].get<std::string>().rfind("ActorStatus.",0)==0 && meta["id"].get<std::string>().rfind("ActorStatus.soreness_",0)!=0), "blank capability crosses actual native catalog transport");
            const auto& display = meta["presentation"];
            Check(!display["title"].get<std::string>().empty() && !display["description"].get<std::string>().empty(), "catalog supplies player explanations");
            if (!display["visible"].get<bool>()) ++internalEntries;
            else if (display["section"] == "skyrimnet") ++aiEntries;
            else if (display["section"] == "messages") ++messageEntries;
        }
        Check(aiEntries == 81 && messageEntries == 104 && internalEntries == 37, "presentation metadata survives actual catalog transport");
        Json changes = Json::object();
        for (const auto& meta : catalog["entries"]) {
            const auto entry = Call(store,{{"operation","entry"},{"entryId",meta["id"]}});
            Check(entry["ok"] == true, "every entry loads");
            changes[meta["id"].get<std::string>()] = entry["value"];
        }
        auto all = Upload(store,{{"operation","saveBatch"},{"revision",catalog["revision"]},{"changes",changes}});
        Check(all["ok"] == true, "all 222 defaults pass validators and one transaction");
        Check(store.HasPools("Thoughts"), "pool overlay published");
        auto beforeInvalid = Read(root / "profile/overrides.json");
        auto invalidBatch = Call(store,{{"operation","saveBatch"},{"revision",all["revision"]},
            {"changes",Json{{"Lore.milk_lore","Should not be committed"},{"Lore.milkmaid_lore","Missing actor token"}}}});
        Check(invalidBatch["kind"] == "validation" && Read(root / "profile/overrides.json") == beforeInvalid, "all-or-nothing batch validation");
        auto longSave = Upload(store,{{"operation","saveBatch"},{"revision",all["revision"]},
            {"changes",Json{{"Lore.milk_lore",std::string(8000,'x')},{"Pools.Thoughts.armsBound",Json::array({"{actor} first","{actor} first","{actor} last"})}}}});
        Check(longSave["ok"] == true && store.Override().size() == 8000, "long field upload/download roundtrip");
        auto refresh = Json::parse(MME::Narration::Decode(store.Request(MME::Narration::Encode(Json{{"operation","refresh"},{"requestId","0"}}.dump()),"background")));
        Check(refresh["ok"] == true && !refresh.contains("transport"), "background refresh never creates an unconsumed download");
        const auto variants = store.Values("Pools.Thoughts.armsBound");
        Check(variants.size() == 4 && variants[0] == "pool" && variants[1] == variants[2] && variants[3] == "{actor} last", "pool order and duplicate weighting");
        auto exported = Call(store,{{"operation","export"},{"revision",longSave["revision"]},{"name",presetName}});
        Check(exported["ok"] == true, "export committed preset");
        auto preview = Call(store,{{"operation","importPreview"},{"name",presetName}});
        Check(preview["ok"] == true && preview["entries"].get<std::size_t>() >= 222, "preview import including unknown retained entry");
        auto replaced = Call(store,{{"operation","importApply"},{"name",presetName},{"mode","replace"},{"revision",longSave["revision"]},{"presetRevision",preview["presetRevision"]}});
        Check(replaced["ok"] == true && store.Override().size() == 8000, "verified preset replacement");
        auto modified = Call(store,{{"operation","save"},{"entryId","Lore.milk_lore"},{"revision",replaced["revision"]},{"text","Existing personal text"}});
        auto merged = Call(store,{{"operation","importApply"},{"name",presetName},{"mode","merge"},{"revision",modified["revision"]},{"presetRevision",preview["presetRevision"]}});
        Check(merged["ok"] == true && store.Override() == "Existing personal text", "merge retains existing conflicts");
        auto restore = Call(store,{{"operation","importApply"},{"name",presetName},{"mode","replace"},{"revision",merged["revision"]},{"presetRevision",preview["presetRevision"]}});
        Check(restore["ok"] == true && store.Override().size() == 8000, "replace restores committed preset");
        auto invalidName = Call(store,{{"operation","export"},{"revision",restore["revision"]},{"name","NUL"}});
        Check(invalidName["kind"] == "validation", "Windows device names rejected");
        auto lockFrame = Json{{"operation","upload"},{"requestId","51"},{"index",0},{"total",2},{"data","7b"}};
        store.Request(MME::Narration::Encode(lockFrame.dump()),"session-A");
        lockFrame["index"] = 1; lockFrame["data"] = "7d";
        auto crossed = Json::parse(MME::Narration::Decode(store.Request(MME::Narration::Encode(lockFrame.dump()),"session-B")));
        Check(crossed["ok"] == false && store.Override().size() == 8000, "chunk state isolated by game/view/session");
        // Exercise actual optional-tier inheritance, not a mock resolver.
        const auto tierDefaults = root / "tiers/MMEAlerts/Narration/Lore.json";
        std::filesystem::create_directories(tierDefaults.parent_path());
        Write(tierDefaults, R"({"schemaVersion":1,"routes":{"milk_lore":{"template":"Lore"}}})");
        Store tiers(root / "tiers/profile", tierDefaults, "Lore");
        auto tierState = Call(tiers, {{"operation","load"}});
        const std::string tierId = "Pools.TentacleEffectNarration.tiers.high.milk";
        auto inherited = Call(tiers, {{"operation","entry"},{"entryId",tierId}});
        Check(inherited["ok"] == true && inherited["value"].is_array(), "missing tier has editable inherited variants");
        Check(tiers.Values(tierId).size() > 1, "runtime receives same inherited pool");
        auto legacyTier = Call(tiers, {{"operation","saveBatch"},{"revision",tierState["revision"]},
            {"changes",Json{{"TentacleArmor.effects_milk", "{actor} legacy personal"}}}});
        Check(legacyTier["ok"] == true && tiers.Values(tierId)[1] == "{actor} legacy personal", "untiered personal value inherited immediately");
        Write(root / "tiers/MMEAlerts/TentacleEffectNarration.json", R"({"tiers":{"high":{"milk":["{actor} authored tier"]}}})");
        auto authoredTier = Call(tiers, {{"operation","entry"},{"entryId",tierId}});
        Check(authoredTier["value"][0] == "{actor} authored tier" && tiers.Values(tierId)[1] == "{actor} authored tier", "authored tier precedes untiered personal in preview and runtime");
        auto tierSave = Call(tiers, {{"operation","saveBatch"},{"revision",authoredTier["revision"]},
            {"changes",Json{{tierId,Json::array({"{actor} exact tier"})}}}});
        Check(tierSave["ok"] == true && tiers.Values(tierId)[1] == "{actor} exact tier", "tier personal wins");
        auto tierReset = Call(tiers, {{"operation","saveBatch"},{"revision",tierSave["revision"]},{"changes",Json{{tierId,nullptr}}}});
        Check(tierReset["ok"] == true && tiers.Values(tierId)[1] == "{actor} authored tier", "tier reset restores inheritance without removing legacy personal");
        Write(root / "tiers/MMEAlerts/TentacleEffectNarration.json", R"({"tiers":{"high":{"milk":[]}}})");
        auto invalidTier = Call(tiers, {{"operation","entry"},{"entryId",tierId}});
        Check(invalidTier["value"][0] == "{actor} legacy personal" && tiers.Values(tierId)[1] == "{actor} legacy personal", "invalid authored pool inherits safely");
        Check(!Read(root / "tiers/profile/overrides.json")["overrides"].contains(tierId), "inheritance never materialized in personal file");
        Write(root / "profile/overrides.json", R"({"schemaVersion":1,"schemaVersion":1,"profileId":"default","overrides":{}})");
        Check(Call(store, { { "operation", "load" } })["ok"] == false, "duplicate key rejected");
        Check(!store.Failure().empty(), "corrupt disk reports failure");
        Write(root / "profile/overrides.json", R"({"schemaVersion":99,"profileId":"default","overrides":{}})");
        Check(Call(store, { { "operation", "load" } })["ok"] == false, "future schema rejected");
        Check(Read(root / "profile/overrides.json")["schemaVersion"] == 99, "future file preserved");
        // Cross-process-style file ownership refuses a concurrent transaction.
        auto lock = CreateFileW((root / "profile/profile.lock").c_str(), GENERIC_READ | GENERIC_WRITE, 0,
            nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
        Check(lock != INVALID_HANDLE_VALUE, "fixture profile lock");
        Check(Call(store, { { "operation", "load" } })["ok"] == false, "profile lock respected");
        CloseHandle(lock);
        Write(root / "blocked-root", "not a directory");
        Store blocked(root / "blocked-root", defaults, "Compiled fallback.");
        auto failedWrite = Call(blocked, { { "operation", "load" } });
        Check(failedWrite["ok"] == false && failedWrite["kind"] == "failure", "unwritable root fails safely");
        Store fallback(root / "missing-profile", root / "missing-base.json", "Compiled fallback.");
        Check(Call(fallback, { { "operation", "load" } })["text"] == "Compiled fallback.", "missing-base fallback");
        Store titles(root / "title-profile", defaults, "Compiled fallback.");
        auto titleState = Call(titles, {{"operation","load"}});
        auto titleSave = Call(titles, {{"operation","saveBatch"},{"revision",titleState["revision"]},{"changes",Json::object()},
            {"titleChanges",{{"Lore.milk_lore","Мой заголовок 标题 <b>literal</b>"}}}});
        Check(titleSave["ok"] == true, "title-only save");
        Check(titleSave["changedCount"] == 1, "title-only save has a useful diagnostic count");
        Check(titles.Values("Lore.milk_lore").empty(), "titles never enter runtime templates");
        Store reopenedTitles(root / "title-profile", defaults, "Compiled fallback.");
        const auto titleDoc = Read(root / "title-profile/overrides.json");
        Check(titleDoc["titles"]["Lore.milk_lore"] == "Мой заголовок 标题 <b>literal</b>", "Unicode title persisted exactly");
        auto titleResetText = Call(titles, {{"operation","saveBatch"},{"revision",titleSave["revision"]},
            {"changes",{{"Lore.milk_lore",nullptr}}}});
        Check(titleResetText["ok"] == true && Read(root / "title-profile/overrides.json")["titles"] == titleDoc["titles"], "text reset preserves titles");
        const auto titlePreset = "Titles_" + root.filename().string();
        Check(Call(titles, {{"operation","export"},{"name",titlePreset},{"revision",titleResetText["revision"]}})["ok"] == true, "titles exported in presets");
        auto changedTitle = Call(titles, {{"operation","saveBatch"},{"revision",titleResetText["revision"]},{"changes",Json::object()},
            {"titleChanges",{{"Lore.milk_lore","My newer title"},{"Lore.shared_guidance","Keep this too"}}}});
        auto titlePreview = Call(titles, {{"operation","importPreview"},{"name",titlePreset}});
        Check(titlePreview["titleCounts"]["merge"]["kept"] == 2 && titlePreview["titleCounts"]["replace"]["reset"] == 1, "title preview counts");
        auto mergeTitles = Call(titles, {{"operation","importApply"},{"name",titlePreset},{"mode","merge"},
            {"revision",changedTitle["revision"]},{"presetRevision",titlePreview["presetRevision"]}});
        Check(mergeTitles["ok"] == true && Read(root / "title-profile/overrides.json")["titles"]["Lore.milk_lore"] == "My newer title", "merge preserves existing title");
        auto replaceTitles = Call(titles, {{"operation","importApply"},{"name",titlePreset},{"mode","replace"},
            {"revision",mergeTitles["revision"]},{"presetRevision",titlePreview["presetRevision"]}});
        Check(replaceTitles["ok"] == true && Read(root / "title-profile/overrides.json")["titles"] == titleDoc["titles"], "replace restores preset titles");
        auto invalidTitle = Call(titles, {{"operation","saveBatch"},{"revision",replaceTitles["revision"]},{"changes",Json::object()},
            {"titleChanges",{{"Lore.milk_lore",std::string(81,'X')}}}});
        Check(invalidTitle["ok"] == false && Read(root / "title-profile/overrides.json")["titles"] == titleDoc["titles"], "bad title cannot change committed data");
        auto staleTitle = Call(titles, {{"operation","saveBatch"},{"revision",titleState["revision"]},{"changes",Json::object()},
            {"titleChanges",{{"Lore.milk_lore","Stale write"}}}});
        Check(staleTitle["ok"] == false, "title writes respect revision conflicts");
        auto clearTitle = Call(titles, {{"operation","saveBatch"},{"revision",replaceTitles["revision"]},{"changes",Json::object()},
            {"titleChanges",{{"Lore.milk_lore",nullptr}}}});
        Check(clearTitle["ok"] == true && Read(root / "title-profile/overrides.json")["titles"].empty(), "reset title removes only personal title");
        std::string unicodeTitle;
        for (int i = 0; i < 80; ++i) unicodeTitle += "雪";
        const auto unicodeSaved = Call(titles, {{"operation","saveBatch"},{"revision",clearTitle["revision"]},{"changes",Json::object()},
            {"titleChanges",{{"Lore.milk_lore",unicodeTitle}}}});
        Check(unicodeSaved["ok"] == true, "80 Unicode characters fit the title limit");
        const auto oldTitlePreset = "OldTitles_" + root.filename().string();
        Write(root.parent_path() / "presets" / (oldTitlePreset + ".json"), R"({"schemaVersion":1,"profileId":"default","overrides":{}})");
        auto oldTitlePreview = Call(titles, {{"operation","importPreview"},{"name",oldTitlePreset}});
        auto oldTitleApply = Call(titles, {{"operation","importApply"},{"name",oldTitlePreset},{"mode","replace"},
            {"revision",unicodeSaved["revision"]},{"presetRevision",oldTitlePreview["presetRevision"]}});
        Check(oldTitleApply["ok"] == true && Read(root / "title-profile/overrides.json")["titles"].empty(), "old preset replacement restores default titles");
        std::cout << "PASS: native lore store and title persistence, preset merge/replace, exact Unicode, reset, conflicts and validation\n";
        return 0;
    } catch (const std::exception& error) { std::cerr << error.what() << '\n'; return 1; }
}
