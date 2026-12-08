#include "ArousalNatives.h"

#include "ArousalFramework.h"

#include <atomic>

namespace MME::ArousalNatives {
namespace {
    std::atomic_bool gMasterTraceEnabled{false};
    std::atomic_int gLastArousalKind{-2};

    // Papyrus already verified the quest cast. OSL attaches a second script
    // derived from the framework, so query the named class directly.
    std::int32_t GetArousalFrameworkKind(RE::StaticFunctionTag*, RE::TESQuest* quest)
    {
        auto* vm = RE::BSScript::Internal::VirtualMachine::GetSingleton();
        RE::BSTSmartPointer<RE::BSScript::ObjectTypeInfo> type;
        if (quest && vm) {
            vm->GetScriptObjectTypeNoLoad("slaFrameworkScr", type);
        }
        const auto kind = MME::ClassifyArousalFramework(type.get());
        if (gMasterTraceEnabled.load() && gLastArousalKind.exchange(kind) != kind) {
            const auto* parent = type ? type->GetParent() : nullptr;
            SPDLOG_INFO("Arousal detector: type={} parent={} kind={}",
                type ? type->GetName() : "<missing>", parent ? parent->GetName() : "<missing>", kind);
        }
        return kind;
    }
}

void Register(RE::BSScript::IVirtualMachine* vm)
{
    vm->RegisterFunction("GetArousalFrameworkKind", "MMEExtensionsNative", GetArousalFrameworkKind);
}

void SetMasterTrace(bool enabled)
{
    if (!gMasterTraceEnabled.exchange(enabled) && enabled) gLastArousalKind.store(-2);
}
}
