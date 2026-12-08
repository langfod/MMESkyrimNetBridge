#include "ActorPromptRefresh.h"

#include "NativeSession.h"
#include "PromptRefreshGate.h"

namespace MME::ActorPromptRefresh {
namespace {
    MME::PromptRefresh::Gate gPromptRefreshGate;

    std::int32_t GetMovementSlapSession(RE::StaticFunctionTag*)
    {
        return static_cast<std::int32_t>(NativeSession::Current() & 0x7FFFFFFFU);
    }

    std::int32_t BeginActorPromptRefresh(RE::StaticFunctionTag*, RE::Actor* actor)
    {
        return gPromptRefreshGate.Begin(actor ? actor->GetFormID() : 0, NativeSession::Current());
    }

    std::int32_t EndActorPromptRefresh(RE::StaticFunctionTag*, RE::Actor* actor, std::int32_t token, bool replay)
    {
        return gPromptRefreshGate.End(actor ? actor->GetFormID() : 0, token, NativeSession::Current(), replay);
    }
}

void Register(RE::BSScript::IVirtualMachine* vm)
{
    vm->RegisterFunction("GetMovementSlapSession", "MMEExtensionsNative", GetMovementSlapSession);
    vm->RegisterFunction("BeginActorPromptRefresh", "MMEExtensionsNative", BeginActorPromptRefresh);
    vm->RegisterFunction("EndActorPromptRefresh", "MMEExtensionsNative", EndActorPromptRefresh);
}

void ResetSession()
{
    gPromptRefreshGate.Reset(NativeSession::Current());
}
}
