#pragma once
#include <RE/Skyrim.h>
#include <unordered_set>
#include <string>
#include "WormApprovedReferences.h"
#include <SKSE/SKSE.h>
#include <RE/E/ExtraAliasInstanceArray.h>
#include <RE/T/TESCellFullyLoadedEvent.h>
namespace MME::MimicSafety {
inline bool Check(RE::StaticFunctionTag*, RE::TESObjectREFR* chest, bool developer, bool tracing, bool worm = false, bool starter = false, std::string* rejection = nullptr) {
    auto rejected = [&](const char* reason) {
        if (rejection) *rejection = reason;
        if (tracing && chest) SKSE::log::info("[MME Chest Safety] safety skip | chest={:08X} | reason={}", chest->GetFormID(), reason);
        return false;
    };
    if (!chest || chest->IsDeleted() || (!starter && chest->GetOwner())) return rejected("missing, deleted or owned reference");
    auto* cell = chest->GetParentCell();
    auto* base = chest->GetBaseObject();
    auto* container = base ? base->As<RE::TESObjectCONT>() : nullptr;
    if (!cell || (!starter && cell->GetOwner()) || !container) return rejected("missing/owned cell or non-container");
    auto* data = RE::TESDataHandler::GetSingleton();
    if (!data) return rejected("data handler unavailable");
    const bool developerRef = developer && (chest == data->LookupForm<RE::TESObjectREFR>(0x0C89C5, "Skyrim.esm") || chest == data->LookupForm<RE::TESObjectREFR>(0x02B000, "Skyrim.esm"));
    const auto* model = container->GetModel();
    if (!worm && !developerRef && (!model || _stricmp(model, "Clutter\\Ruins\\Ruins_LargeChest.nif") != 0)) return false;
    if (auto* aliases = chest->extraList.GetByType<RE::ExtraAliasInstanceArray>()) {
        RE::BSReadLockGuard guard(aliases->lock);
        // AP owns this exact test chest through a quest alias; the worm leaves it intact.
        if (!starter && !aliases->aliases.empty()) return rejected("runtime quest alias");
    }
    auto* vm = RE::BSScript::Internal::VirtualMachine::GetSingleton();
    auto* policy = vm ? vm->GetObjectHandlePolicy() : nullptr;
    if (!policy) return rejected("VM policy unavailable");
    {
        const auto handle = policy->GetHandleForObject(RE::FormType::Reference, chest);
        RE::BSSpinLockGuard guard(vm->attachedScriptsLock);
        auto it = vm->attachedScripts.find(handle);
        if (it != vm->attachedScripts.end()) {
            for (auto& script : it->second) {
                auto* object = script.get();
                auto* type = object ? object->GetTypeInfo() : nullptr;
                const char* name = type ? type->GetName() : nullptr;
                // Native base bindings are created even for an otherwise unscripted chest.
                if (name && (_stricmp(name, "ObjectReference") == 0 || _stricmp(name, "Form") == 0)) continue;
                if (tracing) SKSE::log::info("[MME Mimic Placement] attached script | chest={:08X} | class={}", chest->GetFormID(), name ? name : "unresolved");
                return rejected("custom attached script");
            }
        }
    }
    for (auto& [item, entry] : chest->GetInventory([](RE::TESBoundObject&) { return true; }, true)) {
        if (item && entry.second && entry.second->IsQuestObject()) return rejected("quest inventory");
    }
    if (worm || developerRef) return true;
    struct Approved { RE::FormID id; const char* plugin; };
    static constexpr Approved approved[] = {
        {0x0B33A1, "Skyrim.esm"},
        {0x03C4DB, "Skyrim.esm"},
        {0x0446EA, "Skyrim.esm"},
        {0x06882B, "Skyrim.esm"},
        {0x072888, "Skyrim.esm"},
        {0x09AD2F, "Skyrim.esm"},
        {0x0C89A7, "Skyrim.esm"},
        {0x0D30DB, "Skyrim.esm"},
        {0x10949F, "Skyrim.esm"},
        {0x063DBD, "Skyrim.esm"},
        {0x0EA76D, "Skyrim.esm"},
        {0x0735C4, "Skyrim.esm"},
        {0x06ECD9, "Skyrim.esm"},
        {0x0C1A4C, "Skyrim.esm"},
        {0x046264, "Skyrim.esm"},
        {0x085C69, "Skyrim.esm"},
        {0x05CFC6, "Skyrim.esm"},
        {0x0FFA5D, "Skyrim.esm"},
        {0x03D9EB, "Skyrim.esm"},
        {0x094A7A, "Skyrim.esm"},
        {0x0913E0, "Skyrim.esm"},
        {0x0C8903, "Skyrim.esm"},
        {0x0DBF75, "Skyrim.esm"},
        {0x0C5F42, "Skyrim.esm"},
        {0x03EA4F, "Skyrim.esm"},
        {0x03DF48, "Skyrim.esm"},
        {0x0B0D6F, "Skyrim.esm"},
        {0x044FEB, "Skyrim.esm"},
        {0x0ECB27, "Skyrim.esm"},
        {0x0ECB18, "Skyrim.esm"},
        {0x054A29, "Skyrim.esm"},
        {0x0D431F, "Skyrim.esm"},
        {0x089D3F, "Skyrim.esm"},
        {0x0C88F6, "Skyrim.esm"},
        {0x04DDB6, "Skyrim.esm"},
        {0x0D8234, "Skyrim.esm"},
        {0x104821, "Skyrim.esm"},
        {0x0211C6, "Skyrim.esm"},
        {0x0F2EA7, "Skyrim.esm"},
        {0x070CFE, "Skyrim.esm"},
        {0x0F2717, "Skyrim.esm"},
        {0x0C89B6, "Skyrim.esm"},
        {0x0C89C8, "Skyrim.esm"},
        {0x0C88F2, "Skyrim.esm"},
        {0x09D31C, "Skyrim.esm"},
        {0x10BFB1, "Skyrim.esm"},
        {0x0B29A7, "Skyrim.esm"},
        {0x05EC94, "Skyrim.esm"},
        {0x0BBC5A, "Skyrim.esm"},
        {0x0A162E, "Skyrim.esm"},
        {0x019D01, "Skyrim.esm"},
        {0x0BB1C6, "Skyrim.esm"},
        {0x0A9EDB, "Skyrim.esm"},
        {0x083B40, "Skyrim.esm"},
        {0x10FCD7, "Skyrim.esm"},
        {0x054189, "Skyrim.esm"},
        {0x061C5C, "Skyrim.esm"},
        {0x061CE7, "Skyrim.esm"},
        {0x074521, "Skyrim.esm"},
        {0x02BD63, "Skyrim.esm"},
        {0x0C9E1D, "Skyrim.esm"},
        {0x0E8A68, "Skyrim.esm"},
        {0x0C7C80, "Skyrim.esm"},
        {0x0ED7E7, "Skyrim.esm"},
        {0x04D64D, "Skyrim.esm"},
        {0x063179, "Skyrim.esm"},
        {0x0541CC, "Skyrim.esm"},
        {0x03D4D7, "Skyrim.esm"},
        {0x06FA34, "Skyrim.esm"},
        {0x0C8908, "Skyrim.esm"},
        {0x043FFC, "Skyrim.esm"},
        {0x10FFA8, "Skyrim.esm"},
        {0x10FFA7, "Skyrim.esm"},
        {0x10FFA6, "Skyrim.esm"},
        {0x10FFA5, "Skyrim.esm"},
        {0x10FFA4, "Skyrim.esm"},
        {0x10FFA3, "Skyrim.esm"},
        {0x10FFA2, "Skyrim.esm"},
        {0x10FFA1, "Skyrim.esm"},
        {0x10FFA0, "Skyrim.esm"},
        {0x10FF9F, "Skyrim.esm"},
        {0x0CBFAC, "Skyrim.esm"},
        {0x0376EF, "Skyrim.esm"},
        {0x0C89C6, "Skyrim.esm"},
        {0x09DF6E, "Skyrim.esm"},
        {0x0B6DAE, "Skyrim.esm"},
        {0x02B0B4, "Skyrim.esm"},
        {0x04B476, "Skyrim.esm"},
        {0x0C14A1, "Skyrim.esm"},
        {0x0C76C7, "Skyrim.esm"},
        {0x02AF3D, "Skyrim.esm"},
        {0x03722A, "Skyrim.esm"},
        {0x082332, "Skyrim.esm"},
        {0x0ECD0F, "Skyrim.esm"},
        {0x02AEA2, "Skyrim.esm"},
        {0x026B6D, "Skyrim.esm"},
        {0x0EB213, "Skyrim.esm"},
        {0x01BDF6, "Skyrim.esm"},
        {0x0EF02E, "Skyrim.esm"},
        {0x07B0C7, "Skyrim.esm"},
        {0x01FBB5, "Skyrim.esm"},
        {0x03C2AC, "Skyrim.esm"},
        {0x0DD760, "Skyrim.esm"},
        {0x034854, "Skyrim.esm"},
        {0x08B971, "Skyrim.esm"},
        {0x0F84CD, "Skyrim.esm"},
        {0x0F2FFA, "Skyrim.esm"},
        {0x0EA74E, "Skyrim.esm"},
        {0x0BAA7E, "Skyrim.esm"},
        {0x074024, "Skyrim.esm"},
        {0x0EF576, "Skyrim.esm"},
        {0x0C899B, "Skyrim.esm"},
        {0x088FF1, "Skyrim.esm"},
        {0x0C899C, "Skyrim.esm"},
        {0x048142, "Skyrim.esm"},
        {0x0C332E, "Skyrim.esm"},
        {0x03D2EE, "Skyrim.esm"},
        {0x10C288, "Skyrim.esm"},
        {0x0FD653, "Skyrim.esm"},
        {0x0ECF8B, "Skyrim.esm"},
        {0x073B6E, "Skyrim.esm"},
        {0x05456A, "Skyrim.esm"},
        {0x02964B, "Skyrim.esm"},
        {0x04D32D, "Skyrim.esm"},
        {0x0C890A, "Skyrim.esm"},
        {0x0C89A9, "Skyrim.esm"},
        {0x0C791D, "Skyrim.esm"},
        {0x0BFFF4, "Skyrim.esm"},
        {0x034B00, "Skyrim.esm"},
        {0x0A0D4B, "Skyrim.esm"},
        {0x03E1CC, "Skyrim.esm"},
        {0x0BDF72, "Skyrim.esm"},
        {0x10DDA1, "Skyrim.esm"},
        {0x0C2629, "Skyrim.esm"},
        {0x0B5F6E, "Skyrim.esm"},
        {0x078AA5, "Skyrim.esm"},
        {0x0C791E, "Skyrim.esm"},
        {0x0EE601, "Skyrim.esm"},
        {0x05FA40, "Skyrim.esm"},
        {0x0B3BEF, "Skyrim.esm"},
        {0x0FC19E, "Skyrim.esm"},
        {0x0C8909, "Skyrim.esm"},
        {0x080A4C, "Skyrim.esm"},
        {0x0B3A9F, "Skyrim.esm"},
        {0x09530B, "Skyrim.esm"},
        {0x0F99CC, "Skyrim.esm"},
        {0x0C7407, "Skyrim.esm"},
        {0x02B99C, "Skyrim.esm"},
        {0x0CA310, "Skyrim.esm"},
        {0x10DD59, "Skyrim.esm"},
        {0x09831D, "Skyrim.esm"},
        {0x0982D3, "Skyrim.esm"},
        {0x0984F2, "Skyrim.esm"},
        {0x03D285, "Skyrim.esm"},
        {0x0F39AD, "Skyrim.esm"},
        {0x0DAE05, "Skyrim.esm"},
        {0x015EA9, "Skyrim.esm"},
        {0x082F14, "Skyrim.esm"},
        {0x0DF94D, "Skyrim.esm"},
        {0x0113DA, "Dawnguard.esm"},
        {0x0035CE, "Dawnguard.esm"},
        {0x00778B, "Dawnguard.esm"},
        {0x013753, "Dawnguard.esm"},
        {0x018C79, "Dawnguard.esm"},
        {0x00481E, "Dawnguard.esm"},
        {0x0145DE, "Dawnguard.esm"},
        {0x010AE6, "Dawnguard.esm"},
        {0x00CB7A, "Dawnguard.esm"},
        {0x03A2B9, "Dragonborn.esm"},
        {0x020AB8, "Dragonborn.esm"},
        {0x02AFB1, "Dragonborn.esm"},
        {0x020871, "Dragonborn.esm"},
        {0x036548, "Dragonborn.esm"},
        {0x0346BB, "Dragonborn.esm"},
        {0x032214, "Dragonborn.esm"},
        {0x0317F1, "Dragonborn.esm"},
        {0x025C3C, "Dragonborn.esm"},
        {0x018A2E, "Dragonborn.esm"},
        {0x035B94, "Dragonborn.esm"},
        {0x019996, "Dragonborn.esm"},
        {0x03A10E, "Dragonborn.esm"},
        {0x027207, "Dragonborn.esm"},
        {0x024912, "Dragonborn.esm"},
        {0x024EE9, "Dragonborn.esm"},
        {0x01A95F, "Dragonborn.esm"},
        {0x02895A, "Dragonborn.esm"},
        {0x0280B7, "Dragonborn.esm"},
        {0x036A25, "Dragonborn.esm"},
        {0x03B558, "Dragonborn.esm"},
        {0x026278, "Dragonborn.esm"},
        {0x01A3B9, "Dragonborn.esm"},
        {0x02BC87, "Dragonborn.esm"},
        {0x01CF12, "Dragonborn.esm"},
        {0x01E1D1, "Dragonborn.esm"},
        {0x032125, "Dragonborn.esm"},
        {0x02B690, "Dragonborn.esm"},
        {0x03B675, "Dragonborn.esm"},
        {0x0264C2, "Dragonborn.esm"},
        {0x07567C, "Skyrim.esm"},
        {0x00C8DA, "Dawnguard.esm"},
        {0x019995, "Dragonborn.esm"},
        {0x06B23B, "Skyrim.esm"},
        {0x0260A8, "Skyrim.esm"},
        {0x1052A4, "Skyrim.esm"},
        {0x008BB4, "Dawnguard.esm"},
        {0x04706C, "Skyrim.esm"},
        {0x0A462A, "Skyrim.esm"},
        {0x0B7C8F, "Skyrim.esm"},
        {0x0C89AA, "Skyrim.esm"},
        {0x0C26EB, "Skyrim.esm"},
        {0x0B31EA, "Skyrim.esm"},
        {0x0CCD3A, "Skyrim.esm"},
        {0x077A7C, "Skyrim.esm"},
        {0x0F8B48, "Skyrim.esm"},
        {0x059BE7, "Skyrim.esm"},
        {0x096CFD, "Skyrim.esm"},
        {0x0D0E31, "Skyrim.esm"},
        {0x38778B, "AlternatePerspective.esp"},
    };
    // Reject a changed base even if a later mod reuses an approved reference.
    for (const auto& candidate : approved) {
        if (chest == data->LookupForm<RE::TESObjectREFR>(candidate.id, candidate.plugin)) return true;
    }
    return false;
}
inline bool Eligible(RE::StaticFunctionTag* tag, RE::TESObjectREFR* chest, bool developer, bool tracing) {
    return Check(tag, chest, developer, tracing, false);
}
// The ordinary route accepts chest meshes only. Persistent references may be
// future quest targets even before the quest fills its runtime alias.
inline bool Ordinary(RE::StaticFunctionTag* tag, RE::TESObjectREFR* chest, bool tracing) {
    if (!chest || chest->IsPersistent() || chest->IsDynamicForm() || (chest->GetLock() && chest->GetLock()->key)) return false;
    const auto* container = chest->GetBaseObject() ? chest->GetBaseObject()->As<RE::TESObjectCONT>() : nullptr;
    if (!container || !container->GetModel()) return false;
    std::string mesh(container->GetModel());
    auto filename = mesh.substr(mesh.find_last_of("\\/") + 1);
    std::transform(filename.begin(), filename.end(), filename.begin(), [](unsigned char c){ return static_cast<char>(std::tolower(c)); });
    if (filename.find("chest") == std::string::npos || filename.find("mimic") != std::string::npos) return false;
    for (auto type : {RE::ExtraDataType::kLinkedRef, RE::ExtraDataType::kLinkedRefChildren, RE::ExtraDataType::kEnableStateParent, RE::ExtraDataType::kActivateRef, RE::ExtraDataType::kActivateRefChildren}) {
        if (chest->extraList.HasType(type)) return false;
    }
    return Check(tag, chest, false, tracing, true);
}
inline void SetPathSprint(RE::StaticFunctionTag*, RE::Actor* actor, bool enabled) {
    if (!actor || actor->IsPlayerRef()) return;
    auto handle = actor->GetHandle();
    SKSE::GetTaskInterface()->AddTask([handle, enabled]() {
        auto target = handle.get();
        if (!target) return;
        auto* factory = RE::IFormFactory::GetFormFactoryByType(RE::FormType::Script);
        if (!factory) return;
        std::unique_ptr<RE::TESForm> form(factory->Create());
        auto* runner = form ? form->As<RE::Script>() : nullptr;
        if (!runner) return;
        runner->SetCommand(enabled ? "SetPathSprinting 1" : "SetPathSprinting 0");
        runner->CompileAndRun(target.get());
    });
}
inline std::string WormReason(RE::StaticFunctionTag* tag, RE::TESObjectREFR* chest, bool developer, bool tracing) {
    auto* data = RE::TESDataHandler::GetSingleton();
    auto* ap = data ? data->LookupForm<RE::TESObjectREFR>(0x317E7D, "AlternatePerspective.esp") : nullptr;
    const bool starter = developer && ap && chest == ap;
    std::string reason;
    if (!Check(tag, chest, false, tracing, true, starter, &reason)) return reason;
    // The exact optional fixture bypasses only ownership, its AP quest alias and location/catalog.
    // Common deletion/type/script/quest checks above still apply.
    if (starter) return "";
    if (!ApprovedWormReference(chest) && !Eligible(tag, chest, false, false)) return "reference not in reviewed worm catalog";
    auto* cell = chest->GetParentCell();
    bool dungeon = false;
    std::unordered_set<RE::FormID> visited;
    auto* location = chest->GetCurrentLocation();
    for (unsigned depth = 0; location && depth < 16; ++depth) {
        if (!visited.insert(location->GetFormID()).second) return "cyclic location ancestry";
        for (auto id : {0x013168u, 0x013167u, 0x013166u, 0x01CB85u, 0x01CB87u, 0x0FC1A3u, 0x039793u, 0x0A6E84u, 0x0130DCu}) {
            auto* keyword = data->LookupForm<RE::BGSKeyword>(id, "Skyrim.esm");
            if (keyword && location->HasKeyword(keyword)) return "protected settlement or habitation";
        }
        auto* keyword = data->LookupForm<RE::BGSKeyword>(0x0130DB, "Skyrim.esm");
        dungeon = dungeon || (keyword && location->HasKeyword(keyword));
        location = location->parentLoc;
    }
    if (location) return "location ancestry exceeds safety bound";
    return cell && (!cell->IsInteriorCell() || dungeon) ? "" : "interior is not a dungeon";
}
inline bool WormEligible(RE::StaticFunctionTag* tag, RE::TESObjectREFR* chest, bool developer, bool tracing) {
    return WormReason(tag, chest, developer, tracing).empty();
}

class CellSink final : public RE::BSTEventSink<RE::TESCellFullyLoadedEvent> {
public:
    static CellSink* Get() { static CellSink instance; return &instance; }
    RE::BSEventNotifyControl ProcessEvent(const RE::TESCellFullyLoadedEvent* event, RE::BSTEventSource<RE::TESCellFullyLoadedEvent>*) override {
        if (event && event->cell) {
            SKSE::ModCallbackEvent message{ "MMEExtensions_MimicCellReady", "", 0.0F, event->cell };
            SKSE::GetModCallbackEventSource()->SendEvent(&message);
        }
        return RE::BSEventNotifyControl::kContinue;
    }
};
}
